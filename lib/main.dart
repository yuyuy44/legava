import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart'
    as wkwebview;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_drop/desktop_drop.dart' show DesktopDrop, DropDoneEvent;
import 'package:legava/utils/sync_http_rust.dart';
import 'package:legava/bootstrap/app_container.dart'; // appContainer / initAppContainer
import 'package:legava/constants/app_const.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/local_config.dart'; // 本地配置
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/source_config.dart'; // SourceConfig
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/crash_handler.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/helpers/js_intl.dart'; // JsIntl（语种数据预加载）
import 'package:legava/helpers/rule_big_data_help.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:legava/helpers/storage/backup.dart';
import 'package:legava/legava_app.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';
import 'package:talker_riverpod_logger/talker_riverpod_logger.dart'; // Talker Riverpod 日志
import 'package:flutter_localization/flutter_localization.dart'; // flutter_localization

import 'helpers/app_webdav.dart'; // AppWebDav
import 'view_models/local_book.dart'; // 本地书籍服务
import 'helpers/app_freeze_monitor.dart'; // AppFreezeMonitor
import 'helpers/http/sync_http_worker.dart'; // SyncHttpWorker（启动预热）
import 'helpers/event_loop_monitor.dart'; // EventLoopMonitor
import 'models/check_source.dart'; // 书源校验配置
import 'models/book_cover.dart'; // 书籍封面管理
import 'models/image_provider.dart'; // 图片提供者
import 'models/shared_js_scope.dart'; // 共享 JS 作用域
import 'utils/js_engine/worker_js_evaluator.dart'; // WorkerJsEvaluator（启动预热）
import 'models/analyze_rule/rss_js_actions.dart'; // RssJsActions
import 'utils/app_navigator.dart'; // AppNavigator
import 'utils/drag_debug_log.dart' show writeDragDebugLog; // 拖放独立调试日志
import 'utils/app_paths.dart'; // AppPaths
import 'ui/app_navigator_impl.dart'; // AppNavigatorImpl
import 'ui/book/source/manage/book_source_view_model.dart'; // 书源管理 Provider 预热
import 'ui/rss/read/rss_js_actions_impl.dart'; // RssJsActionsImpl
import 'receivers/media_button_receiver.dart'; // 媒体按钮监听器
import 'receivers/shared_receiver_activity.dart'; // SharedReceiverActivity
import 'receivers/ios_file_receiver.dart'; // iOS 外部文件打开
import 'receivers/android_share_receiver.dart'; // Android 外部文件分享
import 'services/audio_service_handler.dart'; // 音频服务处理器（物理媒体按钮支持）
import 'services/http_read_aloud_service.dart'; // HTTP朗读服务
import 'services/tts_read_aloud_service.dart'; // 系统TTS朗读服务
import 'services/web_service.dart'; // WebService, WebServiceConfig
import 'services/auto_task_scheduler.dart'; // AutoTaskScheduler
import 'services/auto_task_runner.dart'; // AutoTaskRunner
import 'services/quick_actions_service.dart'; // QuickActionsService（主屏幕快捷方式）
import 'services/rule_update_service.dart'; // RuleUpdateService（规则订阅自动更新）
import 'view_models/read_aloud.dart'; // 朗读服务
import 'view_models/audio_play.dart'; // 音频播放
import 'view_models/read_book.dart'; // 阅读器核心
import 'data/app_database.dart'; // 数据库
import 'constants/status.dart'; // 状态常量
import 'constants/app_log.dart'; // AppLog
import 'helpers/notification/check_source_notification.dart'; // 校验通知残留清理
import 'utils/app_i18n.dart'; // AppI18n（全局国际化访问器）
import 'utils/chinese_utils.dart'; // 中文工具类（简繁转换）
import 'utils/log_utils.dart'; // LogUtils
import 'utils/network_utils.dart'; // NetworkUtils（WiFi 状态监听）
import 'utils/system_utils.dart'; // SystemUtils（Android SDK 版本检测等）

// RuleBigDataHelp - 规则大数据帮助

/// 记录原生拖放回调是否真的到达 Dart，用于区分「原生没发」与「命中目标失败」。
void _registerDropDiagnostics() {
  DesktopDrop.instance.addRawDropEventListener((event) {
    if (event is! DropDoneEvent) return;
    final detail = event.files
        .map(
          (f) => '${f.name}|${f.mimeType}|${f.path}',
        )
        .join(' ; ');
    unawaited(writeDragDebugLog('拖放已到达Dart: $detail'));
  });
}

void main() async {
  // 确保Flutter绑定初始化
  WidgetsFlutterBinding.ensureInitialized();
  _registerDropDiagnostics();

  // 本工程 iOS 使用自定义 FlutterImplicitEngineDelegate；GeneratedPluginRegistrant
  // 只负责原生 channel，Dart 侧 WebViewPlatform 实例可能仍是空的，导致
  // DSBridge/WKWebView 创建 PlatformView 时 viewType 为空。显式注册一次。
  if (Platform.isIOS) {
    wkwebview.WebKitWebViewPlatform.registerWith();
  }

  // 初始化 Android SDK 版本号与 flutter_localization。
  // 二者互不依赖，并行等待，减少 iOS 上的串行 platform channel 往返。
  await Future.wait([
    SystemUtils.initAndroidSdkInt(),
    FlutterLocalization.instance.ensureInitialized(),
  ]);

  // 注意：AppLocalizationsConfig.init() 已移至 _LegavaAppState.initState() 中调用
  // 因为 localization.init() 需要在 StatefulWidget 的上下文中设置 onTranslatedLanguage 回调

  // 对应原项目 App.kt Line 82-84: LogUtils.init() + LogUtils.d("App", "onCreate")
  AppLog().put('应用启动');

  // 初始化本地配置（必须在最前面，确保 SharedPreferences 可用）
  await LocalConfig.init();

  // 初始化崩溃处理器（必须在最前面，确保能捕获所有异常）
  CrashHandler().init();

  // 初始化配置管理
  await AppConfig.instance.init();
  // 同步全局自定义 Hosts 到 Rust（进程级状态，所有 isolate 共享）
  RustSyncHttp.setCustomHosts(AppConfig.instance.customHosts);

  // 初始化书源配置（对应原项目 SourceConfig 的 SharedPreferences 初始化）
  // 必须在换源功能使用前完成，否则 SourceConfig.prefs 会抛出未初始化异常
  await SourceConfig.init();

  // 初始化图片提供者（缓存管理）
  unawaited(ImageProviderManager.init());

  // 初始化 WiFi 连接状态监听（对应原项目 ConnectivityManager 的同步读取）
  // 为 BookCover.loadBlur 等同步方法提供 WiFi 状态缓存
  NetworkUtils.initWifiConnectListener();

  // 目录迁移必须先完成：ReadBookConfig/ThemeConfig 会读取 AppPaths.root。
  await AppPaths.migrateLegacyLayout();

  // 以下工作都必须在 drift 初始化之前完成，但彼此无依赖：
  // - AppI18n/ReadBookConfig/ThemeConfig/资源预加载需要 rootBundle；
  // - rootBundle 在 drift 后台 isolate 启动后可能被平台通道阻塞。
  // 改成一次并行屏障，避免 iOS 上多次串行 IO/JSON 解析累加成数秒白屏。
  await Future.wait([
    AppI18n.init(AppConfig.instance.localeNotifier.value),
    ReadBookConfig.initConfigs(),
    ReadBookConfig.initShareConfig(),
    ThemeConfig.initConfigs(),
    SharedJsScope.init(),
    JsIntl.preloadLocales(),
    DefaultData.coverRule,
    DefaultData.dictRules,
    DefaultData.httpTTS,
    BookCover.preloadDefaultCover(),
    ImageProviderManager.preloadErrorImage(),
  ]);

  // 初始化 Drift 数据库
  await initDriftDatabase();
  AppLog().put('Drift 数据库初始化完成');

  // 初始化书籍封面管理（从缓存加载 - 需要数据库）
  await BookCover.init();

  // 书源校验配置的 8 次 cacheDao.get 与所有非首帧预热放到首帧之后，
  // 避免它们继续占用 main() 的串行启动路径。
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initAsyncTasks();
  });

  // 创建全局唯一的 ProviderContainer（UI 与后台 isolate 共用同一实例）
  //
  // 关键：不要改成 runApp(ProviderScope(...))。ProviderScope 会另起一个容器，
  // 与后台 isolate 持有的容器相互隔离 —— readBookProvider / readAloudProvider /
  // audioPlayProvider 每次都新建 notifier，将导致媒体按钮（耳机线控、锁屏控件）
  // 操作的状态与界面显示的状态彻底分裂。
  initAppContainer(
    observers: [
      // 添加 Talker Riverpod 日志观察者（跨平台彩色日志）
      TalkerRiverpodObserver(
        talker: CrashHandler().talker,
        settings: const TalkerRiverpodLoggerSettings(
          printProviderAdded: false, // 不打印 Provider 添加
          printProviderUpdated: false, // 不打印 Provider 更新
        ),
      ),
    ],
  );

  // 启动时清理临时目录（异步执行，不阻塞启动）
  //
  // 必须放在 initAppContainer() 之后：内部要通过 appContainer 取 LocalBookNotifier，
  // 容器未初始化时读它会抛 LateInitializationError。
  _cleanupTempDirsOnStartup();

  // 初始化 MediaButtonReceiver 回调注入（复用 appContainer）
  _initMediaButtonCallbacks();

  // 注入表现层实现（导航/弹窗属 UI，由 UI 提供，下层只面向接口）
  RssJsActions.instance = RssJsActionsImpl();
  AppNavigator.instance = AppNavigatorImpl();

  // 对应原项目 App.kt L107-108：启动时初始化冻结监控与事件循环监控。
  // 两者内部受 AppConfig.recordLog 守卫，未开启记录日志时不启动定时器；
  // 开启记录日志的开关里也会再调一次（见 OtherConfigFragment）。
  AppFreezeMonitor().init();
  EventLoopMonitor().init();

  // 接收系统分享与文件关联（对应原项目 SharedReceiverActivity.onCreate + initIntent）
  //
  // AndroidManifest.xml 已声明 txt/epub/pdf/mobi/json 的 intent-filter，
  // 且 flutter_deeplink_enabled 已开启；但 app_links 的 uriLinkStream 必须
  // 在此订阅才会收到——此前 register() 从无调用方，系统把文件递给本应用
  // 后没有任何响应。与 TimeBatteryReceiver / NetworkChangedListener 一样，
  // 属于"实现了却没接线"。
  SharedReceiverActivity.register();
  // 主屏幕快捷方式（对应上游 ReaderProvider.onCreate -> ShortCuts.buildShortCuts）
  // 内部自行跳过 Windows 平台。
  unawaited(QuickActionsService.register());
  // 规则订阅自动更新（对应上游 MainActivity.postDelayed(1000) { ruleSubsUp() }）
  Timer(const Duration(seconds: 1), () {
    unawaited(RuleUpdateService.ruleSubsUp(appDb));
  });
  // iOS 文件 URL 不走 app_links，需要单独从 AppDelegate 接收
  IosFileReceiver.register();
  // Android ACTION_SEND/SEND_MULTIPLE 文件分享（与文本 deep link 分开处理）
  AndroidShareReceiver.register();

  runApp(
    // 将外部创建的容器注入 widget 树；该容器不会被自动 dispose，
    // 以便后台 isolate 在整个进程生命周期内持续访问。
    UncontrolledProviderScope(
      container: appContainer,
      child: const LegavaApp(),
    ),
  );
}

/// 初始化 MediaButtonReceiver 回调注入
///
/// **重要说明**：
/// 原项目使用 Android BroadcastReceiver，由系统调用，可以直接访问 Application Context
/// Flutter 中，audio_service 的后台 isolate 无法直接访问 Riverpod ProviderScope
///
/// **当前方案**（最优解）：
/// - 复用全局唯一的 [appContainer]（与 UI 的 widget 树共用同一实例）
/// - 将需要的 provider 方法提取为静态回调函数
/// - 这符合 audio_service 的设计模式（参考官方示例）
///
/// **为什么不通过 WidgetRef 传递**：
/// - MediaButtonReceiver 是静态类，在后台 isolate 中运行
/// - 无法访问 StatefulWidget 的 BuildContext
/// - 持有全局 container 句柄是唯一可行的方案
///
/// **为什么必须是同一个容器**：
/// readBookProvider / readAloudProvider / audioPlayProvider 在每次被读取时都会
/// 新建一个 notifier 实例。若此处另建容器，媒体按钮操作的 notifier 与界面
/// watch 的 notifier 是两个对象，两者状态互不可见。
void _initMediaButtonCallbacks() {
  // 复用 main() 中创建的全局容器（不再新建独立容器）
  final container = appContainer;

  // ==================== ReadAloud 回调 ====================

  MediaButtonReceiver.onReadAloudPause = () async {
    await container.read(readAloudProvider.notifier).pause();
  };

  MediaButtonReceiver.onReadAloudResume = () async {
    await container.read(readAloudProvider.notifier).resume();
  };

  MediaButtonReceiver.onReadAloudPrevParagraph = () async {
    await container.read(readAloudProvider.notifier).prevParagraph();
  };

  MediaButtonReceiver.onReadAloudNextParagraph = () async {
    await container.read(readAloudProvider.notifier).nextParagraph();
  };

  MediaButtonReceiver.onReadAloudUpReadAloudClass = () async {
    await container.read(readAloudProvider.notifier).upReadAloudClass();
  };

  // ==================== AudioPlay 回调 ====================

  MediaButtonReceiver.onAudioPlayPause = () async {
    await container.read(audioPlayProvider.notifier).pause();
  };

  MediaButtonReceiver.onAudioPlayResume = () async {
    await container.read(audioPlayProvider.notifier).play();
  };

  // ==================== ReadBook 回调 ====================

  MediaButtonReceiver.onReadBookMoveToPrevChapter = (showToast) async {
    await container
        .read(readBookProvider.notifier)
        .moveToPrevChapter(showToast, toLast: false);
  };

  MediaButtonReceiver.onReadBookMoveToNextChapter = (showToast) async {
    await container
        .read(readBookProvider.notifier)
        .moveToNextChapter(showToast);
  };

  MediaButtonReceiver.onReadBookReadAloud = () async {
    await container.read(readBookProvider.notifier).readAloud();
  };

  MediaButtonReceiver.onReadBookResetData = (book) async {
    await container.read(readBookProvider.notifier).resetData(book);
  };

  MediaButtonReceiver.onReadBookClearTextChapter = () async {
    container.read(readBookProvider.notifier).clearTextChapter();
  };

  MediaButtonReceiver.onReadBookLoadContent = (reloadChapter, callback) async {
    await container
        .read(readBookProvider.notifier)
        .loadContent(reloadChapter, callback);
  };

  // ==================== BookDao 回调 ====================

  MediaButtonReceiver.onGetLastReadBook = () async {
    return await appDb.bookDao.getLastReadBook();
  };

  // ==================== 状态检查回调 ====================

  MediaButtonReceiver.isReadAloudRunning = () {
    return container.read(readAloudProvider).isSpeaking;
  };

  MediaButtonReceiver.isAudioPlayRunning = () {
    final state = container.read(audioPlayProvider);
    return state.status != Status.stop;
  };

  MediaButtonReceiver.isReadAloudPlaying = () {
    return container.read(readAloudProvider).isSpeaking;
  };

  MediaButtonReceiver.isAudioPlayPlaying = () {
    return container.read(audioPlayProvider).status == Status.play;
  };

  MediaButtonReceiver.hasCurrentBook = () {
    final state = container.read(readBookProvider);
    return state.book != null;
  };

  // 设置 ReadBookNotifier 引用到 LegavaAudioHandler（用于 seek() 跳转）
  final readBookNotifier = container.read(readBookProvider.notifier);
  LegavaAudioHandler.setReadBookNotifier(readBookNotifier);

  // 设置 ReadBookNotifier 引用到两个朗读服务（用于预下载、加载下一章、
  // 以及通过 _getCurTextChapter 取当前章节来上报朗读进度）
  //
  // 两者都是单例（factory XxxReadAloudService() => _instance）。
  // 此前只注入了 HTTP 服务，系统 TTS 服务的 readBookNotifier 恒为 null：
  // _getCurTextChapter() 直接返回 null -> newReadAloud 提前 return
  // -> upTtsProgress 从不调用 -> 阅读页收不到进度事件，
  // 于是「朗读高亮」与「朗读进度」都不生效。
  httpReadAloudService.readBookNotifier = readBookNotifier;
  TtsReadAloudService().readBookNotifier = readBookNotifier;

  // 设置 ReadBookNotifier 全局实例（用于在其他模块中调用）
  ReadBookNotifier.setInstance(readBookNotifier);

  AppLog().put('MediaButtonReceiver 回调注入完成');
  AppLog().put('已将 ReadBookNotifier 注入到 LegavaAudioHandler');
  AppLog().put('已将 ReadBookNotifier 注入到 HttpReadAloudService');
}

/// 初始化音频服务（对应原项目 BaseReadAloudService.initMediaSession）
///
/// 功能：
/// 1. 注册系统媒体按钮监听（耳机按键、锁屏控件等）
/// 2. 显示系统通知栏控件（播放/暂停、上一曲/下一曲）
/// 3. 支持后台音频播放
Future<void> _initAudioService() async {
  try {
    AppLog().put('正在初始化音频服务');

    // 初始化 LegavaAudioHandler
    final audioHandler = await LegavaAudioHandler.init();

    AppLog().put('音频服务初始化成功');

    // 设置全局 audioHandler 引用
    ReadBookNotifier.setAudioHandler(audioHandler);
    AudioPlayNotifier.setAudioHandler(audioHandler);

    AppLog().put('已将 audioHandler 注入到 ReadBookNotifier 和 AudioPlayNotifier');

    // ==================== 通知更新策略 ====================
    //
    // **重要说明**：
    // 通知更新不在初始化时调用，而是在实际播放时由以下模块动态调用：
    //
    // 1. ReadBookNotifier（朗读服务）:
    //    - 在 loadChapterContent() 成功后调用
    //    - 在状态变化（播放/暂停）时调用
    //    - 示例：
    //      audioHandler.updateReadAloudNotification(
    //        bookName: state.book!.name,
    //        chapterTitle: state.chapterList[state.durChapterIndex].title,
    //        isPlaying: true,
    //      );
    //
    // 2. AudioPlayNotifier（音频播放）:
    //    - 在 play() 成功后调用
    //    - 在状态变化（播放/暂停/进度更新）时调用
    //    - 示例：
    //      audioHandler.updateAudioPlayNotification(
    //        bookName: state.book!.name,
    //        audioTitle: state.chapter?.title ?? '',
    //        isPlaying: true,
    //        position: Duration(seconds: state.position),
    //        duration: Duration(milliseconds: state.duration),
    //      );
    //
    // 详见文档：AUDIO_SERVICE_USAGE_GUIDE.md
  } catch (e) {
    AppLog().put('音频服务初始化失败: $e');
    // 音频服务初始化失败不影响应用启动，继续运行
  }
}

/// 异步初始化任务（对应原项目 App.kt 的 onCreate 中的 Coroutine.async）
void _initAsyncTasks() {
  unawaited(
    Future.microtask(() async {
      try {
        AppLog().put('开始异步初始化任务');

        // HTTP worker 只预热首批 1 个（后台、不阻塞启动）。
        //
        // 之前一次性预热 12 个实测 29699ms，首屏请求还要共用同一个
        // Future，反而拖慢发现页；现在首批只有 1 个（慢机器约 2.5s），
        // 放到启动阶段后台做掉。余下 worker 按并发压力按需扩容。
        unawaited(SyncHttpWorker.instance.prewarm());

        // 唯一的 JS worker isolate 在这里后台预热（只建一次）。
        //
        // 慢机器上 spawn + QuickJS 引擎创建实测 16~17s；放到启动时
        // 后台做，用户走到发现页/点标签时通常已经就绪。各书源共用
        // 这个 isolate，后续切源只在内部新建 runtime，不再 spawn。
        WorkerJsEvaluator.preloadNativeLibrary();
        WorkerJsEvaluator.prewarm();

        // 书源管理页 keepAlive Provider 预热：把 flowAll 的首次 statement 编译、
        // 全表映射和排序前移到启动空闲期，避免首次进入时比后续慢近 1 秒。
        // _initAsyncTasks 的微任务在 initAppContainer() 之后执行，容器已就绪。
        appContainer.read(bookSourceManageProvider);

        // 异步初始化任务（对应原项目 App.kt Line 81-120）
        // 注意：以下任务为非阻塞后台任务，不影响应用启动

        // 0. 音频服务与 WebView 环境：原先在 runApp 之前同步 await，会直接
        //    拖慢启动。二者都不是首屏渲染所必需——音频服务只在朗读时用到，
        //    WebView 环境只在打开 WebView 时用到（且 getInstance() 幂等，
        //    延后到首次打开时再创建同样安全）。
        //    音频服务排在最前，因为用户进入书籍后可能较快触发朗读。
        await _initAudioService();

        // 书源校验配置（原 runApp 前的 8 次串行 DB 读取）
        await CheckSource.init();

        // 视频库初始化会同步加载 libmpv（iOS 上尤其明显），首帧后再做。
        try {
          VideoPlayerMediaKit.ensureInitialized(
            android: true,
            iOS: true,
            windows: true,
          );
        } catch (e) {
          AppLog().put('VideoPlayerMediaKit 初始化失败', error: e);
          AppLog().put(
            '提示：请确保已安装 Microsoft Visual C++ Redistributable（https://aka.ms/vs/17/release/vc_redist.x64.exe），视频播放功能在 Windows 平台可能不可用，但不影响其他功能',
          );
        }

        // 1. LogUtils.init() - 日志系统初始化（文件日志）
        // 对应原项目 App.kt Line 82-84: LogUtils.init(appCtx)
        await LogUtils.init();
        await LogUtils.logDeviceInfo();
        // 2. Cronet.preDownload() - 预下载 Cronet so（Android 特定，Flutter 使用 Dio）
        // 3. createNotificationChannels() - 创建通知渠道 ✅ 已实现
        await _createNotificationChannels();

        // 4. DefaultData.upVersion() - 版本升级数据处理 ✅ 已实现
        await DefaultData.upVersion();

        // 5. RuleBigDataHelp.initDirs() - 初始化规则大数据目录 ✅ 已实现
        await RuleBigDataHelp.initDirs();

        // 6. RuleBigDataHelp.clearInvalid() - 清除无效规则数据 ✅ 已实现
        await RuleBigDataHelp.clearInvalid();

        // 7. BookCover.toString() - 初始化封面（可选优化，非核心）
        // 对应原项目 App.kt Line 100: BookCover.toString()
        // BookCover.init() 已在启动时调用（Line 46），此处无需重复调用

        // 8. appDb.cacheDao.clearDeadline() - 清除过期缓存（对应原项目 App.kt Line 102）
        await appDb.cacheDao.clearDeadline(
          DateTime.now().millisecondsSinceEpoch,
        );

        // 8.1 清除过期搜索书籍（对应原项目 App.kt Line 103-106）
        // if (getPrefBoolean(PreferKey.autoClearExpired, true)) {
        //     val clearTime = System.currentTimeMillis() - TimeUnit.DAYS.toMillis(1)
        //     appDb.searchBookDao.clearExpired(clearTime)
        // }
        if (AppConfig.instance.autoClearExpired) {
          final clearTime =
              DateTime.now().millisecondsSinceEpoch - 24 * 60 * 60 * 1000;
          await appDb.searchBookDao.clearExpired(clearTime);
        }

        // 9. BookHelp.clearInvalidCache() - 清除无效书籍缓存（对应原项目 App.kt Line 108）
        await BookHelp.clearInvalidCache();

        // 10. Backup.clearCache() - 清除备份缓存（对应原项目 App.kt Line 109）
        await Backup.clearCache();

        // 11. ReadBookConfig.clearBgAndCache() - 清除阅读配置缓存（对应原项目 App.kt Line 110）
        await ReadBookConfig.clearBgAndCache();

        // 12. ThemeConfig.clearBg() - 清除主题背景（对应原项目 App.kt Line 111）
        await ThemeConfig.clearBg();

        // 13. ChineseUtils.preLoad() - 预加载简繁转换引擎（对应原项目 App.kt Line 113-120）
        final converterType = AppConfig.instance.chineseConverterType;
        if (converterType == 1) {
          ChineseUtils.fixT2sDict();
          await ChineseUtils.preLoad(true, [TransType.traditionalToSimple]);
        } else if (converterType == 2) {
          await ChineseUtils.preLoad(true, [TransType.simpleToTraditional]);
        }

        // 14. SourceHelp.adjustSortNumber() - 调整书源排序序号（对应原项目 App.kt Line 122）
        await SourceHelp.adjustSortNumber();

        // 15. AppWebDav.downloadAllBookProgress() - 同步阅读记录（如果启用）（对应原项目 App.kt Line 124-126）
        if (AppConfig.instance.syncBookProgress) {
          await AppWebDav.downloadAllBookProgress();
        }

        // 16. 恢复 Web 服务（如果之前开启过）
        // 对应原项目：Android Service 可通过 START_STICKY 恢复
        // Flutter 没有等价机制，需手动恢复
        if (AppConfig.instance.webServiceEnable) {
          try {
            final config = WebServiceConfig(
              httpPort: AppConfig.instance.webPort,
              enabled: true,
            );
            await webService.start(config);
            AppLog().put('Web服务自动恢复成功');
          } catch (e) {
            // 启动失败时，将配置标记为关闭（对应原项目 WebService.onDestroy 后 isRun=false）
            AppConfig.instance.webServiceEnable = false;
            AppLog().put('Web服务自动恢复失败: $e');
          }
        }

        // 17. 启动定时任务调度（对应原项目 AutoTaskService 开机恢复）
        // lastRunAt 已持久化，重启后按 Cron 策略自动补齐到期任务
        AutoTaskScheduler.instance
          ..onRunBatch = (rules) async {
            for (final rule in rules) {
              await AutoTaskRunner.runTask(rule);
            }
          }
          ..start();

        AppLog().put('异步初始化任务完成');
      } catch (e) {
        AppLog().put('异步初始化任务失败: $e');
      }
    }),
  );
}

/// 启动时清理临时目录
void _cleanupTempDirsOnStartup() {
  // 使用 Future.microtask 确保不阻塞应用启动
  unawaited(
    Future.microtask(() async {
      try {
        // 取 LocalBookNotifier 实例（走全局容器，不能手工 new：Riverpod Notifier
        // 的 state 需要绑定 element，手工实例读写 state 会抛 StateError）
        final localBook = appContainer.read(localBookProvider.notifier);

        // 执行清理（只清理过期和空目录）
        final stats = await localBook.getTempDirStats();
        if (stats['totalCount'] > 0) {
          await localBook.cleanupTempDirs();
        }
      } catch (e) {
        AppLog().put('启动时清理临时目录失败', error: e);
      }
    }),
  );
}

/// 创建通知渠道（对应原项目 App.kt createNotificationChannels）
///
/// 在 Android 8.0+ 上创建 3 个通知渠道：
/// - [AppConst.channelIdDownload] 下载服务通知
/// - [AppConst.channelIdReadAloud] 朗读服务通知
/// - [AppConst.channelIdWeb] Web 服务通知
///
/// 通知渠道配置（对齐原项目）：
/// - 重要性: IMPORTANCE_DEFAULT
/// - 关闭灯光提示
/// - 关闭振动
/// - 关闭声音
/// - 锁屏可见性: VISIBILITY_PUBLIC
///
/// 注意：
/// - 通知渠道仅在 Android 平台生效，iOS/Windows 为 no-op。
/// - 平台差异：flutter_local_notifications 的 AndroidNotificationChannel 未暴露
///   lockscreenVisibility 设置（原项目 NotificationChannel.lockscreenVisibility
///   = VISIBILITY_PUBLIC），需在 AndroidNotificationDetails 中按通知设置 visibility。
Future<void> _createNotificationChannels() async {
  try {
    final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
    final androidImplementation = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidImplementation == null) {
      // 非 Android 平台（iOS/Windows），无需创建通知渠道
      return;
    }

    // 下载服务通知渠道（对应原项目 downloadChannel）
    final downloadChannel = AndroidNotificationChannel(
      AppConst.channelIdDownload,
      AppI18n.t('action_download'),
      description: AppI18n.t('download_service_notification'),
      playSound: false,
      enableVibration: false,
    );

    // 朗读服务通知渠道（对应原项目 readAloudChannel）
    final readAloudChannel = AndroidNotificationChannel(
      AppConst.channelIdReadAloud,
      AppI18n.t('read_aloud'),
      description: AppI18n.t('read_aloud_service_notification'),
      playSound: false,
      enableVibration: false,
    );

    // Web 服务通知渠道（对应原项目 webChannel）
    final webChannel = AndroidNotificationChannel(
      AppConst.channelIdWeb,
      AppI18n.t('web_service'),
      description: AppI18n.t('web_service_notification'),
      playSound: false,
      enableVibration: false,
    );

    // 书源校验通知渠道（校验在后台跑，离开页面后靠通知栏反馈进度）
    final checkSourceChannel = AndroidNotificationChannel(
      AppConst.channelIdCheckSource,
      AppI18n.t('check_book_source'),
      description: AppI18n.t('check_source_service'),
      playSound: false,
      enableVibration: false,
    );

    // 创建通知渠道（对应原项目 notificationManager.createNotificationChannels）
    await androidImplementation.createNotificationChannel(downloadChannel);
    await androidImplementation.createNotificationChannel(readAloudChannel);
    await androidImplementation.createNotificationChannel(webChannel);
    await androidImplementation.createNotificationChannel(checkSourceChannel);

    AppLog().put('通知渠道创建完成');

    // 清理上次进程残留的校验通知：
    // 校验是常驻（ongoing）通知，进程被杀后不会自动消失。
    await CheckSourceNotification.cancel();
  } catch (e) {
    AppLog().put('创建通知渠道失败: $e');
  }
}
