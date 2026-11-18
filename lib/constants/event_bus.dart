/// 事件总线常量 - 对应原 Android 项目的 EventBus.kt
///
/// 用于应用内组件间通信的事件名称定义
library;

import 'dart:async';

/// 事件总线 - 对应原项目 LiveEventBus
///
/// Flutter 优化实现，使用 StreamController 替代 LiveEventBus
class EventBus {
  /// 媒体按钮
  static const String mediaButton = 'mediaButton';

  /// 重建界面
  static const String recreate = 'RECREATE';

  /// 底栏图集导入 / 切换 / 删除后刷新主页面底栏
  static const String bottomBarSkin = 'bottomBarSkin';

  /// 手动「从剪贴板导入」（iOS 不能自动访问剪贴板，只能由用户触发）
  static const String importFromClipboard = 'importFromClipboard';

  /// 更新书架
  static const String upBookShelf = 'upBookToc';

  /// 书架刷新
  static const String bookshelfRefresh = 'bookshelfRefresh';

  /// 书架回到顶部（对应原项目 BaseBookshelfFragment.gotoTop）
  static const String bookshelfGotoTop = 'bookshelfGotoTop';

  /// 发现页折叠分组并滚动到顶部（对应原项目 ExploreFragment.compressExplore）
  static const String exploreCompress = 'exploreCompress';

  /// 朗读状态
  static const String aloudState = 'aloud_state';

  /// TTS进度
  static const String ttsProgress = 'ttsStart';

  /// 段落朗读：某个完整显示项开始朗读（对应上游 PARAGRAPH_TTS_START）
  ///
  /// 载荷为 `ParagraphTtsStart`：一个显示项被切成多个 chunk 时只发一次，
  /// UI 据此把该段滚进视口并重算高亮。
  static const String paragraphTtsStart = 'paragraphTtsStart';

  /// 段落朗读：朗读服务停止（对应上游 PARAGRAPH_TTS_STOP）
  static const String paragraphTtsStop = 'paragraphTtsStop';

  /// 音频数据源
  static const String audioDs = 'audioDs';

  /// 朗读数据源
  static const String readAloudDs = 'readAloudDs';

  /// 朗读按章节定时剩余数（对应原项目 EventBus.READ_ALOUD_CHAPTER_STOP）
  ///
  /// 载荷为剩余章节数（int），0 表示未启用章节定时。
  static const String readAloudChapterStop = 'readAloudChapterStop';

  /// 朗读位置跟随状态变化（对应原项目 EventBus.READ_ALOUD_FOLLOW）
  ///
  /// 载荷为 bool：true 跟随显示页，false 已脱离（朗读原位继续）。
  static const String readAloudFollow = 'readAloudFollow';

  /// 重新显示朗读悬浮控件（值 1 = 同时恢复默认位置）
  ///
  /// 对应上游 PreferKey.readAloudControlsReveal / readAloudControlsReset
  /// 两个动作型设置项——它们要作用到阅读页里的控件实例，故走事件。
  static const String readAloudControlsReveal = 'readAloudControlsReveal';

  /// 重新导入本书书源（对应上游 ReadBookViewModel.pendingSourceReimport）
  ///
  /// 载荷为 [bookUrl, sourceUrl, sourceJson] 三元组。
  static const String sourceReimport = 'sourceReimport';

  /// 电池变化
  static const String batteryChanged = 'batteryChanged';

  /// 时间变化
  static const String timeChanged = 'timeChanged';

  /// 更新配置
  static const String upConfig = 'upConfig';

  /// 段落阅读模式三个开关变化（对应上游 MoreConfigDialog -> updateParagraphMode）
  ///
  /// 纯通知型事件，无载荷；阅读页收到后重建段落视图并刷新控制/进度显示。
  static const String paragraphReadMode = 'paragraphReadMode';

  /// 音频副标题
  static const String audioSubTitle = 'audioSubTitle';

  /// 音频状态
  static const String audioState = 'audioState';

  /// 音频进度
  static const String audioProgress = 'audioProgress';

  /// 音频缓冲进度
  static const String audioBufferProgress = 'audioBufferProgress';

  /// 音频大小
  static const String audioSize = 'audioSize';

  /// 音频速度
  static const String audioSpeed = 'audioSpeed';

  /// 通知主界面
  static const String notifyMain = 'notifyMain';

  /// Web服务
  static const String webService = 'webService';

  /// 更新下载
  static const String upDownload = 'upDownload';

  /// 更新下载状态
  static const String upDownloadState = 'upDownloadState';

  /// 保存内容
  static const String saveContent = 'saveContent';

  /// 校验书源
  static const String checkSource = 'checkSource';

  /// 校验书源完成
  static const String checkSourceDone = 'checkSourceDone';

  /// 提示颜色
  static const String tipColor = 'tipColor';

  /// 书源变更
  static const String sourceChanged = 'sourceChanged';

  /// 刷新书籍详情（对应上游 EventBus.REFRESH_BOOK_INFO）
  static const String refreshBookInfo = 'refreshBookInfo';

  /// 刷新书籍目录（对应上游 EventBus.REFRESH_BOOK_TOC）
  static const String refreshBookToc = 'refreshBookToc';

  /// 刷新正文（对应上游 EventBus.REFRESH_CONTENT）
  static const String refreshContent = 'refreshContent';

  /// 重新生成发现页分类（对应上游 java.refreshExplore / source.refreshExplore）
  ///
  /// 载荷是书源 key；发现页 ViewModel 收到后递增 kindsVersion。
  static const String refreshExplore = 'refreshExplore';

  /// 重新打开书源登录界面（对应上游 java.reLoginView）
  static const String reLoginView = 'reLoginView';

  /// 打开 URL（对应上游 java.open）
  static const String openUrl = 'openUrl';

  /// 搜索结果
  static const String searchResult = 'searchResult';

  /// 更新阅读操作栏
  static const String updateReadActionBar = 'updateReadActionBar';

  /// 应用日志变更（对应原项目 EventBus.APP_LOG_UPDATED）
  ///
  /// AppLog.put/putNotSave/clear 后发送，日志弹窗据此实时刷新。
  static const String appLogUpdated = 'appLogUpdated';

  /// 更新搜索栏
  static const String upSeekBar = 'upSeekBar';

  /// 屏幕常亮设置变更（对应原项目 PreferKey.keepLight）
  static const String keepLight = 'keepLight';

  /// 朗读播放
  static const String readAloudPlay = 'readAloudPlay';

  /// 导出书籍
  static const String exportBook = 'exportBook';

  /// 更新漫画配置
  static const String upMangaConfig = 'upMangaConfig';

  /// 播放模式变更
  static const String playModeChanged = 'playModeChanged';

  /// 显示加载动画（漫画）
  static const String showLoading = 'showLoading';

  /// 更新内容（漫画）
  static const String upContent = 'upContent';

  // ==================== 共享接收器事件 ====================

  /// 导入书源
  static const String importBookSource = 'importBookSource';

  /// 导入订阅源
  static const String importRssSource = 'importRssSource';

  /// 导入替换规则
  static const String importReplaceRule = 'importReplaceRule';

  /// 导入 TXT 目录规则
  static const String importTxtTocRule = 'importTxtTocRule';

  /// 导入 HTTP TTS
  static const String importHttpTts = 'importHttpTts';

  /// 导入字典规则
  static const String importDictRule = 'importDictRule';

  /// 导入主题
  static const String importTheme = 'importTheme';

  /// 导入阅读配置
  static const String importReadConfig = 'importReadConfig';

  /// 添加到书架
  static const String addToBookshelf = 'addToBookshelf';

  /// 导航到主页
  static const String navigateToMain = 'navigateToMain';

  /// 导航到搜索页
  static const String navigateToSearch = 'navigateToSearch';

  /// 朗读登录过期（HTTP TTS 登录失效，需重新登录）
  ///
  /// 载荷为 int：HTTP TTS 的 id（对应 'httpTTS:$id' 的 sourceKey）。
  static const String readAloudLoginExpired = 'readAloudLoginExpired';

  /// 规则订阅自动更新发现新内容，请求打开导入界面（对应上游 openImportUi）
  static const String ruleSubImport = 'ruleSubImport';
}

// ==================== 事件总线实现 ====================

/// 事件流控制器映射表
final Map<String, StreamController<dynamic>> _eventStreams = {};

/// 发送事件（对应原项目 postEvent）
///
/// [tag] 事件标签
/// [event] 事件数据，可省略（纯通知型事件无需载荷）
void postEvent(String tag, [dynamic event]) {
  final controller = _eventStreams.putIfAbsent(
    tag,
    () => StreamController<dynamic>.broadcast(),
  );

  if (!controller.isClosed) {
    controller.add(event);
  }
}

/// 监听事件（对应原项目 observeEvent）
///
/// [tag] 事件标签
/// [onData] 事件回调
///
/// 返回: 取消订阅函数
void Function() observeEvent(String tag, void Function(dynamic) onData) {
  final controller = _eventStreams.putIfAbsent(
    tag,
    () => StreamController<dynamic>.broadcast(),
  );

  final subscription = controller.stream.listen(onData);

  // 返回取消订阅函数
  return () {
    unawaited(subscription.cancel());
  };
}
