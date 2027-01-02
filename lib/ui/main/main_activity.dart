/// 主界面 - 的 MainActivity.kt
library;

import 'package:legava/helpers/crash_handler.dart';
import 'package:legava/utils/system_utils.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:legava/utils/app_toast.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:legava/helpers/ui/display_safety.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_const.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/bottom_bar_skin_format.dart';
import 'package:legava/helpers/bottom_bar_skin_manager.dart';
import 'package:legava/helpers/clipboard_helper.dart'; // ClipboardHelper（iOS 粘贴提示）
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/config/local_config.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/helpers/source_share_passphrase.dart'; // 源分享口令编解码
import 'package:legava/helpers/storage/backup.dart';
import 'package:legava/services/http_read_aloud_service.dart';
import 'package:legava/services/base_read_aloud_service.dart'
    show ReadAloudStatus;
import 'package:legava/services/tts_read_aloud_service.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/helpers/startup_message.dart';
import 'package:legava/helpers/update/app_update.dart'; // AppUpdate, UpdateInfo
import 'package:legava/ui/about/crash_logs_dialog.dart'; // 崩溃文件查看器
import 'package:legava/ui/about/update_dialog.dart'; // UpdateDialog
import 'package:legava/ui/association/import_book_source_dialog.dart';
import 'package:legava/ui/association/import_dict_rule_dialog.dart';
import 'package:legava/ui/association/import_http_tts_dialog.dart';
import 'package:legava/ui/association/import_replace_rule_dialog.dart';
import 'package:legava/ui/association/import_rss_source_dialog.dart';
import 'package:legava/ui/association/import_theme_dialog.dart';
import 'package:legava/ui/association/import_txt_toc_rule_dialog.dart';
import 'package:legava/ui/association/on_line_import_view_model.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';

import 'main_view_model.dart';
import 'bookshelf/base_bookshelf_fragment.dart';

import 'package:legava/ui/widget/book_file_drop_target.dart'; // 拖放导入
import 'package:legava/ui/widget/shared_file_drop_target.dart'
    show handleNonBookDropToSharedFiles, SharedFileDropTarget; // 通用拖放

import 'explore/explore_page.dart';
import 'rss/rss_page.dart';
import 'my/my_page.dart';

part 'main_activity_parts.dart';

/// 主界面标签页定义
enum MainTab {
  bookshelf('bookshelf', Icons.book),
  explore('discovery', Icons.explore),
  rss('rss', Icons.rss_feed),
  my('my', Icons.person);

  final String labelKey;
  final IconData icon;

  const MainTab(this.labelKey, this.icon);
}

/// 主界面
class MainActivity extends ConsumerStatefulWidget {
  const MainActivity({super.key});

  @override
  ConsumerState<MainActivity> createState() => _MainActivityState();
}

class _MainActivityState extends ConsumerState<MainActivity>
    with WidgetsBindingObserver {
  /// 当前选中的 Tab 索引（pagePosition）
  int _currentIndex = 0;

  /// iPad 双栏左侧导航宽度比例（可拖动调整 0.18~0.35）
  double _paneFraction = 0.22;

  /// 双击退出计时（exitTime）
  DateTime? _lastBackTime;

  /// 双击退出间隔（EXIT_INTERVAL = 2000L）
  static const Duration _exitInterval = Duration(seconds: 2);

  /// 书架 Tab 重选计时（bookshelfReselected）
  DateTime? _bookshelfReselected;

  /// 发现 Tab 重选计时（exploreReselected）
  DateTime? _exploreReselected;

  /// Tab 重选间隔（300ms）
  static const Duration _reselectInterval = Duration(milliseconds: 300);

  /// EventBus 取消订阅函数列表
  final List<void Function()> _eventUnsubscribes = [];

  /// 是否已执行启动初始化
  bool _hasPostCreated = false;

  /// 是否曾被切换到后台（用于跳过冷启动时的首次 resumed）
  bool _hasBeenBackgrounded = false;

  /// 上次检查的剪贴板内容（避免对同一内容重复弹窗）
  /// 使用 static 保证 State 重建后仍能记住，避免重复弹窗
  static String? _lastCheckedClipboard;

  /// 剪贴板检查定时器（Windows 等桌面平台生命周期事件不完善，用定时器补充）
  Timer? _clipboardCheckTimer;

  /// 是否正在检查剪贴板（防止定时器重入，避免多个对话框同时弹出）
  bool _isCheckingClipboard = false;

  /// 剪贴板变化计数（iOS changeCount / Android 监听计数 / Windows 序列号）
  int? _clipboardChangeCount;

  /// 剪贴板变化事件订阅（Android/Windows 用事件，iOS 走计数轮询）
  StreamSubscription<dynamic>? _clipboardSubscription;

  /// PageView 控制器（ViewPager）
  /// 使用 NeverScrollableScrollPhysics 禁用滑动切换，仅通过控制器切换
  /// : ViewPager + FragmentStatePagerAdapter(BEHAVIOR_RESUME_ONLY_CURRENT_FRAGMENT)
  late PageController _pageController;

  /// BookshelfPageWidget 的 GlobalKey，用于调用 back() 方法
  /// : (fragmentMap[getFragmentId(0)] as? BookshelfFragment2)?.let { it.back() }
  final GlobalKey<BookshelfPageWidgetState> _bookshelfKey =
      GlobalKey<BookshelfPageWidgetState>();

  @override
  void initState() {
    super.initState();
    // 初始化 PageController（ViewPager，默认从第 0 页开始）
    // _upHomePage 可能会在 onPostCreate 中通过 jumpToPage 切换到配置的首页
    _pageController = PageController(initialPage: _currentIndex);
    WidgetsBinding.instance.addObserver(this);

    // 初始化加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(mainViewModelProvider.notifier);
      _upBottomMenu();
      _upHomePage();
      _registerEventListeners();
      // 底栏图集根目录（异步算路径，完成后刷新底栏）
      unawaited(
        BottomBarSkinManager.instance.init().then((_) {
          if (mounted) setState(() {});
        }),
      );
      // onPostCreate
      unawaited(_onPostCreate());
    });
  }

  @override
  void dispose() {
    _clipboardCheckTimer?.cancel();
    unawaited(_clipboardSubscription?.cancel());
    _clipboardSubscription = null;
    _pageController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    // onDestroy: 清除无效缓存
    unawaited(BookHelp.clearInvalidCache());
    // onDestroy: 自动备份（非 DEBUG 模式）
    // 方法名为 autoBack（Backup.kt Line 104）
    unawaited(Backup.autoBack());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // moveTaskToBack / finish 的 Flutter 实现
    // 当 app 进入后台时，Flutter 通过 AppLifecycleState 感知
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      // Windows 上 Alt-Tab 切换窗口通常只触发 inactive，不触发 paused/hidden
      // 因此将 inactive 也作为后台标志，确保切回窗口时能触发剪贴板检查
      _hasBeenBackgrounded = true;
      // 后台停止轮询：既省电，也避免在后台仍与其他进程争抢剪贴板
      // （Windows 上会抛 OpenClipboard / ERROR_ACCESS_DENIED 瞬态错误）
      _stopClipboardTimer();
    } else if (state == AppLifecycleState.resumed && _hasBeenBackgrounded) {
      _startClipboardWatcher();
      // 应用从后台回到前台，检查剪贴板
      unawaited(_checkClipboardForImport());
    }
  }

  /// 启动剪贴板监听
  ///
  /// 优先用平台**事件**（Android `OnPrimaryClipChangedListener`、
  /// Windows `WM_CLIPBOARDUPDATE`）：只在剪贴板真的变化时才触发检查，
  /// 不需要轮询；iOS 没有跨应用事件，退回 changeCount 轮询（同样免提示）。
  void _startClipboardWatcher() {
    if (!Platform.isIOS && _clipboardSubscription == null) {
      try {
        _clipboardSubscription = ClipboardHelper.changes.listen(
          (_) => unawaited(_checkClipboardForImport()),
          onError: (_) {
            // 通道不可用（旧二进制/未实现）→ 退回计数轮询
            unawaited(_clipboardSubscription?.cancel());
            _clipboardSubscription = null;
            _startClipboardTimer();
          },
          cancelOnError: true,
        );
        return;
      } catch (_) {
        // 忽略，走轮询兜底
      }
    }
    _startClipboardTimer();
  }

  /// 启动剪贴板轮询定时器（重复调用只会重建，不会叠加）
  void _startClipboardTimer() {
    _clipboardCheckTimer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkClipboardForImport(),
    );
  }

  /// 停止剪贴板轮询定时器
  ///
  /// **桌面端不停止**。Windows/macOS 上切走窗口通常只触发 inactive，而切回时
  /// 又经常不触发 resumed——一旦在这里停止，定时器可能再也无法恢复，表现为
  /// 「复制后不弹窗，必须点击一下窗口才弹」。桌面端后台读取剪贴板会抛
  /// OpenClipboard 瞬态错误，由 _checkClipboardForImport 的 try/catch 兜住，
  /// 不影响运行。
  ///
  /// 移动端仍停止以省电。
  void _stopClipboardTimer() {
    if (Platform.isAndroid || Platform.isIOS) {
      _clipboardCheckTimer?.cancel();
      _clipboardCheckTimer = null;
    }
  }

  /// 检查剪贴板是否包含可导入的链接（Flutter 新增功能，无此功能）
  ///
  /// 流程：
  /// 1. 检测剪贴板中是否包含 .json URL
  /// 2. 弹出确认对话框（检测到网址 xxx，是否读取？）
  /// 3. 用户确认后读取该网址，并检查是否为书源/订阅源/主题等有效导入类型
  /// 4. 符合条件 -> 弹出对应的导入弹窗；不符合 -> 弹出消息框提示
  /// [forceRead] 用户主动点「导入」时为 true：跳过 hasStrings 探测，直接读取
  Future<void> _checkClipboardForImport({bool forceRead = false}) async {
    // 检查功能是否开启
    //
    // 手动入口（forceRead，iOS 的「我的 → 从剪贴板导入」）**不受这个开关约束**：
    // 开关管的是「自动监听」，而 iOS 默认关闭（且系统本来也不允许后台读剪贴板）。
    // 之前两者共用一个判断，导致 iOS 上手动点导入时直接静默返回 —— 表现为
    // 「点了没反应」，而用户根本不知道该去打开另一个开关。
    if (!AppConfig.instance.clipboardImport && !forceRead) {
      // 关闭期间清空「已检测内容」记录。
      //
      // [_lastCheckedClipboard] 是 static（跨 State 重建、热重载均保留），
      // 若关闭开关时不清空，则重新打开开关后，剪贴板中仍是上次处理过的
      // 内容会被下面的 `text == _lastCheckedClipboard` 直接短路，
      // 表现为「必须重新开关一次才生效」——属系统性 bug，非调试期特有
      // （热重载保留该变量只是让它更容易被观察到）。
      _lastCheckedClipboard = null;
      return;
    }

    // 防止重入：如果正在检查（如等待用户确认对话框），跳过本次定时器触发
    if (_isCheckingClipboard) return;
    _isCheckingClipboard = true;

    try {
      // 剪贴板变化计数：先比计数，只有**内容变了**才读剪贴板。
      //
      // - iOS：UIPasteboard.changeCount（免提示；读内容才弹「允许粘贴」）
      // - Android：OnPrimaryClipChangedListener 累加的计数
      // - Windows：GetClipboardSequenceNumber()
      // 计数没变直接返回 —— 不再每 2 秒读一次内容。
      // 该平台没有计数实现（旧二进制/其它平台）时：iOS 不自动读
      //（仍可用「我的 → 从剪贴板导入」），其它平台保持读后比对逻辑。
      if (!forceRead) {
        final count = await ClipboardHelper.changeCount();
        if (count == null) {
          if (Platform.isIOS) return;
        } else {
          if (count == _clipboardChangeCount) return;
          _clipboardChangeCount = count;
        }
      }

      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;
      if (text == null || text.isEmpty) {
        // 手动触发必须有反馈：iOS 上读剪贴板会弹「允许粘贴」，用户拒绝后
        // text 为空，静默返回会让人以为功能坏了。
        if (forceRead) {
          _showClipboardImportMessage(AppI18n.t('clipboard_empty'));
        }
        return;
      }

      // 避免对同一内容重复弹窗
      // 关键修复：在检测到剪贴板变化时立即记录 _lastCheckedClipboard，
      // 而不是在处理完成后才记录。这样可避免以下场景的 bug：
      // 场景：用户在弹窗显示期间复制新内容 Y，此时 _isCheckingClipboard=true，
      // Y 不会被处理。弹窗关闭后 _lastCheckedClipboard=X，下次定时器触发时
      // text=Y 会正常处理。但如果用户在弹窗关闭后又复制 X（而非 Y），
      // 由于 _lastCheckedClipboard=X，text=X 会被短路 → "第二次复制无反应"。
      // 立即更新后：_lastCheckedClipboard 始终反映"最后检测到的剪贴板内容"，
      // 无论后续流程是否成功。导入失败时回滚以允许重试。
      // 手动「读取一次」不看这个短路：自动监听可能已经处理过同一段内容，
      // 但用户再次点「从剪贴板导入」是明确的意图，应该重新走一遍流程。
      if (!forceRead && text == _lastCheckedClipboard) return;

      // 提取 URL（匹配以 .json 结尾的 http/https URL）
      final url = _extractImportUrl(text);

      // A#33/B#6: 尝试解析源分享口令（复制口令到阅读导入...）
      if (url == null) {
        final passphraseResult = SourceSharePassphrase.decode(text);
        if (passphraseResult is PassphraseSuccess) {
          _lastCheckedClipboard = text;
          if (!mounted) return;
          final confirmed = await _confirmClipboardImportImpl(
            context,
            '${passphraseResult.url} (口令: ${passphraseResult.type.code})',
          );
          if (confirmed != true) {
            return;
          }
          if (!mounted) return;
          _showReadingLoadingDialogImpl(context);
          try {
            final importType = _passphraseTypeToImportType(
              passphraseResult.type,
            );
            if (importType == null) {
              Navigator.of(context).pop();
              _showClipboardImportMessage(
                AppI18n.t('url_not_valid_import_address'),
              );
              return;
            }
            await _showImportDialogByType(importType, passphraseResult.url);
          } finally {
            if (mounted) Navigator.of(context).pop();
          }
          return;
        } else if (passphraseResult is PassphraseExpired) {
          _lastCheckedClipboard = text;
          if (!mounted) return;
          _showClipboardImportMessage(
            AppI18n.tFormat('share_passphrase_expired', [
              passphraseResult.expiresAt,
            ]),
          );
          return;
        } else if (passphraseResult is PassphraseInvalid) {
          _lastCheckedClipboard = text;
          // 无效口令，继续尝试 URL 提取（url 为 null 时会直接返回）
        }
      }

      // 立即记录已检测到的剪贴板内容，避免定时器重复触发相同内容
      _lastCheckedClipboard = text;

      if (url == null) {
        // 非导入 URL：已记录，直接返回。
        // 手动触发时仍要给反馈，否则「复制了一段话再点导入」看起来毫无响应。
        if (forceRead) {
          _showClipboardImportMessage(
            AppI18n.t('url_not_valid_import_address'),
          );
        }
        return;
      }

      if (!mounted) return;

      // 1. 弹出确认对话框
      final confirmed = await _confirmClipboardImportImpl(context, url);

      if (confirmed != true) {
        // 用户主动取消：_lastCheckedClipboard 已在检测到变化时设置，直接返回
        return;
      }
      if (!mounted) return;

      // 2. 显示 loading 对话框（正在读取网址）
      _showReadingLoadingDialogImpl(context);

      // 3. 读取网址并检查类型
      String? importType;
      try {
        final notifier = ref.read(onLineImportViewModelProvider.notifier);
        importType = await notifier.determineType(url);
      } catch (e) {
        // 读取失败（如网络错误、SSL 握手失败等）
        // 不回滚 _lastCheckedClipboard：
        // - 回滚会导致定时器下次触发时 text(Y) != _lastCheckedClipboard(X)，
        //   重复处理 Y，同时出现错误弹窗和新的请求弹窗
        // - 回滚后用户再次复制 X，X == _lastCheckedClipboard(X) 会被短路，
        //   导致"同一链接第二次失效"
        // - 不回滚时 _lastCheckedClipboard = Y（当前剪贴板内容），
        //   定时器不会重复处理 Y，用户可通过"导入"按钮手动重试
        if (!mounted) return;
        Navigator.of(context).pop(); // 关闭 loading
        _showClipboardImportMessage(I18nFmt.readFailedArg(e));
        return;
      }

      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭 loading

      // 4. 根据类型弹出导入弹窗或错误提示
      if (importType == null) {
        // 网址不是有效导入地址：_lastCheckedClipboard 已设置，直接提示
        _showClipboardImportMessage(AppI18n.t('url_not_valid_import_address'));
        return;
      }

      await _showImportDialogByType(importType, url);
      // 导入流程完成：_lastCheckedClipboard 已在检测到变化时设置，无需重复赋值
    } catch (e) {
      // Windows 上 OpenClipboard 会因其他进程正持有剪贴板而瞬时失败：
      //   PlatformException(Clipboard error, Unable to open clipboard, 5, null)
      // 错误码 5 = ERROR_ACCESS_DENIED。这是可自愈的瞬态错误：finally 会复位
      // _isCheckingClipboard，下次定时器触发即自动重试，功能完全不受影响。
      //
      // 因此此处只做日志降噪，**不对功能做任何禁用或平台跳过**。
      const transientMarkers = [
        'Unable to open clipboard',
        'ERROR_ACCESS_DENIED',
      ];
      final message = e.toString();
      if (!transientMarkers.any(message.contains)) {
        debugPrint('剪贴板检查失败: $e');
      }
    } finally {
      _isCheckingClipboard = false;
    }
  }

  /// 从文本中提取可导入的 URL
  ///
  /// 匹配 http/https URL，路径以 .json 结尾（可能带 query 或 fragment）。
  /// 支持从包含 URL 的文本中提取第一个匹配的 URL。
  String? _extractImportUrl(String text) {
    final regex = RegExp(
      r'''https?://[^\s"'<>]+\.json(?:[?#][^\s"'<>]*)?''',
      caseSensitive: false,
    );
    final match = regex.firstMatch(text);
    return match?.group(0);
  }

  /// 将分享口令类型转换为导入类型字符串（B#6 分享口令体系）
  String? _passphraseTypeToImportType(SharePassphraseType type) {
    switch (type) {
      case SharePassphraseType.bookSource:
        return 'bookSource';
      case SharePassphraseType.rssSource:
        return 'rssSource';
      case SharePassphraseType.replaceRule:
        return 'replaceRule';
      case SharePassphraseType.tocRule:
        return 'txtRule';
      case SharePassphraseType.ttsRule:
        return 'httpTTS';
      case SharePassphraseType.dictRule:
        return 'dictRule';
      case SharePassphraseType.autoTask:
        return null; // 定时任务口令走专门的导入流程
    }
  }

  /// 显示剪贴板导入的消息框（对应"不符合条件弹出消息框"）
  void _showClipboardImportMessage(String message) =>
      _showClipboardImportMessageImpl(
        context: context,
        message: message,
        state: this,
      );

  /// 根据导入类型显示对应的导入对话框
  ///
  /// 对应 OnLineImportActivity._determineType 中的 switch 逻辑
  Future<void> _showImportDialogByType(String type, String url) async {
    if (!mounted) return;

    Widget? dialog;
    switch (type) {
      case 'bookSource':
        dialog = ImportBookSourceDialog(source: url);
      case 'rssSource':
        dialog = ImportRssSourceDialog(source: url);
      case 'replaceRule':
        dialog = ImportReplaceRuleDialog(source: url);
      case 'txtRule':
        dialog = ImportTxtTocRuleDialog(source: url);
      case 'httpTTS':
        dialog = ImportHttpTtsDialog(source: url);
      case 'dictRule':
        dialog = ImportDictRuleDialog(source: url);
      case 'theme':
        dialog = ImportThemeDialog(source: url);
      case 'readConfig':
        // 阅读配置（ZIP 文件）需要特殊处理：获取字节并导入
        await _importReadConfigFromClipboard(url);
        return;
      default:
        _showClipboardImportMessage(I18nFmt.importTypeUnrecognizedArg(type));
        return;
    }

    if (!mounted) return;
    await _showImportDialogImpl(context, dialog);
  }

  /// 导入阅读配置（对应 OnLineImportActivity._importReadConfig）
  Future<void> _importReadConfigFromClipboard(String url) async {
    try {
      final notifier = ref.read(onLineImportViewModelProvider.notifier);
      final bytes = await notifier.getBytes(url);

      if (bytes != null && mounted) {
        await notifier.importReadConfig(bytes);
        if (!mounted) return;
        _showImportSuccessDialogImpl(context);
      }
    } catch (e) {
      _showClipboardImportMessage(I18nFmt.importFailedArg(e));
    }
  }

  /// 构建动态 Tab 列表（upBottomMenu）
  ///
  /// 根据 AppConfig.showDiscovery 和 AppConfig.showRSS 动态构建
  List<MainTab> get _visibleTabs {
    final tabs = <MainTab>[MainTab.bookshelf];
    if (AppConfig.instance.showDiscovery) {
      tabs.add(MainTab.explore);
    }
    if (AppConfig.instance.showRSS) {
      tabs.add(MainTab.rss);
    }
    tabs.add(MainTab.my);
    return tabs;
  }

  /// 获取当前可见 Tab 对应的页面列表
  ///
  /// 书架页面根据 AppConfig.bookGroupStyle 选择样式（getFragmentId）
  /// bookGroupStyle == 1 使用 style2，否则使用 style1
  /// BookshelfPageWidget 内部已根据 bookGroupStyle 处理样式切换
  ///
  /// 注意：不能使用 const 构造，因为 BookshelfPageWidget 需要传入 GlobalKey
  List<Widget> get _visiblePages {
    // 书架页支持从外部（文件管理器 / 其他 App）拖入书籍文件导入，
    // 与本地导入页共用 BookFileDropTarget，拖放行为完全一致。
    final pages = <Widget>[
      BookFileDropTarget(
        // 非书籍文件（源/字体/文本等）交给接收分享窗口，
        // 必须在 onDrop 内先 saveTo 落盘：回调返回后插件会删暂存文件。
        onNonBookFiles: handleNonBookDropToSharedFiles,
        child: BookshelfPageWidget(key: _bookshelfKey),
      ),
    ];
    // 其它页面（发现/RSS/我的）拖入任何文件都走接收分享窗口
    if (AppConfig.instance.showDiscovery) {
      pages.add(const SharedFileDropTarget(child: ExplorePage()));
    }
    if (AppConfig.instance.showRSS) {
      pages.add(const SharedFileDropTarget(child: RssPage()));
    }
    pages.add(const SharedFileDropTarget(child: MyPage()));
    return pages;
  }

  /// 更新底部菜单（upBottomMenu）
  void _upBottomMenu() {
    // 重建时 _visibleTabs 会自动根据配置变化
    setState(() {});
  }

  /// 设置默认首页（upHomePage）
  void _upHomePage() {
    final defaultHomePage = AppConfig.instance.defaultHomePage;
    final tabs = _visibleTabs;
    int targetIndex = 0;

    switch (defaultHomePage) {
      case 'bookshelf':
        targetIndex = 0;
      case 'explore':
        if (AppConfig.instance.showDiscovery) {
          targetIndex = tabs.indexOf(MainTab.explore);
          if (targetIndex < 0) targetIndex = 0;
        }
      case 'rss':
        if (AppConfig.instance.showRSS) {
          targetIndex = tabs.indexOf(MainTab.rss);
          if (targetIndex < 0) targetIndex = 0;
        }
      case 'my':
        targetIndex = tabs.indexOf(MainTab.my);
        if (targetIndex < 0) targetIndex = 0;
    }

    // viewPagerMain.setCurrentItem(index, false)
    // jumpToPage 无动画切换，与setCurrentItem(index, false) 一致
    if (_pageController.hasClients) {
      _pageController.jumpToPage(targetIndex);
    }
    setState(() {
      _currentIndex = targetIndex;
    });
  }

  /// 注册 EventBus 事件监听（observeLiveBus）
  void _registerEventListeners() {
    // 监听 RECREATE 事件（observeEvent(EventBus.RECREATE)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.recreate, (_) {
        if (!mounted) return;
        // recreate()：在 super.recreate() 前调用书架 upSort()
        // 避免重启太快 fragment 不重建导致排序未刷新
        _bookshelfKey.currentState?.upSort();
        // super.recreate()：重建界面
        setState(() {});
      }),
    );

    // 底栏图集导入 / 切换 / 删除后刷新（对应EventBus.BOTTOM_BAR_SKIN）
    _eventUnsubscribes.add(
      observeEvent(EventBus.bottomBarSkin, (_) {
        if (mounted) setState(() {});
      }),
    );

    // 监听 NOTIFY_MAIN 事件（observeEvent(EventBus.NOTIFY_MAIN)）
    _eventUnsubscribes.add(
      observeEvent(EventBus.notifyMain, (data) {
        if (!mounted) return;
        final rebuild = data is bool && data;
        setState(() {
          _upBottomMenu();
          if (rebuild) {
            // viewPagerMain.setCurrentItem(bottomMenuCount - 1, false)
            _currentIndex = _visibleTabs.length - 1;
          }
        });
        // 同步 PageController（viewPagerMain.setCurrentItem）
        if (rebuild && _pageController.hasClients) {
          _pageController.jumpToPage(_currentIndex);
        }
      }),
    );

    // 手动「从剪贴板导入」：iOS 不能自动访问剪贴板（系统会弹粘贴确认），
    // 由用户在「我的」里主动触发，这里读取一次后走原有导入流程。
    _eventUnsubscribes.add(
      observeEvent(EventBus.importFromClipboard, (_) {
        if (!mounted) return;
        unawaited(_checkClipboardForImport(forceRead: true));
      }),
    );

    // 监听 threadCount 变化（observeEvent<String>(PreferKey.threadCount) { viewModel.upPool() }）
    _eventUnsubscribes.add(
      observeEvent(PreferKey.threadCount, (_) {
        ref.read(mainViewModelProvider.notifier).upPool();
      }),
    );
  }

  /// 启动后初始化（onPostCreate）
  Future<void> _onPostCreate() async {
    if (_hasPostCreated) return;
    _hasPostCreated = true;

    // 隐私协议（privacyPolicy）
    if (!await _privacyPolicy()) return;

    // 版本更新日志（upVersion）
    await _upVersion();

    // 设置本地密码（setLocalPassword）
    await _setLocalPassword();

    // 崩溃日志提示（notifyAppCrash）
    _notifyAppCrash();

    // WebDav 备份同步检查（backupSync）
    unawaited(_backupSync());

    // 自动更新书籍（autoRefreshBook）
    if (AppConfig.instance.autoRefreshBook) {
      Future.delayed(const Duration(seconds: 1), () {
        if (!mounted) return;
        unawaited(ref.read(mainViewModelProvider.notifier).upAllBookToc());
      });
    }

    // 延迟3秒执行后台任务（viewModel.postLoad()）
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      unawaited(_postLoad());
    });

    // 启动剪贴板监听：Android/Windows 用平台事件（变化时才触发），
    // iOS 用 changeCount 轮询（免提示）。桌面端 Alt-Tab 不一定触发
    // AppLifecycleState，事件与轮询都能覆盖。
    // 在 _onPostCreate 末尾启动，避免与隐私协议等启动对话框冲突。
    _startClipboardWatcher();
  }

  /// 版本更新日志（upVersion Line 221-244）
  ///
  /// 版本变化时：
  /// - 首次打开显示帮助
  /// - 非 DEBUG 模式显示更新日志
  ///
  /// 注意：必须先等待 DefaultData.upVersion() 完成，再设置 versionCode
  /// 否则 DefaultData.upVersion() 会因 versionCode 已更新而跳过默认数据导入
  Future<void> _upVersion() async {
    final currentVersionCode = await AppConst.versionCode;
    if (LocalConfig.versionCode == currentVersionCode) {
      // 版本未变化：正是在这个分支里做「自动检查软件更新」
      //（MainActivity.upVersion 中 versionCode 相等时才 check）
      await _checkAppUpdateIfNeeded();
      return;
    }

    // 先确保默认数据导入完成（App.onCreate 中先调用 DefaultData.upVersion()）
    await DefaultData.upVersion();

    // 再更新版本号（MainActivity.upVersion() 写入 versionCode）
    LocalConfig.versionCode = currentVersionCode;

    if (!mounted) return;

    // 【有意偏离】在首次进入弹 appHelp.md、升级后弹 updateLog.md。
    // 本端按产品要求：保留进入应用的弹窗框架，但内容改为从网络地址读取；
    // 不再读本地资产、不再区分首次/升级、不再分 DEBUG 与否。
    // TODO: 配置实际的「启动公告」网络地址（Markdown 文本），目前留空，
    //       地址为空或读取失败时不弹窗，后续需要显示消息时直接弹。
    await _showStartupMessageIfAny();
  }

  /// 启动公告：从网络读取内容，由内容本身决定是否弹窗
  ///
  /// 【有意偏离】是首次弹 appHelp.md、升级弹 updateLog.md 的
  /// 本地资产方案；本地读取能力保留在「关于」页手动查看，启动时不再主动弹。
  ///
  /// TODO: 填入实际的启动公告地址。返回内容支持两种格式：
  ///   - JSON：{"show": true, "id": "2026-11-17", "content": "## 公告\n正文"}
  ///     `show=false` 不弹；`id` 相同只弹一次（见 LocalConfig.startupMessageId）
  ///   - 纯 Markdown：非空即弹（不带 id，每次启动都会弹）
  /// 详见 [parseStartupMessage]。地址留空时本方法恒为 no-op。
  static const String _startupMessageUrl = '';

  Future<void> _showStartupMessageIfAny() async {
    final url = _startupMessageUrl.trim();
    if (url.isEmpty) return;
    String raw;
    try {
      final response = await HttpHelper().dio.get<String>(url);
      raw = response.data ?? '';
    } catch (e) {
      AppLog().put('读取启动公告失败：$e', error: e);
      return;
    }
    final message = parseStartupMessage(raw);
    if (!message.shouldShow) return;
    // 带 id 的公告只弹一次；没有 id 的不去重（每次启动都弹）
    if (message.id != null && LocalConfig.startupMessageId == message.id) {
      return;
    }
    if (!mounted) return;
    await _showUpdateLogDialogImpl(context, message.content);
    if (message.id != null) {
      LocalConfig.startupMessageId = message.id;
    }
  }

  /// 自动检查软件更新（MainActivity.upVersion 里的 AppUpdate 检查）
  ///
  /// 行为：
  /// - 仅当本地 versionCode 与当前一致（即本次启动没有版本变化）时检查
  /// - 受 AppConfig.autoUpdateVariant 控制，默认开启
  /// - 每 24 小时最多检查一次（LocalConfig.lastCheckUpdate）
  ///
  /// iOS 不做：App Store 版本应走系统更新，应用内提示非商店更新有审核风险。
  Future<void> _checkAppUpdateIfNeeded() async {
    if (Platform.isIOS) return;
    if (!AppConfig.instance.autoUpdateVariant) return;

    final last = AppConfig.instance.lastCheckUpdate;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (last > 0 && now - last < const Duration(hours: 24).inMilliseconds) {
      return;
    }

    try {
      final gitHubUpdate = AppUpdate.gitHubUpdate;
      if (gitHubUpdate == null) return;

      final updateInfo = await gitHubUpdate.check();
      // 无论是否有更新都记下时间，避免失败/无更新时反复请求
      AppConfig.instance.lastCheckUpdate = now;

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => UpdateDialog(updateInfo: updateInfo),
      );
    } catch (_) {
      // 检查失败不打扰用户，下次启动再试
    }
  }

  /// 设置本地密码（setLocalPassword Line 249-271）
  Future<void> _setLocalPassword() =>
      _setLocalPasswordImpl(context: context, state: this);

  /// 后台加载任务（MainViewModel.postLoad Line 227-235）
  ///
  /// 检查默认数据并补充缺失项
  Future<void> _postLoad() async {
    try {
      final count = await appDb.httpTTSDao.count;
      if (count == 0) {
        await DefaultData.importDefaultHttpTts();
      }
    } catch (e) {
      debugPrint('postLoad 执行失败: $e');
    }
  }

  /// 隐私协议对话框（privacyPolicy Line 200-216）
  Future<bool> _privacyPolicy() =>
      _privacyPolicyImpl(context: context, state: this);

  /// 崩溃日志提示（notifyAppCrash）
  void _notifyAppCrash() => _notifyAppCrashImpl(context: context, state: this);

  /// WebDav 备份同步检查（backupSync）
  Future<void> _backupSync() async {
    if (!AppConfig.instance.autoCheckNewBackup) return;

    try {
      final lastBackupFile = await AppWebDav.lastBackUp();
      if (lastBackupFile == null) return;

      final lastModify = lastBackupFile['lastModify'] as int? ?? 0;
      if (lastModify - LocalConfig.lastBackup >
          const Duration(minutes: 1).inMilliseconds) {
        LocalConfig.lastBackup = lastModify;
        if (!mounted) return;
        _showBackupRestoreDialogImpl(context, lastBackupFile, this);
      }
    } catch (e) {
      // 忽略备份同步错误
    }
  }

  /// 检查 TTS 是否暂停中（BaseReadAloudService.pause）
  bool get _isTtsPaused {
    final ttsStatus = TtsReadAloudService().ttsStatus;
    final httpStatus = HttpReadAloudService().status;
    // TTS 暂停中 或 HTTP TTS 暂停中
    return ttsStatus == TtsStatus.paused ||
        httpStatus == ReadAloudStatus.paused;
  }

  /// 检查 TTS 是否正在运行（非空闲状态）
  bool get _isTtsRunning {
    final ttsStatus = TtsReadAloudService().ttsStatus;
    final httpStatus = HttpReadAloudService().status;
    return ttsStatus != TtsStatus.idle ||
        httpStatus == ReadAloudStatus.playing ||
        httpStatus == ReadAloudStatus.paused;
  }

  /// 处理返回键（onBackPressedDispatcher.addCallback）
  ///
  /// 逻辑：
  /// 1. 非书架页先回到书架
  /// 2. 书架页 BookshelfFragment2.back() 回退子分组
  /// 3. 书架页第一次按返回显示 Toast "再按一次退出"
  /// 4. 2秒内再按返回退出
  /// 5. 如果 TTS 暂停中则 finish()，否则 moveTaskToBack(true)
  Future<bool> _handleBackPress() async {
    final tabs = _visibleTabs;
    final bookshelfIndex = tabs.indexOf(MainTab.bookshelf);

    // 非书架页先回到书架（pagePosition != 0）
    if (_currentIndex != bookshelfIndex) {
      if (_pageController.hasClients) {
        _pageController.jumpToPage(bookshelfIndex);
      }
      setState(() {
        _currentIndex = bookshelfIndex;
      });
      return false;
    }

    // 书架页：先尝试回退子分组（(fragmentMap[getFragmentId(0)] as? BookshelfFragment2)?.back()）
    if (_bookshelfKey.currentState?.back() == true) {
      return false;
    }

    // 书架页双击退出逻辑
    final now = DateTime.now();
    if (_lastBackTime == null ||
        now.difference(_lastBackTime!) > _exitInterval) {
      // 第一次按返回，显示 Toast
      _lastBackTime = now;
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            // R.string.double_click_exit = "再按一次退出程序"
            content: Text('double_click_exit'.getString(context)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return false;
    }

    // 2秒内再按返回
    if (_isTtsPaused) {
      // TTS 暂停中则 finish()（finish()）
      unawaited(SystemNavigator.pop());
    } else if (_isTtsRunning) {
      // TTS 运行中则 moveTaskToBack（moveTaskToBack(true)）
      // Flutter 中使用 moveToBackground，需要通过 platform channel 实现
      // 退到后台
      unawaited(SystemChannels.platform.invokeMethod('SystemNavigator.pop'));
    } else {
      // 无 TTS 运行，直接退出
      unawaited(SystemNavigator.pop());
    }
    return true;
  }

  /// 处理 Tab 点击（onNavigationItemSelected + onNavigationItemReselected）
  void _onTabSelected(int index) {
    final tabs = _visibleTabs;
    if (index == _currentIndex) {
      // Tab 重选行为（onNavigationItemReselected）
      _onTabReselected(tabs[index]);
      return;
    }
    // ViewPager.setCurrentItem（通过控制器切换页面）
    if (_pageController.hasClients) {
      _pageController.jumpToPage(index);
    }
    setState(() {
      _currentIndex = index;
    });
  }

  /// Tab 重选行为（onNavigationItemReselected）
  void _onTabReselected(MainTab tab) {
    final now = DateTime.now();
    switch (tab) {
      case MainTab.bookshelf:
        // 双击书架 Tab 回到顶部（300ms 间隔双击 gotoTop）
        if (_bookshelfReselected == null ||
            now.difference(_bookshelfReselected!) > _reselectInterval) {
          _bookshelfReselected = now;
        } else {
          // 双击：回到顶部（通过 EventBus 通知书架页面）
          postEvent(EventBus.bookshelfGotoTop);
        }
      case MainTab.explore:
        // 双击发现 Tab 折叠分组（300ms 间隔双击 compressExplore）
        if (_exploreReselected == null ||
            now.difference(_exploreReselected!) > _reselectInterval) {
          _exploreReselected = now;
        } else {
          // 双击：折叠分组并滚动到顶部（通过 EventBus 通知发现页面）
          postEvent(EventBus.exploreCompress);
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // 本页只用到 upBooksCount（底部角标）。
    // 原先 watch 整个 mainViewModelProvider，任何状态变更都会重建
    // PageView 及其 4 个子页面；改为 select 后只有角标数字变化才重建。
    final upBooksCount = ref.watch(
      mainViewModelProvider.select((s) => s.upBooksCount),
    );
    final tabs = _visibleTabs;
    final pages = _visiblePages;

    // 确保当前索引不超出范围
    if (_currentIndex >= tabs.length) {
      _currentIndex = tabs.length - 1;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPress();
      },
      child: Scaffold(
        // 键盘弹出时不压缩整体布局：底部导航固定贴底，不再被输入法顶起，
        // 也不会在键盘上方留出空白条（对应MainActivity insets 修复）。
        // 各子页面自带 Scaffold，输入框的避让由各自页面处理。
        resizeToAvoidBottomInset: false,
        // 让 body 延伸到 bottomNavigationBar 底部：否则 iOS 上
        // Home Indicator 那块是 body 的空白，不是导航栏背景，
        // 看起来就是「底栏下方一条空白」。栏背景由自身画到屏幕底。
        extendBody: true,
        // ViewPager + FragmentStatePagerAdapter(BEHAVIOR_RESUME_ONLY_CURRENT_FRAGMENT)
        // + offscreenPageLimit = 3（4 个 Tab 全部保活）
        // 使用 PageView 实现懒加载（首次仅构建当前页），配合 _KeepAliveWrapper 保活已访问页面
        // NeverScrollableScrollPhysics 禁用滑动手势，仅通过 _pageController.jumpToPage 切换
        // extendBody=true 让底栏背景延伸到底部安全区，但子页自身的 Scaffold
        // 会因此铺满全屏，导致底部列表项被导航栏遮挡。给 body 预留导航栏高度，
        // 内容区恰好停在底栏上沿，底栏背景仍由 bottomNavigationBar 画满。
        body: LayoutBuilder(
          builder: (context, constraints) {
            // 平板/折叠屏优化开启且窗口足够大时，左侧为导航栏、右侧为内容区；
            // 阅读正文等详情路由仍由 go_router 全屏呈现（上游「阅读正文保持全屏」）。
            if (SystemUtils.isTwoPane(
              AppConfig.instance.tabletFoldOptimization,
              constraints.maxWidth,
              constraints.maxHeight,
            )) {
              return _buildTwoPaneBody(context, tabs, pages, constraints);
            }
            return Padding(
              padding: EdgeInsets.only(bottom: _bottomNavHeight(context)),
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: pages
                    .map((page) => _KeepAliveWrapper(child: page))
                    .toList(),
              ),
            );
          },
        ),
        // ThemeBottomNavigationVIew（继承 BottomNavigationView, Material 2）
        // 特性：
        //   - itemIconTintList: 默认=secondaryTextColor(bg), 选中=accentColor
        //   - itemActiveIndicatorStyle = transparent（无圆角矩形指示器）
        //   - labelVisibilityMode = unlabeled（隐藏标签）
        //   - itemBackground: 默认矩形 ripple 覆盖整个 item 区域（非圆角矩形）
        // Flutter 适配: 自定义实现（不使用 NavigationBar/M3）
        //   - InkWell 确保覆盖整个 item 区域（矩形，非圆角矩形）
        //   - hoverColor/splashColor selector_image.xml
        //   - 选中图标=accentColor, 默认图标=secondaryTextColor
        bottomNavigationBar:
            SystemUtils.isTwoPane(
              AppConfig.instance.tabletFoldOptimization,
              MediaQuery.sizeOf(context).width,
              MediaQuery.sizeOf(context).height,
            )
            ? null
            : _buildBottomNav(tabs, upBooksCount),
      ),
    );
  }

  /// iPad / 折叠屏双栏主体：左侧导航 + 可拖动分割线 + 右侧内容
  Widget _buildTwoPaneBody(
    BuildContext context,
    List<MainTab> tabs,
    List<Widget> pages,
    BoxConstraints constraints,
  ) {
    final theme = Theme.of(context);
    final accent = Color(ThemeConfig.getAccentColor());
    final bottomBg = Color(AppConfig.instance.curBottomBackgroundColor);
    final topInset = MediaQuery.paddingOf(context).top;
    return Row(
      children: [
        SizedBox(
          width: constraints.maxWidth * _paneFraction,
          child: Padding(
            padding: EdgeInsets.only(top: topInset),
            child: NavigationRail(
              extended: true,
              backgroundColor: bottomBg,
              selectedIndex: _currentIndex.clamp(0, tabs.length - 1),
              onDestinationSelected: (index) {
                unawaited(HapticFeedback.selectionClick());
                _onTabSelected(index);
              },
              selectedLabelTextStyle: TextStyle(
                color: accent,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelTextStyle: const TextStyle(fontSize: 13),
              destinations: [
                for (final tab in tabs)
                  NavigationRailDestination(
                    icon: Icon(tab.icon),
                    label: Text(tab.labelKey.getString(context)),
                  ),
              ],
            ),
          ),
        ),
        GestureDetector(
          // 分割线可拖动调整左右比例（0.18~0.35）
          onHorizontalDragUpdate: (details) {
            setState(() {
              _paneFraction =
                  (_paneFraction + details.delta.dx / constraints.maxWidth)
                      .clamp(0.18, 0.35);
            });
          },
          child: MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: Container(
              width: 6,
              color: theme.dividerColor.withValues(alpha: 0.4),
            ),
          ),
        ),
        Expanded(
          child: PageView(
            controller: _pageController,
            physics: const NeverScrollableScrollPhysics(),
            children: pages
                .map((page) => _KeepAliveWrapper(child: page))
                .toList(),
          ),
        ),
      ],
    );
  }

  /// 构建底部导航栏（ThemeBottomNavigationVIew）
  ///
  /// 使用 BottomNavigationView (Material 2)：
  /// - itemIconTintList: 默认=secondaryTextColor(bg), 选中=accentColor
  /// - itemActiveIndicatorStyle = transparent（无圆角矩形指示器）
  /// - labelVisibilityMode = unlabeled（隐藏标签）
  /// - itemBackground: 默认矩形 ripple 覆盖整个 item 区域（非圆角矩形）
  ///
  /// Flutter 适配：自定义实现，使用 InkWell 确保覆盖整个区域
  /// 不使用 NavigationBar (M3) 因为其 overlayColor 为圆角矩形
  /// 图标下方标签高度（本端增强，对齐平台常见 TabBar 标签）
  static const double _navLabelHeight = 20.0;

  /// 内容区高度（不含底部安全区）
  ///
  /// iOS UITabBar 是 49pt 含图标与标签；其它平台沿用可配图标区 + 标签。
  static double _navContentHeight(BuildContext context) =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? 49.0
      : AppConfig.instance.bottomBarHeight + _navLabelHeight;

  /// 底部导航栏总高度（内容区 + 底部安全区）
  static double _bottomNavHeight(BuildContext context) =>
      _navContentHeight(context) + MediaQuery.viewPaddingOf(context).bottom;

  Widget _buildBottomNav(List<MainTab> tabs, int upBooksCount) {
    final theme = Theme.of(context);
    // iOS 原生 UITabBar：图标区高度 = 配置值，背景延伸到底部安全区，
    // 图标本身排在 Home Indicator 上方。
    // 注意不能再套 SafeArea —— extendBody=true 后 Scaffold 已把栏放到
    // 屏幕底，内部 SafeArea 会二次吃掉 34pt 把图标挤扁。
    final bottomSafeArea = MediaQuery.viewPaddingOf(context).bottom;
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    final contentHeight = _navContentHeight(context);
    final iconSize = isIOS
        ? (AppConfig.instance.bottomBarIconSize * 0.65).clamp(20.0, 26.0)
        : AppConfig.instance.bottomBarIconSize;
    final barHeight = contentHeight + bottomSafeArea;
    final bottomBg =
        theme.bottomNavigationBarTheme.backgroundColor ??
        theme.colorScheme.surface;
    final accentColor = Color(ThemeConfig.getAccentColor());
    final isBottomBgLight = ColorUtils.isColorLight(bottomBg);
    final secondaryTextColor = ColorUtils.getSecondaryTextColor(
      isBottomBgLight,
    );

    // EInk 模式：白色背景 + 顶部边框（bg_eink_border_top）
    final bgColor = AppConfig.instance.isEInkMode ? Colors.white : bottomBg;
    final showTopBorder = AppConfig.instance.isEInkMode;

    // ThemeBottomNavigationVIew.init: elevation = context.elevation。
    // 主页面底部栏是自定义 Material + Row，不走 BottomNavigationBarTheme，
    // 主题里配 elevation 对它无效，必须自己画。
    // Flutter 的 Material 阴影朝下（底部栏会画到屏幕外），所以用向上的
    // BoxShadow，与 SelectActionBar 一致。EInk 模式 elevation 为 0，
    // 只保留顶部边框。
    final barElevation = AppConfig.instance.elevation.toDouble();

    // iOS 原生 UITabBar：背景延伸到屏幕底部（含 Home Indicator），
    // 图标排在安全区上方。这里同构：外层 SizedBox 定总高并把背景画到底，
    // 内层 SafeArea 只约束内容，避免底部多出一段空背景导致「栏偏高」。
    // DecoratedBox 必须带 color，否则半透明阴影会整片压暗栏背景。
    // Material 用 transparency 只提供 ink surface，不遮挡点击涟漪。
    return SizedBox(
      height: barHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bgColor,
          border: showTopBorder
              ? const Border(top: BorderSide(color: Color(0x66666666)))
              : null,
          // ThemeBottomNavigationVIew 的 elevation：
          // Android 是四周柔和的 ambient 阴影，不是一条黑边。
          boxShadow: barElevation > 0
              ? [
                  BoxShadow(
                    // 暗色背景上黑阴影没有对比度，分隔看不出来；改用微亮
                    // 上边缘（Material 暗色 elevation 用 overlay 提亮的思路）。
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.black.withValues(alpha: 0.10),
                    blurRadius: barElevation * 1.5,
                    offset: Offset(0, -barElevation),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          // 底部 padding 只取安全区的一部分：完全留满会让图标区上方
          // 出现一整条空白（Home Indicator 区），视觉上像底栏被截断。
          // 下移图标填充空白，同时留 60% 给手势条，不会误触。
          // 背景由外层 DecoratedBox 画满整个 barHeight（含安全区）。
          child: Padding(
            padding: EdgeInsets.only(
              bottom: DisplaySafety.bottomContentInsetOf(context),
            ),
            // 图标区定高：否则 Row 会被拉伸到 barHeight - padding
            // （= 49 + 34 - 13.6 ≈ 69pt），自动模式下显得过高。
            // 剩余高度留给底部背景，不参与布局。
            child: SizedBox(
              height: contentHeight,
              child: Row(
                children: List.generate(tabs.length, (index) {
                  final tab = tabs[index];
                  final isSelected = index == _currentIndex;
                  final iconColor = isSelected
                      ? accentColor
                      : secondaryTextColor;

                  // 图集模式：用自定义图片替换内置图标。
                  // getStateDrawable 在图片模式下不套 tint，这里同样
                  // 不给图片染色；未选图缺失时用选中图 + 40% 透明度。
                  final skinIcon = BottomBarSkinManager.instance
                      .resolveIconSync(
                        bottomBarSkinSlotForTab(tab.name),
                        isSelected,
                      );
                  Widget iconWidget;
                  if (skinIcon != null) {
                    Widget image = Image.file(
                      skinIcon.file,
                      width: iconSize,
                      height: iconSize,
                      fit: BoxFit.contain,
                    );
                    if (skinIcon.faded) {
                      image = Opacity(opacity: 0.4, child: image);
                    }
                    iconWidget = image;
                  } else {
                    iconWidget = Icon(
                      tab.icon,
                      color: iconColor,
                      size: iconSize,
                    );
                  }
                  // 书架 Tab 显示更新数量角标（BadgeView）
                  if (tab == MainTab.bookshelf && upBooksCount > 0) {
                    iconWidget = Badge(
                      backgroundColor: isIOS ? const Color(0xFFFF3B30) : null,
                      label: Text(
                        '$upBooksCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                      child: iconWidget,
                    );
                  }

                  return Expanded(
                    child: InkWell(
                      onTap: () {
                        unawaited(HapticFeedback.selectionClick());
                        _onTabSelected(index);
                      },
                      // selector_image.xml:
                      //   pressed=#63ACACAC, focused=#63858585
                      // 覆盖整个 item 区域（矩形，非圆角矩形）
                      // iOS UITabBar 无 Material 矩形 ripple
                      hoverColor: isIOS
                          ? Colors.transparent
                          : const Color(0x63858585),
                      splashColor: isIOS
                          ? Colors.transparent
                          : const Color(0x63ACACAC),
                      highlightColor: isIOS
                          ? Colors.transparent
                          : const Color(0x63ACACAC),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          iconWidget,
                          SizedBox(height: isIOS ? 1 : 2),
                          Text(
                            tab.labelKey.getString(context),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: iconColor,
                              fontSize: isIOS ? 10 : 11,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 保活包装器（ViewPager.offscreenPageLimit = 3）
///
/// PageView 默认仅保活当前页及少量相邻页。使用 offscreenPageLimit = 3
/// 保活全部 4 个 Tab。此包装器通过 AutomaticKeepAliveClientMixin 实现：
/// - 首次访问时构建页面（懒加载，对应 FragmentStatePagerAdapter 行为）
/// - 访问后保活在内存中，切换 Tab 不重建（对应 offscreenPageLimit = 3）
class _KeepAliveWrapper extends StatefulWidget {
  final Widget child;

  const _KeepAliveWrapper({required this.child});

  @override
  State<_KeepAliveWrapper> createState() => _KeepAliveWrapperState();
}

class _KeepAliveWrapperState extends State<_KeepAliveWrapper>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
