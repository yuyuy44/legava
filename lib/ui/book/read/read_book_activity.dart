library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import '../../../helpers/http/unified_http.dart';

import 'dart:convert';
import 'dart:io';

import 'package:legava/ui/file/internal_directory_picker.dart';
import 'package:volume_controller/volume_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_const.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/helpers/source/source_call_back.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/prefer_key.dart'; // PreferKey
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl（read_book_activity_parts.dart 用到）
import 'package:legava/helpers/download_path_helper.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/bookmark.dart'; // Bookmark
import 'package:legava/view_models/read/page/entities/text_page.dart'; // TextPage
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/ui/highlight/highlight_edit_sheet.dart'; // showHighlightEditSheet
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/ui/highlight/edit/highlight_rule_edit_dialog.dart'; // showHighlightRuleEditDialog
import 'package:go_router/go_router.dart'; // context.push
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_progress.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/ui/display_safety.dart'; // DisplaySafety（异形屏安全区）
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/intent_help.dart';
import 'package:legava/helpers/screen_off_time_helper.dart';
import 'package:legava/helpers/storage/backup.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/view_models/cache_book.dart';
import 'package:legava/view_models/read_aloud.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/receivers/network_changed_listener.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/book/read/book_memo_dialog.dart';
import 'package:legava/ui/book/bookmark/bookmark_dialog.dart';
import 'package:legava/ui/book/changesource/change_book_source_dialog.dart';
import 'package:legava/ui/book/changesource/change_chapter_source_dialog.dart';
import 'package:legava/ui/book/info/book_info_activity.dart';
import 'package:legava/ui/book/read/base_read_book_activity.dart';
import 'package:legava/ui/book/read/chapter_web_view_page.dart';
import 'package:legava/ui/book/read/config/auto_read_dialog.dart';
import 'package:legava/ui/book/read/config/more_config_dialog.dart';
import 'package:legava/ui/book/read/config/read_aloud_dialog.dart';
import 'package:legava/ui/book/read/config/read_style_dialog.dart';
import 'package:legava/ui/book/read/content_edit_dialog.dart';
import 'package:legava/ui/book/read/effective_replaces_dialog.dart';
import 'package:legava/ui/book/read/manual_replace_rules_dialog.dart';
import 'package:legava/ui/book/read/page/auto_pager.dart';
import 'package:legava/view_models/read/page/entities/page_direction.dart';
import 'package:legava/view_models/read/page/entities/text_pos.dart';
import 'package:legava/ui/book/read/page/page_view.dart' as legado_page;
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:legava/ui/book/read/page/read_view.dart';
import 'package:legava/ui/book/read/page/read_view_state_interface.dart'; // ReadViewStateInterface
import 'package:legava/ui/book/read/paragraph/paragraph_read_page.dart';
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle, HighlightStyles
import 'package:legava/ui/book/read/highlight_preset_sheet.dart'; // showHighlightPresetSheet
import 'package:legava/ui/book/read/read_book_search_bar.dart';
import 'package:legava/ui/book/read/read_menu.dart';
import 'package:legava/services/review_service.dart'; // ReviewService
import 'package:legava/ui/association/import_book_source_dialog.dart'; // ImportBookSourceDialog
import 'package:legava/ui/book/read/text_action_menu.dart';
import 'package:legava/ui/book/searchContent/content_search_anchor.dart';
import 'package:legava/ui/book/searchContent/search_content_activity.dart';
import 'package:legava/ui/book/searchContent/search_content_view_model.dart';
import 'package:legava/ui/book/searchContent/search_result.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/book/toc/rule/txt_toc_rule_dialog.dart';
import 'package:legava/ui/dict/dict_dialog.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/replace/edit/replace_edit_activity.dart';
import 'package:legava/ui/replace/replace_rule_activity.dart';
import 'package:legava/ui/widget/image/photo_view.dart'; // PhotoView（图片查看器）
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/a_cache.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/debounce.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'read_aloud_controls.dart'; // ReadAloudControls
import 'read_aloud_follow_bar.dart';
import '../toc/toc_activity.dart';
import '../toc/toc_activity_result.dart';

part 'read_book_activity_parts.dart';

/// 阅读界面 - 对应原 Android 项目的 ReadBookActivity.kt
class ReadBookActivity extends BaseReadBookActivity {
  final Book? book;
  final String? bookUrl;
  final bool inBookshelf;

  const ReadBookActivity({
    super.key,
    this.book,
    this.bookUrl,
    this.inBookshelf = true,
  });

  @override
  ConsumerState<ReadBookActivity> createState() => _ReadBookActivityState();
}

class _ReadBookActivityState extends BaseReadBookActivityState<ReadBookActivity>
    with WidgetsBindingObserver
    implements ReadViewCallBack {
  bool _showMenu = false;
  bool _initStarted = false;
  bool _isShowingSearchResult = false;
  bool _isSelectingSearchResult = false;
  List<SearchResult> _searchResults = [];
  int _searchResultIndex = 0;
  String _searchContentQuery = '';

  // 屏幕超时管理（对应原项目 ReadBookActivity Line 231-241, 1702-1726）
  int _screenTimeOut = 0; // 毫秒
  Timer? _screenOffTimer;

  /// 图片长按弹出菜单（对应原项目 ReadBookActivity Line 219-221 `popupAction`）
  PopupAction? _popupAction;

  // WebDAV 同步进度可用性（对应原项目 upMenu 中 AppWebDav.isOk 检查）
  bool _canSyncProgress = false;

  // 恢复跳转前进度对话框的交互结果（对应原项目 confirmRestoreProcess Line 251）
  bool? _confirmRestoreProcess;

  // 网络状态监听器（对应原项目 networkChangedListener Line 252-254）
  final NetworkChangedListener _networkChangedListener =
      NetworkChangedListener();

  // 是否刚初始化数据（对应原项目 justInitData Line 255）
  bool _justInitData = false;

  // 定时备份任务（对应原项目 backupJob Line 214）
  Timer? _backupTimer;

  // 书籍变化标记（对应原项目 bookChanged Line 238）
  bool _bookChanged = false;

  AutoPager? _autoPager;
  void Function()? _cancelUpConfigListener;
  void Function()? _cancelParagraphReadModeListener;
  void Function()? _cancelAloudStateListener;
  void Function()? _cancelTtsProgressListener;
  void Function()? _cancelKeepLightListener;
  void Function()? _cancelUpdateReadActionBarListener;
  void Function()? _cancelUpSeekBarListener;
  void Function()? _cancelUpBookTocListener;

  /// 书源 java.refreshBookToc() / java.refreshContent() 的刷新订阅
  void Function()? _cancelRefreshBookTocListener;
  void Function()? _cancelRefreshContentListener;
  void Function()? _cancelAloudControlsRevealListener;
  // 时间变化和电量变化事件监听取消函数（对应原项目 observeEvent TIME_CHANGED / BATTERY_CHANGED）
  void Function()? _cancelTimeChangedListener;
  void Function()? _cancelBatteryChangedListener;
  final _readViewKey = GlobalKey();

  /// 段落阅读页句柄：段落模式下按键/滚轮需改道到原生列表滚动
  final GlobalKey<ParagraphReadPageState> _paragraphReadPageKey =
      GlobalKey<ParagraphReadPageState>();
  final FocusNode _focusNode = FocusNode();
  late final LeadingTrailingDebounce _nextPageDebounce;
  late final LeadingTrailingDebounce _prevPageDebounce;

  /// iOS 音量键翻页：记录上次音量以判断按了音量+还是音量-
  double? _lastVolume;

  String _readViewSelectedText() {
    try {
      return readViewState?.getSelectText() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// 最后一次读到的阅读状态快照
  ///
  /// 页面失活/销毁（如换源完成回跳）后再有回调访问 [_readState]，
  /// 此时用 ref 会抛 StateError（见 riverpod 对 unmounted 的说明），
  /// 退回这份快照即可——换源回跳需要的只是最后已知状态。
  ReadBookState? _readStateSnapshot;

  /// 当前阅读状态
  ///
  /// 用 [WidgetRef.read] 而非 watch：重建订阅已由 build 里的
  /// `ref.listen(readBookProvider.select(章节字段))` 显式建立
  /// （历史上曾依赖本 getter 的 watch 建立订阅，后来 build 改成窄订阅后
  /// 这份职责已经转移）。getter 会被大量事件回调使用，其中不少在
  /// 异步缺口之后执行，页面可能已失活——read + 快照比 watch 安全。
  ReadBookState get _readState {
    if (!mounted) {
      final snapshot = _readStateSnapshot;
      if (snapshot != null) return snapshot;
    }
    final state = ref.read(readBookProvider);
    _readStateSnapshot = state;
    return state;
  }

  late final ReadBookNotifier _readNotifier;

  /// 段评统计已应用的键（对应上游 reviewSummaryAppliedKey）
  String? _reviewSummaryAppliedKey;

  /// 段评统计正在加载的键（对应上游 reviewSummaryLoadingKey）
  String? _reviewSummaryLoadingKey;

  /// 重新导入本书书源监听取消器（对应上游 pendingSourceReimport 观察）
  VoidCallback? _cancelSourceReimportListener;

  bool get _isAutoPage => _autoPager?.isRunning ?? false;

  AutoReadDialogCallBack get _autoReadCallBack => AutoReadDialogCallBack(
    showMenuBar: () => setState(() => _showMenu = true),
    openChapterList: _openChapterList,
    autoPageStop: autoPageStop,
  );

  ReadAloudDialogCallBack get _readAloudCallBack => ReadAloudDialogCallBack(
    showMenuBar: () => setState(() => _showMenu = true),
    openChapterList: _openChapterList,
    onClickReadAloud: _onClickReadAloud,
    finish: _exitReaderWhileAloud,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readNotifier = ref.read(readBookProvider.notifier);
    _nextPageDebounce = LeadingTrailingDebounce(leading: true);
    _prevPageDebounce = LeadingTrailingDebounce(leading: true);
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    // iOS 音量键由系统接管，HardwareKeyboard 收不到；改用音量变化监听
    if (Platform.isIOS) {
      VolumeController.instance.addListener(
        _onVolumeChanged,
        fetchInitialVolume: false,
      );
    }
    // EventBus 监听注册（UP_CONFIG / 朗读状态 / TTS 进度 / 屏幕常亮 / 菜单栏 /
    // 进度条 / 目录 / 时间 / 电量）已抽到 `read_book_activity_parts.dart`，
    // 见 [_registerEventListenersImpl]。
    _registerEventListenersImpl(state: this, apply: setState);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNode.requestFocus();
      unawaited(_initRead());
    });
  }

  Future<void> _initRead() async {
    if (_initStarted) return;
    _initStarted = true;

    // 初始化背景平均颜色（对应原项目 ReadView.init Line 123: upBg()）
    // 原项目在 ReadView 构造时即调用 upBg() 计算 bgMeanColor，
    // Flutter 需在此处异步调用，完成后触发重建以应用正确背景色
    unawaited(
      ReadBookConfig.upBg().then((_) {
        if (mounted) setState(() {});
      }),
    );

    Book? book = widget.book;
    final url = widget.bookUrl ?? book?.bookUrl;
    if (book == null && url != null) {
      book = await appDb.bookDao.getBook(url);
    }
    if (book == null) {
      _readNotifier.upMsg(AppI18n.t('book_not_found'));
      return;
    }

    await _readNotifier.initBookForRead(book, inBookshelf: widget.inBookshelf);

    // 初始化屏幕超时管理（对应原项目 onActivityCreated 中的 upScreenTimeOut）
    _upScreenTimeOut();

    // 检查 WebDAV 可用性（对应原项目 upMenu 中 AppWebDav.isOk 检查）
    unawaited(_checkWebDavAvailable());

    // 标记刚初始化数据（对应原项目 justInitData = true）
    _justInitData = true;

    if (widget.inBookshelf && mounted) {
      await _readNotifier.syncProgress(
        newProgressAction: (progress) {
          if (mounted) sureNewProgress(progress);
        },
      );
    }

    // 启动定时备份任务（对应原项目 pageChanged 中 startBackupJob）
    _startBackupJob();

    // 初始段评统计加载（对应上游 initData 后的 loadReviewSummaryIfNeeded）
    unawaited(_loadReviewSummaryIfNeeded());
  }

  /// 加载当前章节段评统计（实现见 read_book_activity_parts.dart）
  Future<void> _loadReviewSummaryIfNeeded() =>
      _loadReviewSummaryIfNeededImpl(state: this);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    if (Platform.isIOS) {
      unawaited(VolumeController.instance.removeListener());
    }
    _nextPageDebounce.dispose();
    _prevPageDebounce.dispose();
    _focusNode.dispose();
    _cancelUpConfigListener?.call();
    _cancelParagraphReadModeListener?.call();
    _cancelAloudStateListener?.call();
    _cancelTtsProgressListener?.call();
    _cancelKeepLightListener?.call();
    _cancelUpdateReadActionBarListener?.call();
    _cancelUpSeekBarListener?.call();
    _cancelUpBookTocListener?.call();
    _cancelRefreshBookTocListener?.call();
    _cancelRefreshContentListener?.call();
    _cancelAloudControlsRevealListener?.call();
    _cancelSourceReimportListener?.call();
    _cancelTimeChangedListener?.call();
    _cancelBatteryChangedListener?.call();
    _screenOffTimer?.cancel();
    _simulatedReadingTimer?.cancel();
    _backupTimer?.cancel();
    // 双指替换预览的待触发计时器：页面销毁时若它还在跑，
    // 回调会在一个已卸载的 widget 上触发（回调内虽有 mounted 检查，
    // 但仍应主动取消，避免持有已释放的引用）
    _cancelPreviewTimer();
    _previewPointers.clear();
    _networkChangedListener.unRegister();
    autoPageStop();
    unawaited(_readNotifier.saveProgress());
    // 对应原项目 onDestroy Line 1620: ReadBook.unregister(this) -> releaseAndCancel()
    // 退出阅读页面时取消所有后台任务(章节加载/预下载/下载队列), 防止退出后旧任务
    // 继续运行修改 state, 导致重开同一本书时卡死。releaseAndCancel 不清空 state
    // (对齐原项目), 重开同一本书可走 upData 保留 TextChapter。
    // 用 Future 延迟到 widget tree 卸载完成后执行: Riverpod 禁止在 dispose 等
    // 生命周期中修改 provider 状态(releaseAndCancel 内 state=... 会触发通知),
    // 官方推荐用 Future(() {...}) 延迟修改。
    unawaited(
      Future(() => _readNotifier.releaseAndCancel(forBookUrl: widget.bookUrl)),
    );
    // 对应原项目 onDestroy Line 1619: popupAction.dismiss()
    _popupAction?.dismiss();
    _popupAction = null;
    // 对应原项目 onDestroy Line 1625-1627: Backup.autoBack(this)
    unawaited(Backup.autoBack());
    super.dispose();
  }

  /// 监听 App 生命周期变化（对应原项目 onPause/onResume）
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused) {
      // 对应原项目 onPause Line 362-381
      autoPageStop();
      _backupTimer?.cancel();
      unawaited(_readNotifier.saveProgress());
      // 对应原项目 onPause Line 377-379: if (!BuildConfig.DEBUG) { Backup.autoBack(this) }
      unawaited(Backup.autoBack());
      // 对应原项目 onPause Line 381: networkChangedListener.unRegister()
      _networkChangedListener.unRegister();
      _justInitData = false;
    } else if (state == AppLifecycleState.resumed) {
      // 对应原项目 onResume Line 333-360
      if (_bookChanged) {
        _bookChanged = false;
        unawaited(
          _readNotifier.initBookForRead(
            _readState.book!,
            inBookshelf: widget.inBookshelf,
          ),
        );
        _justInitData = true;
      }
      // 对应原项目 onResume Line 352-359: 网络监听，当从无网切换到网络环境时同步进度
      _networkChangedListener.register();
      _networkChangedListener.onNetworkChanged = () async {
        // 当网络是可用状态且无需初始化时同步进度（对应原项目 Line 356-358）
        if (AppConfig.instance.syncBookProgressPlus &&
            await NetworkUtils.isAvailable() &&
            !_justInitData &&
            widget.inBookshelf) {
          unawaited(
            _readNotifier.syncProgress(
              newProgressAction: (progress) {
                if (mounted) sureNewProgress(progress);
              },
            ),
          );
        }
      };
    }
  }

  @override
  void onMenuShow() {
    _autoPager?.pause();
  }

  @override
  void onMenuHide() {
    // 对应上游 onMenuHide Line 2949：段落模式不恢复自动翻页器
    if (AppConfig.instance.paragraphReadMode) return;
    _autoPager?.resume();
  }

  @override
  Widget build(BuildContext context) {
    // 只订阅本页真正需要的那一个字段。
    // 此前这里是 `ref.watch(readBookProvider)`（经由 _readState），
    // 意味着翻页、进度、章节加载等任何状态变更都会重建整棵
    // PopScope → AnnotatedRegion → Scaffold → Stack 子树（含 ReadView）。
    final localFileError = ref.watch(
      readBookProvider.select((s) => s.localFileError),
    );

    // 段评统计：章节内容就绪/翻章后按需加载（对应上游 loadReviewSummaryIfNeeded）
    ref.listen(
      readBookProvider.select(
        (s) => '${s.durChapterIndex}|${s.isLoadingChapter}|${s.isInitFinish}',
      ),
      (_, _) => unawaited(_loadReviewSummaryIfNeeded()),
    );

    // 根据夜间模式确定状态栏图标亮度（对应原项目 upSystemUiVisibility）
    final isNight = AppConfig.instance.isNightTheme;
    final statusBarIconBrightness = isNight
        ? Brightness.light
        : Brightness.dark;

    return PopScope(
      canPop: _canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          if (_isShowingSearchResult) {
            _exitSearchMode();
          }
          unawaited(_readNotifier.saveProgress());
          return;
        }
        unawaited(_handleBackPress());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: statusBarIconBrightness,
          systemNavigationBarColor: Theme.of(context).colorScheme.surface,
        ),
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              if (localFileError)
                _buildLocalFileErrorView(
                  context: context,
                  book: _readState.book,
                  msg: _readState.msg,
                  onClose: _closeBookWithError,
                )
              else
                buildReadContent(context),
              if (_showMenu && !_isShowingSearchResult)
                Positioned.fill(child: buildReadMenu(context)!),
              // 朗读位置脱离后的快捷操作条（对应原项目 readAloudFloatBarContainer）
              ?_buildReadAloudFollowBar(context),
              // 跟随朗读时的播放控件（暂停圆钮），与上面那条互补
              ?_buildReadAloudControls(context),
              if (_isShowingSearchResult)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ReadBookSearchBar(
                    currentIndex: _searchResultIndex,
                    total: _searchResults.length,
                    query: _searchContentQuery,
                    onPrevious: () => _navigateSearch(-1),
                    onNext: () => _navigateSearch(1),
                    onOpenSearch: () => openSearchActivity(_searchContentQuery),
                    onExit: _exitSearchMode,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// 是否可以直接退出（对应原项目 onBackPressedDispatcher）
  bool _canPop() {
    // 本地文件错误状态，允许直接退出
    if (_readState.localFileError) return true;
    // 朗读中，不能直接退出
    final aloud = ref.read(readAloudProvider);
    if (aloud.isSpeaking) return false;
    // 自动翻页中，不能直接退出
    if (_isAutoPage) return false;
    // 模拟阅读中，不能直接退出
    if (_isSimulatedReading) return false;
    // 全文搜索模式，不能直接退出
    if (_isShowingSearchResult) return false;
    // 菜单可见，不能直接退出（先关闭菜单）
    if (_showMenu) return false;
    // 不在书架中且开启加入书架提示时，不能直接退出（需弹窗确认）
    if (_needAddToShelfAlert()) return false;
    // 禁用返回键：菜单不可见时完全不响应返回键
    // 对应原项目 ReadBookActivity.kt:288
    //   if (getPrefBoolean("disableReturnKey") && !menuLayoutIsVisible) return
    // 此时 [_handleBackPress] 各分支均不命中，故什么都不做 —— 与原项目一致。
    // 菜单可见时不拦（原项目 `!menuLayoutIsVisible` 同义），仍先关闭菜单。
    if (AppConfig.instance.disableReturnKey && !_showMenu) return false;
    return true;
  }

  /// 是否需要弹出加入书架提示（对应原项目 ReadBookActivity.finish Line 1592-1613）
  bool _needAddToShelfAlert() {
    final book = _readState.book;
    if (book == null) return false;
    if (widget.inBookshelf) return false;
    if (!AppConfig.instance.showAddToShelfAlert) return false;
    return true;
  }

  /// 处理返回键（对应原项目 onBackPressedDispatcher.addCallback）
  Future<void> _handleBackPress() async {
    if (!mounted) return;
    // 全文搜索模式，先退出搜索并恢复进度
    if (_isShowingSearchResult) {
      _exitSearchMode();
      restoreLastBookProcess();
      return;
    }
    // 拦截返回供恢复阅读进度（对应原项目 Line 275-278）
    if (_readNotifier.lastBookProgress != null &&
        _confirmRestoreProcess != false) {
      restoreLastBookProcess();
      return;
    }
    // 朗读中，暂停朗读
    final aloud = ref.read(readAloudProvider);
    if (aloud.isSpeaking) {
      await ref.read(readAloudProvider.notifier).pause();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AppI18n.t('reading_paused'))));
      }
      return;
    }
    // 自动翻页中，停止自动翻页
    if (_isAutoPage) {
      autoPageStop();
      return;
    }
    // 模拟阅读中，停止模拟阅读
    if (_isSimulatedReading) {
      _stopSimulatedReading();
      return;
    }
    // 菜单可见，关闭菜单
    if (_showMenu) {
      setState(() {
        _showMenu = false;
        bottomDialog = 0;
      });
      upSystemUiVisibility();
      _focusNode.requestFocus();
      return;
    }
    // 不在书架中，弹出加入书架提示（对应原项目 ReadBookActivity.finish）
    if (_needAddToShelfAlert()) {
      _showAddToShelfDialog();
      return;
    }
  }

  /// 显示加入书架提示对话框（对应原项目 ReadBookActivity.finish Line 1602-1612）
  void _showAddToShelfDialog() {
    final book = _readState.book;
    if (book == null) return;
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => _buildAddToShelfDialog(
          dialogContext: ctx,
          book: book,
          // 不加入书架，从书架移除并退出 (对应原项目 noButton -> viewModel.removeFromBookshelf { super.finish() })
          onDoNotAdd: () {
            unawaited(_readNotifier.removeFromBookshelf());
            Navigator.of(context).pop();
          },
          // 加入书架但不退出 (对应原项目 okButton -> book.removeType(notShelf); book.save(); inBookshelf=true)
          onAdd: () {
            book.removeType([BookType.notShelf]);
            unawaited(_readNotifier.addToBookshelf());
            // 对应原项目: ReadBook.inBookshelf = true; 不调用 finish()
            setState(() {});
          },
        ),
      ),
    );
  }

  /// 关闭出错的书籍（本地文件不存在时的关闭逻辑）
  void _closeBookWithError() {
    final book = _readState.book;
    // 不在书架中（临时阅读），从书架移除后退出
    if (!widget.inBookshelf && book != null) {
      unawaited(_readNotifier.removeFromBookshelf());
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget buildReadContent(BuildContext context) {
    final readView = Listener(
      onPointerSignal: _onPointerSignal,
      // 双指长按进入替换预览（对应原项目 ReadView.startReplacePreviewGesture）
      onPointerDown: _onPointerDownForPreview,
      onPointerUp: _onPointerUpForPreview,
      onPointerCancel: _onPointerUpForPreview,
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: ReadView(
          key: _readViewKey,
          callBack: this,
          onAutoPagerReady: (pager) => _autoPager = pager,
        ),
      ),
    );

    // 对应原项目 updateParagraphMode：段落模式下 readView 设为 INVISIBLE
    // （仍参与布局，ChapterProvider.upViewSize 依赖它的 LayoutBuilder），
    // 并剥夺其无障碍焦点，改由原生列表提供逐段读屏焦点。
    if (!AppConfig.instance.paragraphReadMode) return readView;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: true,
          child: Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            maintainInteractivity: false,
            child: readView,
          ),
        ),
        Positioned.fill(
          child: ParagraphReadPage(
            key: _paragraphReadPageKey,
            onMenu: showActionMenu,
            onPreviousChapter: () => unawaited(
              _readNotifier.moveToPrevChapter(false, toLast: false),
            ),
            onNextChapter: () =>
                unawaited(_readNotifier.moveToNextChapter(false)),
            onPlayPause: () => unawaited(_onClickReadAloud()),
            onImageTap: (src) => _showPhotoDialogImpl(state: this, src: src),
          ),
        ),
      ],
    );
  }

  /// 当前按下的指针（用于判断是否两指）
  final Set<int> _previewPointers = {};
  Timer? _previewTimer;

  void _cancelPreviewTimer() {
    _previewTimer?.cancel();
    _previewTimer = null;
  }

  void _onPointerDownForPreview(PointerDownEvent event) {
    _previewPointers.add(event.pointer);
    if (!AppConfig.instance.twoFingerReplacePreview) return;
    // 与长按菜单一致的时长阈值
    const timeout = Duration(milliseconds: 500);
    if (_previewPointers.length == 2 && _previewTimer == null) {
      _previewTimer = Timer(timeout, () async {
        if (!mounted || _previewPointers.length != 2) return;
        final preview = await _readNotifier.buildReplacePreview(
          _readState.durChapterPos,
        );
        if (!mounted || preview == null) return;
        _readNotifier.enterReplacePreview(preview);
      });
    } else if (_previewPointers.length != 2) {
      _cancelPreviewTimer();
    }
  }

  void _onPointerUpForPreview(PointerEvent event) {
    _previewPointers.remove(event.pointer);
    _cancelPreviewTimer();
    // 手指离开即退出预览（对应原项目抬起后恢复原章节）
    if (_previewPointers.isEmpty && _readState.replacePreviewChapter != null) {
      _readNotifier.exitReplacePreview();
    }
  }

  @override
  Widget? buildReadMenu(BuildContext context) {
    return _buildReadMenuImpl(state: this, context: context, apply: setState);
  }

  // ========== 夜间模式切换（对应原项目 ReadMenu.kt Line 452-456 fabNightTheme.setOnClickListener） ==========

  void _toggleNightMode() {
    // 对应原项目: AppConfig.isNightTheme = !AppConfig.isNightTheme
    AppConfig.instance.isNightTheme = !AppConfig.instance.isNightTheme;
    // 对应原项目: ThemeConfig.applyDayNight(context) -> postEvent(EventBus.UP_CONFIG, arrayListOf(0,1,2))
    // 更新背景平均颜色（夜间/日间切换后背景色变化）
    unawaited(ReadBookConfig.upBg());
    // 对应原项目 EventBus.UP_CONFIG 事件：0=upSystemUiVisibility, 1=upBg, 2=upStyle
    // 通过 setState 重建界面，ReadView/ReadMenu 会根据 ReadBookConfig.durConfig 读取新的夜间/日间配置
    setState(() {});
    upSystemUiVisibility(toolBarHide: !_showMenu);
  }

  // ========== 替换规则（对应原项目 ReadMenu.CallBack.onReplaceRule / changeReplaceRuleState） ==========

  void _openReplaceRule() {
    setState(() => _showMenu = false);
    // 对应原项目菜单中的"替换"按钮，打开替换规则管理页面
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
      ).then((result) {
        // 对应原项目 replaceActivity 结果回调 Line 172-177
        if (result == true && mounted) {
          // 替换规则编辑后刷新（对应原项目 viewModel.replaceRuleChanged()）
          unawaited(_readNotifier.replaceRuleChanged());
        }
      }),
    );
  }

  @override
  void changeReplaceRuleState() {
    // 对应原项目 changeReplaceRuleState Line 1559-1566
    final book = _readState.book;
    if (book == null) return;
    book.setUseReplaceRule(!book.getUseReplaceRule());
    unawaited(_readNotifier.saveProgress());
    // 重新加载内容以应用替换规则变化
    unawaited(
      _readNotifier.loadContentAwait(
        _readState.durChapterIndex,
        upContent: true,
        resetPageOffset: false,
      ),
    );
  }

  // ========== 章节URL打开（对应原项目 ReadMenu.kt 章节名点击用浏览器打开） ==========

  Future<void> _openChapterUrl() async {
    final chapter = _readState.currentChapter;
    final url = chapter?.url;
    if (url == null || url.isEmpty) return;
    final book = _readState.book;
    if (book?.isLocal ?? true) return;

    // 获取绝对URL（对应原项目 chapter.getAbsoluteURL()）
    final absoluteUrl = url.split(',{').first;

    // 检查配置：readUrlInBrowser 决定使用外部浏览器还是应用内WebView
    if (AppConfig.instance.readUrlInBrowser) {
      // 使用外部浏览器打开
      await IntentHelp.openBrowser(absoluteUrl);
    } else {
      // 使用应用内 WebView 打开
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ChapterWebViewPage(url: absoluteUrl, title: chapter?.title ?? ''),
        ),
      );
    }
  }

  // ========== 书籍信息（对应原项目 openBookInfoActivity） ==========

  void _openBookInfo() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BookInfoActivity(name: book.name, author: book.author),
        ),
      ).then((result) {
        // 对应原项目 bookInfoActivity 结果回调 Line 198-206
        if (!mounted) return;
        if (result == true) {
          // 书籍被删除，关闭阅读界面（对应原项目 setResult(RESULT_DELETED); super.finish()）
          Navigator.of(context).pop();
        } else {
          // 重新加载内容（对应原项目 ReadBook.loadOrUpContent()）
          unawaited(_readNotifier.loadOrUpContent());
        }
      }),
    );
  }

  // ========== 换源对话框（对应原项目 ReadBookActivity Line 456-475 ChangeBookSourceDialog/ChangeChapterSourceDialog） ==========

  /// 打开换源对话框 - 对应原项目 menu_change_source / menu_book_change_source
  void _openChangeBookSourceDialog() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null || book.isLocal) return;
    unawaited(
      showDialog(
        context: context,
        builder: (_) => ChangeSourceDialog(currentBook: book),
      ).then((result) {
        // 换源对话框关闭后，如果换源成功，重新加载内容
        if (result == true && mounted) {
          unawaited(_readNotifier.loadOrUpContent());
        }
      }),
    );
  }

  /// 打开章节换源对话框 - 对应原项目 menu_chapter_change_source
  void _openChangeChapterSourceDialog() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null || book.isLocal) return;
    final chapter = _readState.currentChapter;
    if (chapter == null) return;
    unawaited(
      showDialog(
        context: context,
        builder: (_) => ChangeChapterSourceDialog(
          bookUrl: book.bookUrl,
          chapterIndex: chapter.index,
          chapterTitle: chapter.title,
          onContentReplaced: (content) {
            unawaited(replaceContent(content));
          },
        ),
      ),
    );
  }

  /// 换源后切换处理（对应原项目 ReadBookActivity.changeTo Line 1084-1100）
  ///
  /// 原项目逻辑：
  /// - 普通文本书籍：调用 readNotifier.changeTo(book, toc) 切换到新源
  /// - 音频书籍：停止朗读，迁移书籍数据到新源，删除旧书籍记录，打开新的阅读界面
  Future<void> changeTo(
    BookSource source,
    Book book,
    List<BookChapter> toc,
  ) async {
    if (!book.isAudio) {
      // 普通文本书籍：直接切换到新源
      await _readNotifier.changeTo(book, toc);
    } else {
      // 音频书籍：停止朗读，迁移数据，打开新的阅读界面
      await ref.read(readAloudProvider.notifier).stop();
      final oldBook = _readState.book;
      if (oldBook != null) {
        // 迁移书籍数据到新源（对应原项目 ReadBook.book?.migrateTo(book, toc)）
        await oldBook.migrateTo(book, toc);
        // 保留 notShelf 标记：migrateTo 不迁移 type 字段，未加入书架的书籍
        // 换源后仍应保持 notShelf，避免出现在书架中。
        if (oldBook.isNotShelf) {
          book.addType([BookType.notShelf]);
        }
        // 移除更新错误标记（对应原项目 book.removeType(BookType.updateError)）
        book.removeType([BookType.updateError]);
        // 删除旧书籍记录（对应原项目 ReadBook.book?.delete()）
        await appDb.bookDao.deleteBook(book: oldBook);
        // 插入新书籍（对应原项目 appDb.bookDao.insert(book)）
        await appDb.bookDao.insertBook(book: book);
      }
      // 打开新的阅读界面（对应原项目 startActivityForBook(book); finish()）
      if (mounted) {
        Navigator.of(context).pop();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ReadBookActivity(book: book, inBookshelf: widget.inBookshelf),
          ),
        );
      }
    }
  }

  // ========== 阅读样式对话框（对应原项目 showReadStyle Line 1208-1210） ==========

  void _showReadStyleDialog() {
    // 对应原项目 showDialogFragment<ReadStyleDialog>()，底部弹出
    // constraints 突破 showModalBottomSheet 在宽屏上默认 maxWidth=640 的限制，
    // 对齐原项目 setLayout(MATCH_PARENT, WRAP_CONTENT) 全屏宽行为
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(),
        builder: (_) => const ReadStyleDialog(),
      ),
    );
  }

  // ========== 更多设置对话框（对应原项目 showMoreSetting Line 1215-1217） ==========

  void _showMoreConfigDialog() {
    // 对应原项目 showDialogFragment<MoreConfigDialog>()，底部弹出
    // constraints 突破 showModalBottomSheet 在宽屏上默认 maxWidth=640 的限制，
    // 对齐原项目 setLayout(MATCH_PARENT, ...) 全屏宽行为
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(),
        builder: (_) => const MoreConfigDialog(),
      ),
    );
  }

  // ========== 自动翻页（对应原项目 autoPage Line 1127-1137 / autoPageStop Line 1139-1146） ==========

  void _autoPage() {
    // 对应上游 autoPage Line 2064：自动翻页器属于自绘分页视图，
    // 段落阅读模式是原生连续滚动列表，禁用。
    if (AppConfig.instance.paragraphReadMode) return;
    // 对应原项目: ReadAloud.stop(this)
    unawaited(ref.read(readAloudProvider.notifier).stop());
    if (_isAutoPage) {
      autoPageStop();
    } else {
      _autoPager?.start();
      // 对应原项目: binding.readMenu.setAutoPage(true) + 隐藏菜单
      setState(() {
        _showMenu = false;
        bottomDialog = 0;
      });
      // 对应原项目: screenTimeOut = -1L; screenOffTimerStart()
      _screenTimeOut = -1;
      screenOffTimerStart();
      _showAutoReadDialog();
    }
  }

  void _showAutoReadDialog() {
    // 对应原项目 AutoReadDialog.onFragmentCreated: bottomDialog++ mutex
    // 如果已有底部弹窗显示, 不再弹出
    if (bottomDialog > 0) return;
    bottomDialog = bottomDialog + 1;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => AutoReadDialog(callBack: _autoReadCallBack),
      ).then((_) {
        // 对应原项目 AutoReadDialog.onDismiss: bottomDialog--
        if (!mounted) return;
        bottomDialog = bottomDialog - 1;
      }),
    );
  }

  // ========== 朗读对话框（对应原项目 showReadAloudDialog Line 1120-1122 / onClickReadAloud Line 1326-1377） ==========

  void _showReadAloudDialog() {
    // 对应原项目: showDialogFragment<ReadAloudDialog>()
    setState(() => _showMenu = false);
    ReadAloudDialog.show(context, callBack: _readAloudCallBack);
  }

  Future<void> _onClickReadAloud() async {
    // 对应原项目 onClickReadAloud Line 1326-1377
    final aloud = ref.read(readAloudProvider);
    final notifier = ref.read(readAloudProvider.notifier);

    // 对应原项目 onClickReadAloud Line 1326-1377 的三态分支：
    //   !isRun      -> ReadAloud.upReadAloudClass(); ReadBook.readAloud()
    //   pause       -> ReadAloud.resume()      （仅恢复发声，不重新初始化）
    //   else        -> ReadAloud.pause()
    //
    // 关键：必须用 isRun 判断「是否在运行」，不能用 isSpeaking ——
    // 暂停后 isSpeaking 也为 false，会误判成未运行而重新 readAloud()，
    // 于是暂停后再播放总是从首段开始。
    if (!aloud.isRun) {
      await _readNotifier.readAloud();
      return;
    }
    if (!aloud.isSpeaking) {
      // 已暂停 -> 只恢复，保持 nowSpeak / readAloudNumber 的位置
      await notifier.resume();
      return;
    }
    await notifier.pause();
  }

  void _exitReaderWhileAloud() {
    if (!mounted) return;
    Navigator.pop(context);
  }

  // ========== 目录（对应原项目 openChapterList） ==========

  void _openChapterList() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;

    unawaited(
      Navigator.push<TocActivityResult>(
        context,
        MaterialPageRoute(builder: (_) => TocScreen(bookUrl: book.bookUrl)),
      ).then((result) async {
        if (!mounted) return;
        if (result != null) {
          // 有结果 = 跳转，openChapter 内部已按 chapterPos 重新加载
          await _readNotifier.openChapter(
            result.index,
            chapterPos: result.chapterPos,
          );
          if (!mounted) return;
          // 仍要重排一次：目录页里可能同时改过标注（删除/换样式）
          _reloadCurrentChapter(this);
          return;
        }
        // 没结果 = 多半在目录页做了标注操作（删除/换样式），此时不会 pop 值，
        // 但阅读页的排版缓存必须失效，否则"目录里删了，阅读页还在"。
        _reloadCurrentChapter(this);
      }),
    );
  }

  // ========== 书源操作（对应原项目 openSourceEditActivity Line 1148-1153 / showLogin Line 1265-1272 / disableSource Line 1201-1203） ==========

  void _openSourceLogin() {
    // 对应原项目: showLogin() -> startActivity<SourceLoginActivity>
    setState(() => _showMenu = false);
    final bookSource = _readState.bookSource;
    if (bookSource == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SourceLoginActivity(
          sourceType: 'bookSource',
          sourceKey: bookSource.bookSourceUrl,
        ),
      ),
    );
  }

  void _openSourceEdit() {
    // 对应原项目: openSourceEditActivity() -> sourceEditActivity.launch
    setState(() => _showMenu = false);
    final bookSource = _readState.bookSource;
    if (bookSource == null) return;
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BookSourceEditActivity(bookSourceUrl: bookSource.bookSourceUrl),
        ),
      ).then((result) {
        // 对应原项目 sourceEditActivity 结果回调 Line 164-170
        if (result == true && mounted) {
          // 书源编辑后更新（对应原项目 viewModel.upBookSource { upMenuView() }）
          unawaited(
            _readNotifier.upBookSource(() {
              if (mounted) setState(() {});
            }),
          );
        }
      }),
    );
  }

  Future<void> _disableSource() async {
    // 对应原项目: disableSource() -> viewModel.disableSource()
    setState(() => _showMenu = false);
    final bookSource = _readState.bookSource;
    if (bookSource == null) return;
    bookSource.enabled = false;
    await appDb.bookSourceDao.updateBookSource(bookSource);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('source_disabled'))));
    }
  }

  /// 是否有VIP未付费章节（对应原项目 ReadMenu 章节付费判断逻辑）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_hasVipChapterImpl]
  bool _hasVipChapter() {
    return _hasVipChapterImpl(state: this);
  }

  /// 章节付费（对应原项目 ReadMenu 章节付费选项）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_chapterPayImpl]
  ///
  /// 注：原实现是 `void _chapterPay() async`（async 返回 void），
  /// 抽到 part 后改为返回 Future 便于调用方 await，委派处已 unawaited 保持原语义。
  Future<void> _chapterPay() async {
    unawaited(_chapterPayImpl(state: this));
  }

  // ========== 菜单显示/隐藏（对应原项目 showActionMenu Line 1108-1115） ==========

  @override
  void showActionMenu() {
    _showActionMenuImpl(state: this, apply: setState);
  }

  // ========== 书签（对应原项目 addBookmark） ==========

  @override
  void addBookmark() {
    _addBookmarkImpl(state: this);
  }

  @override
  Future<void> toggleBookmark() =>
      _toggleBookmarkImpl(state: this, apply: setState);

  // ========== 文本选择操作菜单（对应原项目 showTextActionMenu / TextActionMenu.CallBack） ==========

  TextActionMenu? _textActionMenu;

  @override
  void showTextActionMenu(Rect selectionRect) {
    _showTextActionMenuImpl(state: this, selectionRect: selectionRect);
  }

  @override
  Future<void> onManualHighlightTap(BookHighlight highlight) =>
      _onManualHighlightTapImpl(state: this, highlight: highlight);

  /// 点中正文里的规则高亮（对应原项目 ReadBookActivity.onHighlightRuleClick）
  ///
  /// 弹出「编辑规则 / 停用规则 / 规则管理」三个入口——之前只有规则管理页
  /// 一条路，想微调某条规则得先记住它叫什么。
  @override
  void onHighlightRuleTap(int ruleId) {
    unawaited(_showHighlightRuleActionImpl(state: this, ruleId: ruleId));
  }

  void _dismissTextActionMenu() {
    _textActionMenu?.dismiss();
    _textActionMenu = null;
  }

  // ========== TextActionMenu 回调实现 ==========

  /// TextActionMenu 回调分发
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_onTextActionImpl]
  void _onTextAction(TextAction action) {
    _onTextActionImpl(state: this, action: action);
  }

  void _showDictDialog() {
    final selectedText = _readViewSelectedText();
    if (selectedText.isEmpty) return;
    unawaited(
      showDialog(
        context: context,
        builder: (_) => DictDialog(word: selectedText),
      ),
    );
  }

  /// 分享选中文本 - 对应原项目 menu_share
  void _shareSelectedText() {
    final text = _readViewSelectedText();
    if (text.isEmpty) return;
    unawaited(SharePlus.instance.share(ShareParams(text: text)));
  }

  // ========== 生效替换规则对话框（对应原项目 EffectiveReplacesDialog） ==========

  void _showEffectiveReplacesDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (_) => const EffectiveReplacesDialog(),
      ),
    );
  }

  // ========== 按书籍手动选择替换规则（对应原项目 ManualReplaceRulesDialog） ==========

  void _showManualReplaceRulesDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (_) => const ManualReplaceRulesDialog(),
      ),
    );
  }

  // ========== 搜索内容（对应原项目 openSearchActivity / searchContentActivity） ==========

  @override
  void openChapterList() => _openChapterList();

  @override
  void openSearchActivity(String? keyword) {
    unawaited(
      _openSearchActivityImpl(state: this, keyword: keyword, apply: setState),
    );
  }

  /// 在搜索结果间前后导航
  ///
  /// 整个「内容搜索」链路已抽到 `read_book_activity_parts.dart`，见 [_navigateSearchImpl]
  void _navigateSearch(int delta) {
    _navigateSearchImpl(state: this, delta: delta, apply: setState);
  }

  /// 退出搜索结果模式并取消文本选择
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_exitSearchModeImpl]
  void _exitSearchMode() {
    _exitSearchModeImpl(state: this, apply: setState);
  }

  /// 恢复到全文搜索/进度条跳转前的位置（对应原项目 ReadBookActivity.restoreLastBookProcess Line 1243-1263）
  ///
  /// 原项目逻辑：
  /// - confirmRestoreProcess == true: 直接恢复
  /// - confirmRestoreProcess == null: 弹出确认对话框
  /// - confirmRestoreProcess == false: 不恢复
  void restoreLastBookProcess() {
    if (_confirmRestoreProcess == true) {
      // 用户之前选择恢复，直接恢复
      unawaited(_readNotifier.restoreLastBookProgress());
    } else if (_confirmRestoreProcess == null) {
      // 首次询问，弹出确认对话框
      unawaited(
        showDialog<void>(
          context: context,
          builder: (ctx) => _buildRestoreBookProgressDialog(
            dialogContext: ctx,
            onDoNotRestore: () {
              // 不恢复，清除保存的进度
              _readNotifier.clearLastBookProgress();
              _confirmRestoreProcess = false;
            },
            onRestore: () {
              _confirmRestoreProcess = true;
              // 恢复启动全文搜索前的进度
              unawaited(_readNotifier.restoreLastBookProgress());
            },
          ),
        ),
      );
    }
    // confirmRestoreProcess == false: 不恢复，不做任何操作
  }

  // ========== 进度同步（对应原项目 sureNewProgress） ==========

  @override
  void sureNewProgress(dynamic progress) {
    if (progress is! BookProgress) return;
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => _buildSyncBookProgressDialog(
          dialogContext: ctx,
          progress: progress,
          onJump: () => _readNotifier.setProgress(progress),
        ),
      ),
    );
  }

  // ========== 系统UI可见性（对应原项目 upSystemUiVisibility） ==========

  @override
  void upSystemUiVisibility({
    bool isInMultiWindow = false,
    bool toolBarHide = true,
    bool useBgMeanColor = false,
  }) {
    super.upSystemUiVisibility(
      isInMultiWindow: isInMultiWindow,
      toolBarHide: !_showMenu,
      useBgMeanColor: useBgMeanColor,
    );
  }

  // ========== 朗读高亮处理（对应原项目 ReadBookActivity.observeLiveBusSticky TTS_PROGRESS Line 1668-1681） ==========

  /// 上一次施加高亮的页，用于翻页时清理上一页的残留高亮
  int? _lastAloudPageIndex;

  /// 阅读视图状态（_ReadViewState 是私有类，经由公开接口访问）
  ///
  /// 这是唯一的强转点。此前各调用处都是
  /// `(_readViewKey.currentState as dynamic).xxx()`，方法名或参数写错不会被
  /// 编译期发现（如 `cancelSelect(true)` 传了不存在的参数却被静默忽略）。
  ReadViewStateInterface? get readViewState =>
      _readViewKey.currentState as ReadViewStateInterface?;

  /// 让朗读高亮的改动真正显示出来
  ///
  /// 高亮是**原地修改** TextPage 上的 isReadAloud，要让它可见必须同时打破
  /// 两层缓存，缺一不可：
  ///
  /// 1. CanvasRecorder 预录制缓存 —— 页面内容是预录制的（optimizeRender），
  ///    改 TextPage 不会让已录制的画面失效，需 [TextPage.invalidateAll]。
  /// 2. CustomPainter 的 shouldRepaint —— 它比较 TextPage **引用**，引用不变
  ///    就判定不重绘，需递增 ChapterProvider.aloudVersion。
  ///
  /// 最后再触发视图重建，让新的 painter 带上新版本号。
  /// 只 setState / upContent 都不够，这正是此前旧高亮不清除的原因。
  void _repaintAloudHighlight(dynamic page) {
    try {
      page.invalidateAll(); // 失效 CanvasRecorder 缓存
    } catch (_) {
      // 某些页面对象可能没有该方法，忽略即可
    }
    ChapterProvider.aloudVersion++;
    readViewState?.invalidate();
  }

  /// 处理 TTS 进度事件 - 更新朗读高亮
  void _handleTtsProgress(int chapterStart) {
    final aloud = ref.read(readAloudProvider);
    if (!aloud.isSpeaking) return;

    // 脱离跟随后不再把朗读进度写到显示页（对应原项目
    // TTS_PROGRESS 观察里 `if (!ReadAloud.followReadAloudPosition) return`）：
    // 用户手动翻到了别的位置，朗读仍按自己的位置继续，
    // 显示页不应该被朗读进度拖回去。
    if (!aloud.followReadAloudPosition) return;

    final curTextChapter = _readState.curTextChapter;
    if (curTextChapter == null) return;

    // 更新朗读位置 - 对应原项目 ReadBook.durChapterPos = chapterStart
    _readNotifier.updateDurChapterPos(chapterStart);

    // 落库：updateDurChapterPos 只改内存状态，而朗读不经过翻页流程
    //（翻页时才会有 moveToNextPage -> saveProgress），所以这里必须显式保存，
    // 否则退出重进会回到朗读开始前的进度。
    unawaited(_readNotifier.saveProgress());

    // updateDurChapterPos 已按 chapterStart 重算 durPageIndex
    final pageIndex = _readState.durPageIndex;

    // 翻到新页时清除上一页残留的高亮：upPageAloudSpan 只清理当前页，
    // 不处理的话滚回上一页会看到旧段落仍被高亮。
    if (_lastAloudPageIndex != null && _lastAloudPageIndex != pageIndex) {
      curTextChapter.getPage(_lastAloudPageIndex!)?.removePageAloudSpan();
    }
    _lastAloudPageIndex = pageIndex;

    final aloudSpanStart =
        chapterStart - curTextChapter.getReadLength(pageIndex);
    final page = curTextChapter.getPage(pageIndex);
    if (page != null) {
      page.upPageAloudSpan(aloudSpanStart);

      _repaintAloudHighlight(page);
    }
  }

  // ========== 朗读位置脱离后的快捷操作（对应原项目 ReadBookActivity.backToSpeakingPosition Line 1668-1698 + ReadAloudControls） ==========

  /// 回到朗读位置：恢复页面跟随朗读，并把显示页精确跳到当前朗读位置。
  ///
  /// 对应原项目 `backToSpeakingPosition()`：
  /// - 同章：恢复跟随后直接把 durChapterPos 设为朗读字符偏移；
  /// - 跨章：openChapter 打开朗读所在章并定位（加载完成回调里再恢复跟随）；
  /// - 全程不打断朗读。
  Future<void> _backToSpeakingPosition() async {
    final aloudNotifier = ref.read(readAloudProvider.notifier);
    final aloud = ref.read(readAloudProvider);
    if (!aloud.isRun) return;

    final speakingChapterIndex = aloud.speechChapterIndex;
    final chapterStart = aloud.speechChapterStart;
    // 没有可用的朗读游标（第一个进度事件还没到）：至少恢复跟随
    if (speakingChapterIndex < 0 || chapterStart < 0) {
      aloudNotifier.restoreReadAloudFollow();
      return;
    }

    if (speakingChapterIndex != _readState.durChapterIndex) {
      // 跨章：打开朗读所在章节并定位；加载完成后再恢复跟随
      await _readNotifier.openChapter(
        speakingChapterIndex,
        chapterPos: chapterStart,
        success: () {
          final current = ref.read(readAloudProvider);
          if (current.isRun &&
              current.speechChapterIndex == speakingChapterIndex) {
            ref.read(readAloudProvider.notifier).restoreReadAloudFollow();
          }
        },
      );
      return;
    }

    // 同章：直接定位并恢复跟随（对应原项目 upTextChapterAloudSpan）
    aloudNotifier.restoreReadAloudFollow();
    _readNotifier.updateDurChapterPos(chapterStart);
    unawaited(_readNotifier.saveProgress());
    final curTextChapter = _readState.curTextChapter;
    if (curTextChapter != null) {
      final pageIndex = _readState.durPageIndex;
      final aloudSpanStart =
          chapterStart - curTextChapter.getReadLength(pageIndex);
      final page = curTextChapter.getPage(pageIndex);
      if (page != null) {
        page.upPageAloudSpan(aloudSpanStart);
        _repaintAloudHighlight(page);
      }
    }
  }

  /// 从本页重读：从当前显示页重新开始朗读
  /// （对应原项目 llReadFromHere -> ReadBook.readAloud()）
  void _readAloudFromHere() {
    ref.read(readAloudProvider.notifier).restoreReadAloudFollow();
    unawaited(_readNotifier.readAloud());
  }

  /// 构建朗读位置脱离后的快捷操作条
  ///
  /// 仅在三态同时满足时显示（对应原项目 ReadAloudBarVisibility.shouldShow）：
  /// 朗读运行中、已脱离跟随、菜单/搜索不可见。
  Widget? _buildReadAloudFollowBar(BuildContext context) {
    final aloud = ref.watch(readAloudProvider);
    final visible = ReadAloudFollowBar.shouldShow(
      isRun: aloud.isRun,
      following: aloud.followReadAloudPosition,
      menuVisible: _showMenu,
      // A#25：设置项「显示回位操作条」独立开关
      positionEnabled: AppConfig.instance.readAloudControlsPosition,
    );
    if (!visible) return null;
    return Positioned(
      left: 0,
      right: 0,
      // 异形屏：底部手势条/挖孔可能比 padding 大（隐藏状态栏后 padding 会被置 0）
      bottom: DisplaySafety.insetsOf(context).bottom + 24,
      child: Center(
        child: ReadAloudFollowBar(
          onBackToSpeakingPosition: () => unawaited(_backToSpeakingPosition()),
          onReadFromHere: _readAloudFromHere,
        ),
      ),
    );
  }

  /// 构建朗读播放控件（跟随朗读时的暂停圆钮）
  ///
  /// 与 [_buildReadAloudFollowBar] 互补：跟随朗读时显示本控件（上游
  /// ReadAloudBarVisibility 的暂停小按钮），脱离跟随时才显示那条快捷条。
  /// 朗读播放控件当前位置（-1 表示尚未初始化）
  double _aloudControlsX = -1;
  double _aloudControlsY = -1;

  /// 控件是否已因滚动超阈值而隐藏（对应上游 ReadAloudControls.hidden）
  bool _aloudControlsHidden = false;

  /// 累计滚动量（每页=100，对应上游 ReadAloudControls.movement）
  double _aloudControlsMovement = 0;

  /// 累计滚动并判断是否要隐藏（对应上游 onMovement）
  ///
  /// 单位与上游一致：翻一页 = 100。滚动阅读模式下按字符位置变化换算，
  /// 因为 Flutter 侧没有上游 `visibleHeight` 那套像素度量。
  void _onAloudControlsMovement(double percent) {
    if (!AppConfig.instance.readAloudControlsAutoHide) return;
    if (_showMenu || _aloudControlsHidden || percent <= 0) return;
    _aloudControlsMovement += percent;
    if (_aloudControlsMovement >=
        AppConfig.instance.readAloudControlsThreshold) {
      setState(() => _aloudControlsHidden = true);
    }
  }

  /// 重新显示控件（对应上游 reveal）
  void _revealAloudControls({bool resetPosition = false}) {
    if (resetPosition) {
      // 上游 reset 会清掉保存的 X/Y，下次显示回到默认右下角
      AppConfig.instance.readAloudControlsX = -1;
      AppConfig.instance.readAloudControlsY = -1;
      _aloudControlsX = -1;
      _aloudControlsY = -1;
      ReadAloudControls.clearSavedPosition();
    }
    if (!_aloudControlsHidden && _aloudControlsMovement == 0) return;
    setState(() {
      _aloudControlsHidden = false;
      _aloudControlsMovement = 0;
    });
  }

  Widget? _buildReadAloudControls(BuildContext context) {
    final aloud = ref.watch(readAloudProvider);
    // A#25：两个独立开关——「实时显示播放控件」总闸、「显示暂停按钮」分闸
    if (!AppConfig.instance.readAloudControlsRealtime) return null;
    if (!AppConfig.instance.readAloudControlsPause) return null;
    // 仅在朗读运行中、仍跟随显示页、菜单不可见时出现
    if (!aloud.isRun) return null;
    if (!aloud.followReadAloudPosition) return null;
    if (_showMenu) return null;
    // 自动隐藏：滚动累计超过阈值后才隐藏；隐藏期间不渲染，等 reveal 唤回。
    // 未开启 autoHide 时始终常驻（上游同）。
    if (_aloudControlsHidden) return null;

    // 翻页累计：每翻一页算 100（对齐上游 onMovement(100f)）
    ref.listen<int>(readBookProvider.select((state) => state.durPageIndex), (
      previous,
      next,
    ) {
      if (previous == null || previous == next) return;
      _onAloudControlsMovement((next - previous).abs() * 100.0);
    });
    // 滚动阅读模式：按字符位置变化换算成页（每页约 pageCharCount 字）
    if (ReadBookConfig.instance.pageAnim == 3) {
      ref.listen<int>(readBookProvider.select((state) => state.durChapterPos), (
        previous,
        next,
      ) {
        if (previous == null || previous == next) return;
        final delta = (next - previous).abs();
        // 1000 字符约一屏，避免依赖上游的像素高度
        _onAloudControlsMovement(delta / 10.0);
      });
    }

    final notifier = ref.read(readAloudProvider.notifier);
    // 控件是横条：X 方向用宽度、Y 方向用高度
    final width = AppConfig.instance.readAloudControlsWidth.toDouble();
    final height = AppConfig.instance.readAloudControlsSize.toDouble();
    final screen = MediaQuery.sizeOf(context);
    final dock = AppConfig.instance.readAloudControlsDock;

    // 首次显示时确定位置：优先用保存过的，否则贴右下角
    if (_aloudControlsX < 0 || _aloudControlsY < 0) {
      if (ReadAloudControls.hasSavedPosition) {
        _aloudControlsX = AppConfig.instance.readAloudControlsX;
        _aloudControlsY = AppConfig.instance.readAloudControlsY;
      } else {
        _aloudControlsX = screen.width - width - ReadAloudControls.margin;
        _aloudControlsY =
            screen.height -
            height -
            DisplaySafety.insetsOf(context).bottom -
            ReadAloudControls.margin;
      }
    }
    // 贴边（对应上游 dock：x<.5 贴左，否则贴右）
    if (dock) {
      _aloudControlsX = _aloudControlsX + width / 2 < screen.width / 2
          ? ReadAloudControls.margin
          : screen.width - width - ReadAloudControls.margin;
    }

    final draggable = AppConfig.instance.readAloudControlsDrag;

    return Positioned(
      left: _aloudControlsX,
      top: _aloudControlsY,
      child: ReadAloudControls(
        isPlaying: aloud.isSpeaking,
        onTogglePlay: () {
          unawaited(aloud.isSpeaking ? notifier.pause() : notifier.resume());
        },
        // 上游长按停止朗读
        onLongPress: () => unawaited(notifier.stop()),
        onDragDelta: draggable
            ? (delta) {
                setState(() {
                  _aloudControlsX = (_aloudControlsX + delta.dx).clamp(
                    0.0,
                    screen.width - width,
                  );
                  _aloudControlsY = (_aloudControlsY + delta.dy).clamp(
                    0.0,
                    screen.height - height,
                  );
                });
              }
            : null,
        onDragEnd: draggable
            ? () {
                // 松手贴到最近的左右边缘，并持久化位置
                final snapped = _aloudControlsX + width / 2 < screen.width / 2
                    ? ReadAloudControls.margin
                    : screen.width - width - ReadAloudControls.margin;
                setState(() => _aloudControlsX = snapped);
                AppConfig.instance.readAloudControlsX = _aloudControlsX;
                AppConfig.instance.readAloudControlsY = _aloudControlsY;
              }
            : null,
      ),
    );
  }

  @override
  void screenOffTimerStart() {
    // 对应原项目 ReadBookActivity.screenOffTimerStart Line 1711-1726
    // 原项目使用 handler.post { ... } 异步执行，Flutter 同样异步调用以保持一致
    unawaited(_doScreenOffTimerStart());
  }

  /// 实际执行屏幕超时逻辑（对应原项目 screenOffTimerStart 的 handler.post { ... } 体内逻辑）
  Future<void> _doScreenOffTimerStart() async {
    if (_screenTimeOut < 0) {
      // 负值表示常亮（对应原项目 screenTimeOut < 0 -> keepScreenOn(true)）
      await keepScreenOn(true);
      return;
    }
    if (_screenTimeOut > 0) {
      // 对应原项目: val t = screenTimeOut - sysScreenOffTime; if (t > 0) { keepScreenOn(true); handler.postDelayed(...) }
      final sysScreenOffTime = await ScreenOffTimeHelper.sysScreenOffTime;
      final t = _screenTimeOut - sysScreenOffTime;
      if (t > 0) {
        await keepScreenOn(true);
        _screenOffTimer?.cancel();
        _screenOffTimer = Timer(Duration(milliseconds: _screenTimeOut), () {
          unawaited(keepScreenOn(false));
        });
      } else {
        // t <= 0：用户偏好时间小于系统息屏时间，不保持亮屏（对应原项目 keepScreenOn(false)）
        await keepScreenOn(false);
      }
    } else {
      // 0 表示不保持亮屏（对应原项目 screenTimeOut == 0 -> keepScreenOn(false)）
      await keepScreenOn(false);
    }
  }

  /// 更新屏幕超时时间（对应原项目 upScreenTimeOut Line 1702-1706）
  void _upScreenTimeOut() {
    final keepLightPrefer = int.tryParse(AppConfig.instance.keepLight) ?? 0;
    _screenTimeOut = keepLightPrefer * 1000;
    screenOffTimerStart();
  }

  // ========== 自动翻页停止（对应原项目 autoPageStop Line 1139-1146） ==========

  @override
  void autoPageStop() {
    if (_isAutoPage) {
      _autoPager?.stop();
      // 对应原项目: binding.readMenu.setAutoPage(false)
      // 对应原项目: upScreenTimeOut()（恢复屏幕超时设置）
      _upScreenTimeOut();
      setState(() {});
    }
  }

  // ========== ReadViewCallBack 实现 ==========

  @override
  bool hasPrevChapter() => _readState.hasPrevChapter;

  @override
  bool hasNextChapter() => _readState.hasNextChapter;

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    unawaited(
      _readNotifier.moveToNextChapter(
        false,
        upContentInPlace: upContentInPlace,
      ),
    );
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    unawaited(
      _readNotifier.moveToPrevChapter(
        false,
        toLast: false,
        upContentInPlace: upContentInPlace,
      ),
    );
  }

  @override
  String? get msg => _readState.msg;

  @override
  int get durChapterIndex => _readState.durChapterIndex;

  @override
  void loadContent(
    int chapterIndex, {
    required bool upContent,
    required bool resetPageOffset,
    bool forceReload = false,
  }) {
    unawaited(
      _readNotifier.loadContentAwait(
        chapterIndex,
        upContent: upContent,
        resetPageOffset: resetPageOffset,
        forceReload: forceReload,
      ),
    );
  }

  @override
  legado_page.PageViewState? get prevPage => null;

  @override
  legado_page.PageViewState? get curPage => null;

  @override
  legado_page.PageViewState? get nextPage => null;

  @override
  void Function()? get showContentEditDialog => _showContentEditDialog;

  /// 图片长按弹出操作菜单（对应原项目 ReadBookActivity.onImageLongPress Line 1386-1424）
  ///
  /// 原项目使用 PopupAction 显示菜单项：查看、刷新、保存、菜单、选择文件夹。
  /// 整个「图片操作」链路（菜单 / 刷新 / 保存 / 选目录 / 查看大图）已抽到
  /// `read_book_activity_parts.dart`，见 [_onImageLongPressImpl]。
  @override
  void onImageLongPress(double x, double y, String src) {
    _onImageLongPressImpl(state: this, x: x, y: y, src: src);
  }

  // ========== 按键/鼠标滚轮/音量键翻页（对应原项目 ReadBookActivity.onKeyDown/onKeyUp/onGenericMotionEvent） ==========

  /// 全局按键处理（对应原项目 onKeyDown/onKeyUp）
  ///
  /// 整个「按键/鼠标滚轮/音量键翻页」链路已抽到 `read_book_activity_parts.dart`，
  /// 见 [_handleKeyEventImpl]。
  bool _handleKeyEvent(KeyEvent event) {
    return _handleKeyEventImpl(state: this, event: event);
  }

  /// iOS 音量键翻页：音量升高=上一页，降低=下一页
  ///
  /// 系统只上报音量变化，拿不到按下/松开与长按语义，故只做单次翻页。
  void _onVolumeChanged(double volume) {
    final last = _lastVolume;
    _lastVolume = volume;
    if (last == null || last == volume) return;
    _volumeKeyPageImpl(
      state: this,
      direction: volume > last ? PageDirection.prev : PageDirection.next,
      longPress: false,
    );
  }

  /// 鼠标滚轮翻页（对应原项目 onGenericMotionEvent）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_onPointerSignalImpl]
  void _onPointerSignal(PointerSignalEvent event) {
    _onPointerSignalImpl(state: this, event: event);
  }

  void _showContentEditDialog() {
    if (!mounted) return;
    setState(() => _showMenu = false);
    unawaited(
      showDialog(
        context: context,
        builder: (context) => const ContentEditDialog(),
      ).then((result) {
        // 对应原项目 replaceContent 回调 Line 1102-1106
        // ContentEditDialog 保存后自动重新加载内容
      }),
    );
  }

  /// 保存编辑后的内容到缓存并重新加载当前章节（对应原项目 ReadBookActivity.replaceContent Line 1102-1106）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_replaceContentImpl]
  Future<void> replaceContent(String content) async {
    await _replaceContentImpl(state: this, content: content);
  }

  // ========== OptionsMenu 回调实现 - 对应原项目 book_read.xml 菜单项 ==========
  //
  // 以下九个菜单回调的实现已抽到 `read_book_activity_parts.dart`，母文件只保留委派。

  /// 刷新当前章节 - 对应原项目 menu_refresh / menu_refresh_dur Line 477-488
  void _refreshCurrentChapter() {
    _refreshCurrentChapterImpl(state: this, apply: setState);
  }

  /// 刷新后续章节 - 对应原项目 menu_refresh_after Line 490-500
  void _refreshAfterChapters() {
    _refreshAfterChaptersImpl(state: this, apply: setState);
  }

  /// 刷新全部 - 对应原项目 menu_refresh_all Line 502-511
  void _refreshAllChapters() {
    _refreshAllChaptersImpl(state: this, apply: setState);
  }

  /// 翻页动画配置 - 对应原项目 menu_page_anim Line 560-563
  void _showPageAnimConfig() {
    _showPageAnimConfigImpl(state: this, apply: setState);
  }

  /// 重新分段 - 对应原项目 menu_re_segment Line 528-532
  void _toggleReSegment() {
    _toggleReSegmentImpl(state: this);
  }

  /// 更新目录 - 对应原项目 menu_update_toc Line 516-525
  void _updateToc() {
    _updateTocImpl(state: this, apply: setState);
  }

  /// 繁简转换 - 对应原项目 ChineseConverter
  void _chineseConvert() {
    _chineseConvertImpl(state: this, apply: setState);
  }

  /// 复制章节URL - 对应原项目 ReadMenu 章节URL长按
  void _copyChapterUrl() {
    _copyChapterUrlImpl(state: this, apply: setState);
  }

  // 模拟阅读定时器（对应原项目 menu_simulated_reading）
  //
  // 这三个字段留在母文件：模拟阅读的实现已抽到 `_parts.dart`，但状态本身仍属于 State，
  // 由 impl 通过 `state._xxx` 读写（同一 library，私有成员可访问）。
  Timer? _simulatedReadingTimer;
  bool _isSimulatedReading = false;
  int _simulatedReadingSpeed = 5; // 秒/页

  /// 下载 - 对应原项目 menu_download（对应原项目 CacheBook.start）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_downloadChaptersImpl]
  void _downloadChapters() {
    _downloadChaptersImpl(
      state: this,
      apply: setState,
      startCache: _startCacheImplWrapper,
    );
  }

  /// [_downloadChaptersImpl] 需要的缓存启动回调（转发到 [_startCacheImpl]）
  Future<void> _startCacheImplWrapper(Book book, int start, int end) {
    return _startCacheImpl(state: this, book: book, start: start, end: end);
  }

  /// 模拟阅读 - 对应原项目 menu_simulated_reading（自动翻页+计时）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_simulatedReadingImpl]
  void _simulatedReading() {
    _simulatedReadingImpl(state: this, apply: setState);
  }

  /// 停止模拟阅读
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_stopSimulatedReadingImpl]
  void _stopSimulatedReading() {
    _stopSimulatedReadingImpl(state: this, apply: setState);
  }

  /// 编码设置 - 对应原项目 menu_set_charset（本地书籍）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_setCharsetImpl]
  void _setCharset() {
    _setCharsetImpl(state: this, apply: setState);
  }

  /// 倒序内容 - 对应原项目 menu_reverse_content
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_reverseContentImpl]
  void _reverseContent() {
    _reverseContentImpl(state: this, apply: setState);
  }

  /// 删除ruby标签 - 对应原项目 menu_del_ruby_tag
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_delRubyTagImpl]
  void _delRubyTag() {
    _delRubyTagImpl(state: this, apply: setState);
  }

  /// 删除h标签 - 对应原项目 menu_del_h_tag
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_delHTagImpl]
  void _delHTag() {
    _delHTagImpl(state: this, apply: setState);
  }

  /// 获取进度 - 对应原项目 menu_get_progress
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_getProgressImpl]
  void _getProgress() {
    _getProgressImpl(state: this, apply: setState);
  }

  /// 覆盖进度 - 对应原项目 menu_cover_progress
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_coverProgressImpl]
  void _coverProgress() {
    _coverProgressImpl(state: this, apply: setState);
  }

  /// 移除重复标题 - 对应原项目 menu_same_title_removed
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_sameTitleRemovedImpl]
  void _sameTitleRemoved() {
    _sameTitleRemovedImpl(state: this, apply: setState);
  }

  /// 图片样式 - 对应原项目 menu_image_style
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_imageStyleImpl]
  void _imageStyle() {
    _imageStyleImpl(state: this, apply: setState);
  }

  /// 检查 WebDAV 可用性（对应原项目 upMenu 中 AppWebDav.isOk 检查）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_checkWebDavAvailableImpl]
  Future<void> _checkWebDavAvailable() async {
    await _checkWebDavAvailableImpl(state: this, apply: setState);
  }

  /// 目录正则 - 对应原项目 menu_toc_regex
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_openTocRegexDialogImpl]
  void _openTocRegexDialog() {
    _openTocRegexDialogImpl(state: this, apply: setState);
  }

  /// 日志 - 对应原项目 menu_log
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_showAppLogDialogImpl]
  void _showAppLogDialog() {
    _showAppLogDialogImpl(state: this, apply: setState);
  }

  /// 帮助 - 对应原项目 menu_help -> showHelp("readMenuHelp")
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_showReadMenuHelpImpl]
  void _showReadMenuHelp() {
    _showReadMenuHelpImpl(state: this, apply: setState);
  }

  /// 书籍备忘录 - 对应上游 ReadBookActivity.showBookMemo Line 2176-2182
  ///
  /// 上游：`ReadBook.book?.let { showDialogFragment&lt;BookMemoDialog&gt;
  /// { putString("bookUrl", it.bookUrl) } }`，即只对当前书籍生效。
  void _showBookMemoDialog() {
    _showBookMemoDialogImpl(state: this, apply: setState);
  }

  /// 阅读菜单的书源自定义按钮（对应上游 ReadMenu.tvCustomBtn 点击/长按）
  Future<void> _onReadMenuCustomButton(bool longPress) async {
    final readState = ref.read(readBookProvider);
    final book = readState.book;
    if (book == null) return;
    await SourceCallBack.callBackBtn(
      event: longPress
          ? SourceCallBack.longClickCustomButton
          : SourceCallBack.clickCustomButton,
      source: readState.bookSource,
      book: book,
      chapter: readState.currentChapter,
      bookType: BookType.text,
    );
  }

  /// 启动定时备份任务（对应原项目 ReadBookActivity.startBackupJob Line 1568-1579）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_startBackupJobImpl]
  void _startBackupJob() {
    _startBackupJobImpl(state: this);
  }
}
