library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_const.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/download_path_helper.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_progress.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/app_webdav.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/helpers/intent_help.dart';
import 'package:legava/helpers/screen_off_time_helper.dart';
import 'package:legava/helpers/storage/backup.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';
import 'package:legava/models/cache_book.dart';
import 'package:legava/models/read_aloud.dart';
import 'package:legava/models/read_book.dart';
import 'package:legava/receivers/network_changed_listener.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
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
import 'package:legava/ui/book/read/page/auto_pager.dart';
import 'package:legava/ui/book/read/page/entities/page_direction.dart';
import 'package:legava/ui/book/read/page/entities/text_pos.dart';
import 'package:legava/ui/book/read/page/page_view.dart' as legado_page;
import 'package:legava/ui/book/read/page/provider/chapter_provider.dart';
import 'package:legava/ui/book/read/page/read_view.dart';
import 'package:legava/ui/book/read/read_book_search_bar.dart';
import 'package:legava/ui/book/read/read_menu.dart';
import 'package:legava/ui/book/read/text_action_menu.dart';
import 'package:legava/ui/book/searchContent/search_content_activity.dart';
import 'package:legava/ui/book/searchContent/search_content_view_model.dart';
import 'package:legava/ui/book/searchContent/search_result.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/book/toc/rule/txt_toc_rule_dialog.dart';
import 'package:legava/ui/dict/dict_dialog.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/replace/edit/replace_edit_activity.dart';
import 'package:legava/ui/replace/replace_rule_activity.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/a_cache.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/debounce.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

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
  void Function()? _cancelAloudStateListener;
  void Function()? _cancelTtsProgressListener;
  void Function()? _cancelKeepLightListener;
  void Function()? _cancelUpdateReadActionBarListener;
  void Function()? _cancelUpSeekBarListener;
  void Function()? _cancelUpBookTocListener;
  // 时间变化和电量变化事件监听取消函数（对应原项目 observeEvent TIME_CHANGED / BATTERY_CHANGED）
  void Function()? _cancelTimeChangedListener;
  void Function()? _cancelBatteryChangedListener;
  final _readViewKey = GlobalKey();
  final FocusNode _focusNode = FocusNode();
  late final LeadingTrailingDebounce _nextPageDebounce;
  late final LeadingTrailingDebounce _prevPageDebounce;

  String _readViewSelectedText() {
    try {
      return (_readViewKey.currentState as dynamic).getSelectText() as String;
    } catch (_) {
      return '';
    }
  }

  /// 当前阅读状态（**响应式**）
  ///
  /// 这里必须是 [WidgetRef.watch] 而非 `read`：本 getter 同时被 build 路径与事件
  /// 回调使用，而阅读页的**初次内容渲染依赖它建立订阅**。
  ///
  /// 曾经为减少重建将其改为 `ref.read`，结果内容加载完成后没有任何订阅能触发
  /// 本页重建，`curPageWidget` 停留在首次构建时的空 TextPage，表现为进入阅读页
  /// 一直显示「数据加载中...」、翻页后才出内容。故保留 watch。
  ///
  /// 若后续要做重建优化，务必在 build 路径上显式订阅内容就绪相关字段
  /// （如 `curTextChapter`），不能简单地把这里的 watch 去掉。
  ReadBookState get _readState => ref.watch(readBookProvider);
  late final ReadBookNotifier _readNotifier;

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
    _nextPageDebounce = LeadingTrailingDebounce(
      wait: 600,
      leading: true,
      trailing: false,
    );
    _prevPageDebounce = LeadingTrailingDebounce(
      wait: 600,
      leading: true,
      trailing: false,
    );
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    // 监听 UP_CONFIG 事件 - 对应原项目 ReadBookActivity.observeLiveBus Line 1640-1656
    _cancelUpConfigListener = observeEvent(EventBus.upConfig, (data) {
      if (data is List) {
        // 同步 textScaleFactor（对应原项目 spToPx() 中的 fontScale 补偿）
        // 确保事件触发 upStyle() 时使用最新的系统字体缩放设置
        ChapterProvider.textScaleFactor = MediaQuery.textScalerOf(
          context,
        ).scale(1.0);
        var needsRebuild = false;
        for (final value in data) {
          switch (value) {
            case 0: // upSystemUiVisibility
              upSystemUiVisibility();
              break;
            case 1: // upBg
              unawaited(ReadBookConfig.upBg());
              needsRebuild = true;
              break;
            case 2: // upStyle
              ChapterProvider.upStyle();
              needsRebuild = true;
              break;
            case 5: // loadContent
              if (_readState.isInitFinish) {
                unawaited(_readNotifier.loadContentAwait(
                  _readState.durChapterIndex,
                  upContent: true,
                  resetPageOffset: false,
                  forceReload: true,
                ));
              }
              break;
            case 6: // upContent
              // 对齐原项目: readView.upContent(resetPageOffset = false)
              // 刷新当前页面显示（非重新加载内容），确保样式变更后立即重绘
              (_readViewKey.currentState as dynamic)?.upContent(
                resetPageOffset: false,
              );
              break;
            case 7: // textSelectAble
              needsRebuild = true;
              break;
            case 8: // upTextLetterSpacing/lineSpacingExtra/paragraphSpacing
              ChapterProvider.upStyle();
              break;
            case 9: // upTextBold - 对应原项目 readView.invalidateTextPage()
              // invalidateTextPage 在 optimizeRender=true 时失效 CanvasRecorder 缓存
              // 在 optimizeRender=false 时为 no-op（与原项目一致）
              (_readViewKey.currentState as dynamic)?.invalidateTextPage();
              needsRebuild = true;
              break;
            case 10: // upPadding/upLayout
              ChapterProvider.upLayout();
              // 布局变化可能影响 doublePage，需要重新加载内容
              if (_readState.isInitFinish) {
                unawaited(_readNotifier.loadContentAwait(
                  _readState.durChapterIndex,
                  upContent: true,
                  resetPageOffset: false,
                  forceReload: true,
                ));
              }
              break;
            case 11: // upUnderline
              needsRebuild = true;
              break;
            case 12: // upPageAnim - 翻页动画变更
              (_readViewKey.currentState as dynamic)?.upPageAnim();
              needsRebuild = true;
              break;
          }
        }
        // 合并多次 setState 为一次，避免循环内重复重建（对齐原项目 observeLiveBus 单事件刷新）
        if (needsRebuild) {
          setState(() {});
        }
        // 屏幕方向（screenOrientation）与屏幕常亮（keep_light）原本只在阅读页
        // initState 时应用一次：改完设置后不发任何事件，必须退出重进才生效
        // （keep_light 虽已监听 EventBus.keepLight，但全仓无人发送该事件）。
        // 两者都只是"读取当前设置重新应用"，属幂等操作，故每次配置刷新时重算，
        // 代价仅是一次 SystemChrome 调用与计时器重启，使设置即时生效。
        setOrientation();
        _upScreenTimeOut();
      }
    });
    // 监听朗读状态事件 - 对应原项目 ReadBookActivity.observeLiveBus ALOUD_STATE Line 1657-1667
    _cancelAloudStateListener = observeEvent(EventBus.aloudState, (data) {
      if (data is int) {
        // 朗读停止或暂停时，移除朗读高亮
        if (data == 2 || data == 3) {
          // Status.STOP=2, Status.PAUSE=3
          final curTextChapter = _readState.curTextChapter;
          if (curTextChapter != null) {
            final page = curTextChapter.getPageByReadPos(
              _readState.durChapterPos,
            );
            if (page != null) {
              page.removePageAloudSpan();
              setState(() {});
            }
          }
        }
      }
    });
    // 监听 TTS 进度事件 - 对应原项目 ReadBookActivity.observeLiveBusSticky TTS_PROGRESS Line 1668-1681
    _cancelTtsProgressListener = observeEvent(EventBus.ttsProgress, (data) {
      if (data is int) {
        _handleTtsProgress(data);
      }
    });
    // 监听屏幕常亮设置变更 - 对应原项目 ReadBookActivity.observeLiveBus PreferKey.keepLight Line 1682-1684
    _cancelKeepLightListener = observeEvent(EventBus.keepLight, (data) {
      _upScreenTimeOut();
    });
    // 监听菜单栏更新事件 - 对应原项目 ReadBookActivity.observeLiveBus UPDATE_READ_ACTION_BAR Line 1694-1696
    _cancelUpdateReadActionBarListener = observeEvent(
      EventBus.updateReadActionBar,
      (data) {
        if (mounted) setState(() {});
      },
    );
    // 监听进度条更新事件 - 对应原项目 ReadBookActivity.observeLiveBus UP_SEEK_BAR Line 1697-1699
    _cancelUpSeekBarListener = observeEvent(EventBus.upSeekBar, (data) {
      if (mounted) setState(() {});
    });
    // 监听目录更新事件 - 对应原项目 ReadBook.onChapterListUpdated(book)
    // 当目录页更新目录规则后，通知阅读页刷新章节列表
    _cancelUpBookTocListener = observeEvent(EventBus.upBookShelf, (data) {
      if (!mounted) return;
      // 对应原项目 ReadBook.onChapterListUpdated(book)
      // 重新加载当前书籍的章节列表
      final bookUrl = data is String ? data : null;
      final currentBook = _readState.book;
      if (currentBook != null &&
          (bookUrl == null || bookUrl == currentBook.bookUrl)) {
        unawaited(_readNotifier.loadChapterList(currentBook.bookUrl));
      }
    });
    // 监听时间变化事件 - 对应原项目 observeEvent<String>(EventBus.TIME_CHANGED) { readView.upTime() }
    // 注意: 不调用 Activity setState，readView.upTime() 内部已通过自身 setState 重建阅读视图，
    // 对齐原项目仅刷新 readView 的精细度，避免整页重建（原项目 ReadBookActivity 无 recreate 调用）。
    _cancelTimeChangedListener = observeEvent(EventBus.timeChanged, (data) {
      if (!mounted) return;
      try {
        (_readViewKey.currentState as dynamic)?.upTime();
      } catch (_) {}
    });
    // 监听电量变化事件 - 对应原项目 observeEvent<Int>(EventBus.BATTERY_CHANGED) { readView.upBattery(it) }
    // 注意: 不调用 Activity setState，readView.upBattery() 内部已通过自身 setState 重建阅读视图，
    // 对齐原项目仅刷新 readView 的精细度，避免整页重建。
    _cancelBatteryChangedListener = observeEvent(EventBus.batteryChanged, (
      data,
    ) {
      if (!mounted) return;
      if (data is int) {
        try {
          (_readViewKey.currentState as dynamic)?.upBattery(data);
        } catch (_) {}
      }
    });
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
    unawaited(ReadBookConfig.upBg().then((_) {
      if (mounted) setState(() {});
    }));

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    _nextPageDebounce.dispose();
    _prevPageDebounce.dispose();
    _focusNode.dispose();
    _cancelUpConfigListener?.call();
    _cancelAloudStateListener?.call();
    _cancelTtsProgressListener?.call();
    _cancelKeepLightListener?.call();
    _cancelUpdateReadActionBarListener?.call();
    _cancelUpSeekBarListener?.call();
    _cancelUpBookTocListener?.call();
    _cancelTimeChangedListener?.call();
    _cancelBatteryChangedListener?.call();
    _screenOffTimer?.cancel();
    _simulatedReadingTimer?.cancel();
    _backupTimer?.cancel();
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
    unawaited(Future(() => _readNotifier.releaseAndCancel()));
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
        unawaited(_readNotifier.initBookForRead(
          _readState.book!,
          inBookshelf: widget.inBookshelf,
        ));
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
          unawaited(_readNotifier.syncProgress(
            newProgressAction: (progress) {
              if (mounted) sureNewProgress(progress);
            },
          ));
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('reading_paused'))));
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
      upSystemUiVisibility(toolBarHide: true);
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
    unawaited(showDialog(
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
    ));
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
    return Listener(
      onPointerSignal: _onPointerSignal,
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
  }

  @override
  Widget? buildReadMenu(BuildContext context) {
    if (!_showMenu) return null;

    // 菜单只在展开时挂载，这里显式订阅它真正渲染出来的字段，
    // 而不是订阅整个 ReadBookState（后者会让阅读页整页重建）。
    final menu = ref.watch(
      readBookProvider.select(
        (s) => (
          book: s.book,
          chapter: s.currentChapter,
          bookSource: s.bookSource,
          pageSize: s.curTextChapter?.pageSize ?? 1,
          pageIndex: s.durPageIndex,
          chapterSize: s.chapterList.length,
          chapterIndex: s.durChapterIndex,
          sameTitleRemoved: s.curTextChapter?.sameTitleRemoved ?? false,
        ),
      ),
    );

    final book = menu.book;
    final chapter = menu.chapter;

    return ReadMenu(
      bookName: book?.name,
      chapterName: chapter?.title ?? book?.durChapterTitle,
      chapterUrl: chapter?.url,
      isLocalBook: book?.isLocal ?? false,
      sourceName: menu.bookSource?.bookSourceName,
      onClose: () {
        Navigator.pop(context);
      },
      onDismiss: () {
        setState(() {
          _showMenu = false;
          bottomDialog = 0;
        });
        upSystemUiVisibility(toolBarHide: true);
        _focusNode.requestFocus();
      },
      onPreviousChapter: () {
        unawaited(_readNotifier.moveToPrevChapter(false, toLast: false));
        setState(() => _showMenu = false);
      },
      onNextChapter: () {
        unawaited(_readNotifier.moveToNextChapter(false));
        setState(() => _showMenu = false);
      },
      // 按页模式跳转（对应原项目 ReadBook.skipToPage）
      onSkipToPage: (pageIndex) {
        _readNotifier.skipToPage(pageIndex);
      },
      // 按章节模式跳转（对应原项目 callBack.skipToChapter）
      onSkipToChapter: (chapterIndex) {
        _readNotifier.saveCurrentBookProgress();
        unawaited(_readNotifier.loadContentAwait(chapterIndex, upContent: true));
      },
      // 当前章节页数和页码（对应原项目 curTextChapter.pageSize / durPageIndex）
      pageSize: menu.pageSize,
      currentPageIndex: menu.pageIndex,
      // 模拟章节总数（对应原项目 ReadBook.simulatedChapterSize）
      simulatedChapterSize: menu.chapterSize,
      // 当前章节索引（对应原项目 ReadBook.durChapterIndex）
      currentChapterIndex: menu.chapterIndex,
      onCatalog: _openChapterList,
      onReadAloud: _showReadAloudDialog,
      onReadAloudLongPress: _showReadAloudDialog,
      onSearchContent: () => openSearchActivity(null),
      onAutoPage: _autoPage,
      isAutoPaging: _isAutoPage,
      onNightMode: _toggleNightMode,
      onReplaceRule: _openReplaceRule,
      onReplaceRuleToggle: changeReplaceRuleState,
      isReplaceRuleEnabled: _readState.book?.getUseReplaceRule() ?? true,
      onChapterNameTap: _openChapterUrl,
      onBookInfo: _openBookInfo,
      onInterfaceSettings: _showReadStyleDialog,
      onMoreSettings: _showMoreConfigDialog,
      onSourceLogin: _openSourceLogin,
      onSourceEdit: _openSourceEdit,
      onSourceDisable: _disableSource,
      hasVipChapter: _hasVipChapter(),
      hasLoginUrl:
          menu.bookSource?.loginUrl != null &&
          menu.bookSource!.loginUrl!.isNotEmpty,
      onChapterPay: _chapterPay,
      // 换源回调 - 对应原项目 ReadBookActivity.onCompatOptionsItemSelected menu_change_source
      onChangeSource: _openChangeBookSourceDialog,
      // 章节换源回调 - 对应原项目 ReadBookActivity.onCompatOptionsItemSelected menu_chapter_change_source
      onChangeChapterSource: _openChangeChapterSourceDialog,
      // OptionsMenu 回调 - 对应原项目 book_read.xml 菜单项
      onRefreshCurrent: _refreshCurrentChapter,
      onRefreshAfter: _refreshAfterChapters,
      onRefreshAll: _refreshAllChapters,
      onAddBookmark: addBookmark,
      onEditContent: _showContentEditDialog,
      onPageAnim: _showPageAnimConfig,
      onToggleReplaceRule: changeReplaceRuleState,
      onReSegment: _toggleReSegment,
      onUpdateToc: _updateToc,
      onEffectiveReplaces: _showEffectiveReplacesDialog,
      onOpenInBrowser: _openChapterUrl,
      onChineseConvert: _chineseConvert,
      onCopyUrl: _copyChapterUrl,
      // 新增菜单项回调 - 对应原项目 book_read.xml 缺失的菜单项
      onDownload: _downloadChapters,
      onSimulatedReading: _simulatedReading,
      onSetCharset: _setCharset,
      onReverseContent: _reverseContent,
      onDelRubyTag: _delRubyTag,
      onDelHTag: _delHTag,
      onGetProgress: _getProgress,
      onCoverProgress: _coverProgress,
      onSameTitleRemoved: _sameTitleRemoved,
      onImageStyle: _imageStyle,
      // 新增菜单项回调 - 对应原项目 book_read.xml 缺失的菜单项
      onTocRegex: _openTocRegexDialog,
      onLog: _showAppLogDialog,
      onHelp: _showReadMenuHelp,
      // 菜单项可见性和勾选状态 - 对应原项目 upMenu()
      isLocalTxt: book?.isLocalTxt ?? false,
      isEpub: book?.isEpub ?? false,
      isReplaceRuleChecked: book?.getUseReplaceRule() ?? true,
      isReSegmentChecked: book?.getReSegment() ?? false,
      isDelRubyTagChecked: book?.getDelTag(Book.rubyTag) ?? false,
      isDelHTagChecked: book?.getDelTag(Book.hTag) ?? false,
      isSameTitleRemovedChecked: menu.sameTitleRemoved,
      canSyncProgress: widget.inBookshelf && _canSyncProgress,
    );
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
    unawaited(Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
    ).then((result) {
      // 对应原项目 replaceActivity 结果回调 Line 172-177
      if (result == true && mounted) {
        // 替换规则编辑后刷新（对应原项目 viewModel.replaceRuleChanged()）
        unawaited(_readNotifier.replaceRuleChanged());
      }
    }));
  }

  @override
  void changeReplaceRuleState() {
    // 对应原项目 changeReplaceRuleState Line 1559-1566
    final book = _readState.book;
    if (book == null) return;
    book.setUseReplaceRule(!book.getUseReplaceRule());
    unawaited(_readNotifier.saveProgress());
    // 重新加载内容以应用替换规则变化
    unawaited(_readNotifier.loadContentAwait(
      _readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ));
  }

  // ========== 章节URL打开（对应原项目 ReadMenu.kt 章节名点击用浏览器打开） ==========

  void _openChapterUrl() async {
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
    unawaited(Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookInfoActivity(name: book.name, author: book.author),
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
    }));
  }

  // ========== 换源对话框（对应原项目 ReadBookActivity Line 456-475 ChangeBookSourceDialog/ChangeChapterSourceDialog） ==========

  /// 打开换源对话框 - 对应原项目 menu_change_source / menu_book_change_source
  void _openChangeBookSourceDialog() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null || book.isLocal) return;
    unawaited(showDialog(
      context: context,
      builder: (_) => ChangeSourceDialog(currentBook: book),
    ).then((result) {
      // 换源对话框关闭后，如果换源成功，重新加载内容
      if (result == true && mounted) {
        unawaited(_readNotifier.loadOrUpContent());
      }
    }));
  }

  /// 打开章节换源对话框 - 对应原项目 menu_chapter_change_source
  void _openChangeChapterSourceDialog() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null || book.isLocal) return;
    final chapter = _readState.currentChapter;
    if (chapter == null) return;
    unawaited(showDialog(
      context: context,
      builder: (_) => ChangeChapterSourceDialog(
        bookUrl: book.bookUrl,
        chapterIndex: chapter.index,
        chapterTitle: chapter.title,
        onContentReplaced: (content) {
          unawaited(replaceContent(content));
        },
      ),
    ));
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
    unawaited(showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (_) => const ReadStyleDialog(),
    ));
  }

  // ========== 更多设置对话框（对应原项目 showMoreSetting Line 1215-1217） ==========

  void _showMoreConfigDialog() {
    // 对应原项目 showDialogFragment<MoreConfigDialog>()，底部弹出
    // constraints 突破 showModalBottomSheet 在宽屏上默认 maxWidth=640 的限制，
    // 对齐原项目 setLayout(MATCH_PARENT, ...) 全屏宽行为
    unawaited(showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (_) => const MoreConfigDialog(),
    ));
  }

  // ========== 自动翻页（对应原项目 autoPage Line 1127-1137 / autoPageStop Line 1139-1146） ==========

  void _autoPage() {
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
    unawaited(showDialog<void>(
      context: context,
      builder: (_) => AutoReadDialog(callBack: _autoReadCallBack),
    ).then((_) {
      // 对应原项目 AutoReadDialog.onDismiss: bottomDialog--
      if (!mounted) return;
      bottomDialog = bottomDialog - 1;
    }));
  }

  // ========== 朗读对话框（对应原项目 showReadAloudDialog Line 1120-1122 / onClickReadAloud Line 1326-1377） ==========

  void _showReadAloudDialog() {
    // 对应原项目: showDialogFragment<ReadAloudDialog>()
    setState(() => _showMenu = false);
    unawaited(showDialog<void>(
      context: context,
      builder: (_) => ReadAloudDialog(callBack: _readAloudCallBack),
    ));
  }

  Future<void> _onClickReadAloud() async {
    // 对应原项目 onClickReadAloud Line 1326-1377
    final aloud = ref.read(readAloudProvider);
    final notifier = ref.read(readAloudProvider.notifier);

    if (!aloud.isSpeaking) {
      // 对应原项目: !BaseReadAloudService.isRun -> ReadAloud.upReadAloudClass(); ReadBook.readAloud()
      await _readNotifier.readAloud();
      return;
    }
    // 对应原项目: BaseReadAloudService.pause -> ReadAloud.resume / else -> ReadAloud.pause
    await notifier.toggle();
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

    unawaited(Navigator.push<TocActivityResult>(
      context,
      MaterialPageRoute(builder: (_) => TocScreen(bookUrl: book.bookUrl)),
    ).then((result) {
      if (result != null && mounted) {
        unawaited(_readNotifier.openChapter(result.index));
      }
    }));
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
    unawaited(Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            BookSourceEditActivity(bookSourceUrl: bookSource.bookSourceUrl),
      ),
    ).then((result) {
      // 对应原项目 sourceEditActivity 结果回调 Line 164-170
      if (result == true && mounted) {
        // 书源编辑后更新（对应原项目 viewModel.upBookSource { upMenuView() }）
        unawaited(_readNotifier.upBookSource(() {
          if (mounted) setState(() {});
        }));
      }
    }));
  }

  Future<void> _disableSource() async {
    // 对应原项目: disableSource() -> viewModel.disableSource()
    setState(() => _showMenu = false);
    final bookSource = _readState.bookSource;
    if (bookSource == null) return;
    bookSource.enabled = false;
    await appDb.bookSourceDao.updateBookSource(bookSource);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('source_disabled'))));
    }
  }

  /// 是否有VIP未付费章节（对应原项目 ReadMenu 章节付费判断逻辑）
  bool _hasVipChapter() {
    final bookSource = _readState.bookSource;
    if (bookSource == null) return false;
    // 需要有 loginUrl 且当前章节为 VIP 且未付费
    if (bookSource.loginUrl == null || bookSource.loginUrl!.isEmpty) {
      return false;
    }
    final chapter = _readState.currentChapter;
    if (chapter == null) return false;
    return chapter.isVip && !chapter.isPay;
  }

  /// 章节付费（对应原项目 ReadMenu 章节付费选项）
  void _chapterPay() async {
    final book = _readState.book;
    if (book == null || book.isLocal) return;

    final chapter = _readState.currentChapter;
    if (chapter == null) return;

    // 弹出确认对话框（对应原项目 ReadBookActivity.payAction）
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _buildChapterPayConfirmDialog(
        dialogContext: ctx,
        chapterTitle: chapter.title,
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final bookSource = _readState.bookSource;
      if (bookSource == null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('no_source_info'))));
        return;
      }

      final payAction = bookSource.ruleContent?.payAction;
      if (payAction == null || payAction.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('source_no_pay_rule'))),
        );
        return;
      }

      // 使用 AnalyzeRule 执行付费 JS
      final analyzeRule = AnalyzeRule(source: book);
      analyzeRule.setContent(chapter, baseUrl: chapter.url);
      final result = (await analyzeRule.evalJSAsync(payAction)).toString();

      if (!mounted) return;

      if (result.startsWith('http://') || result.startsWith('https://')) {
        // 打开付费页面
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChapterWebViewPage(
              url: result,
              title: 'chapter_pay_label'.getString(context),
            ),
          ),
        );
      } else if (result.toLowerCase() == 'true') {
        // 购买成功，刷新目录和内容
        unawaited(_readNotifier.loadChapterList(book.bookUrl));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('purchase_success'))));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('pay_action_returned_with_arg', [result]),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('pay_action_error_with_arg', [e])),
        ),
      );
    }
  }

  // ========== 菜单显示/隐藏（对应原项目 showActionMenu Line 1108-1115） ==========

  @override
  void showActionMenu() {
    // 正在选择搜索结果时，不弹出菜单（对应原项目 isSelectingSearchResult 判断）
    if (_isSelectingSearchResult) return;
    final aloud = ref.read(readAloudProvider);
    // 对应原项目: BaseReadAloudService.isRun -> showReadAloudDialog()
    if (aloud.isSpeaking) {
      _showReadAloudDialog();
      return;
    }
    // 对应原项目: isAutoPage -> showDialogFragment<AutoReadDialog>()
    if (_isAutoPage) {
      _showAutoReadDialog();
      return;
    }
    // 对应原项目: isShowingSearchResult -> binding.searchMenu.runMenuIn()
    if (_isShowingSearchResult) {
      // 搜索模式下切换搜索栏显示
      setState(() {
        _showMenu = !_showMenu;
        bottomDialog = _showMenu ? 1 : 0;
      });
      return;
    }

    // 对应原项目: else -> binding.readMenu.runMenuIn()
    setState(() {
      _showMenu = !_showMenu;
      bottomDialog = _showMenu ? 1 : 0;
    });
    upSystemUiVisibility(toolBarHide: !_showMenu);
    if (!_showMenu) {
      _focusNode.requestFocus();
    }
  }

  // ========== 书签（对应原项目 addBookmark） ==========

  @override
  void addBookmark() {
    final book = _readState.book;
    final page = _readState.curTextChapter?.getPage(_readState.durPageIndex);
    if (book == null || page == null) return;

    final bookmark = book.createBookMark();
    bookmark.chapterIndex = _readState.durChapterIndex;
    bookmark.chapterPos = _readState.durChapterPos;
    bookmark.chapterName = page.title;
    bookmark.bookText = page.text.trim();

    unawaited(showDialog(
      context: context,
      builder: (context) => BookmarkDialog(
        bookmark: bookmark,
        position: -1,
        onDelete: () => Navigator.pop(context),
        onUpdate: (updated) async {
          await appDb.bookmarkDao.insertBookmark(bookmark: updated);
          if (!context.mounted) return;
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('bookmark_saved'))));
        },
      ),
    ));
  }

  // ========== 文本选择操作菜单（对应原项目 showTextActionMenu / TextActionMenu.CallBack） ==========

  TextActionMenu? _textActionMenu;

  @override
  void showTextActionMenu(Rect selectionRect) {
    _textActionMenu?.dismiss();
    if (!mounted) return;
    final selectedText = _readViewSelectedText();
    _textActionMenu = TextActionMenu(
      selectedText: selectedText,
      callback: _TextActionMenuCallback(this),
    );
    try {
      final overlayState = Overlay.of(context);
      _textActionMenu!.show(
        overlayState,
        selectionRect,
        viewportHeight: MediaQuery.of(context).size.height,
      );
    } catch (e) {
      _textActionMenu = null;
    }
  }

  void _dismissTextActionMenu() {
    _textActionMenu?.dismiss();
    _textActionMenu = null;
  }

  // ========== TextActionMenu 回调实现 ==========

  void _onTextAction(TextAction action) {
    _dismissTextActionMenu();
    final selectedText = _readViewSelectedText();
    switch (action) {
      case TextAction.copy:
        if (selectedText.isNotEmpty) {
          unawaited(Clipboard.setData(ClipboardData(text: selectedText)));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('copied_to_clipboard'.getString(context)),
              duration: const Duration(seconds: 1),
            ),
          );
        }
        break;
      case TextAction.replace:
        _openReplaceEditWithSelectedText();
        break;
      case TextAction.bookmark:
        addBookmark();
        break;
      case TextAction.aloud:
        unawaited(_readNotifier.readAloud());
        break;
      case TextAction.dict:
        _showDictDialog();
        break;
      case TextAction.searchContent:
        final selectedText = _readViewSelectedText();
        openSearchActivity(selectedText);
        break;
      case TextAction.browser:
        unawaited(_openSelectedTextInBrowser());
        break;
      case TextAction.share:
        _shareSelectedText();
        break;
    }
  }

  void _showDictDialog() {
    final selectedText = _readViewSelectedText();
    if (selectedText.isEmpty) return;
    unawaited(showDialog(
      context: context,
      builder: (_) => DictDialog(word: selectedText),
    ));
  }

  /// 在浏览器中搜索选中文本 - 对应原项目 menu_browser
  Future<void> _openSelectedTextInBrowser() async {
    final text = _readViewSelectedText().trim();
    if (text.isEmpty) return;

    // 提前捕获，避免 await 之后使用 BuildContext
    final messenger = ScaffoldMessenger.of(context);
    final cannotOpenMsg = AppI18n.t('cannot_open_link');

    Uri url;
    if (_isAbsUrl(text)) {
      url = Uri.parse(text);
    } else {
      url = Uri.parse(
        'https://www.google.com/search?q=${Uri.encodeComponent(text)}',
      );
    }

    try {
      // 原先此处 `catch (_) {}` 静默吞掉一切异常，
      // 包括 canLaunchUrl 返回 false（设备上没有可处理该链接的应用）的情况，
      // 用户点「浏览器搜索」后表现为「点了没反应」。这里补上可见反馈。
      final canLaunch = await canLaunchUrl(url);
      if (!canLaunch) {
        if (!mounted) return;
        messenger.showSnackBar(SnackBar(content: Text(cannotOpenMsg)));
        return;
      }
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      AppLog().put('打开链接失败: $url', error: e);
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(cannotOpenMsg)));
    }
  }

  /// 分享选中文本 - 对应原项目 menu_share
  void _shareSelectedText() {
    final text = _readViewSelectedText();
    if (text.isEmpty) return;
    unawaited(SharePlus.instance.share(ShareParams(text: text)));
  }

  // ========== 生效替换规则对话框（对应原项目 EffectiveReplacesDialog） ==========

  void _showEffectiveReplacesDialog() {
    unawaited(showDialog(
      context: context,
      builder: (_) => const EffectiveReplacesDialog(),
    ));
  }

  /// 打开替换规则编辑页面并预填选中文字（对应原项目 ReadBookActivity Line 866-883 menu_replace）
  ///
  /// 原项目逻辑：
  /// 1. 构建 scopes 列表（书名 + 书源URL）
  /// 2. 将选中文字按行 trim 后拼接为 pattern
  /// 3. 启动 ReplaceEditActivity 并传入 pattern 和 scope
  void _openReplaceEditWithSelectedText() {
    final selectedText = _readViewSelectedText();
    if (selectedText.isEmpty) return;

    // 对应原项目：val text = selectedText.lineSequence().map { it.trim() }.joinToString("\n")
    final text = selectedText.split('\n').map((line) => line.trim()).join('\n');

    // 对应原项目：构建 scopes 列表
    final scopes = <String>[];
    final bookName = _readState.book?.name;
    if (bookName != null) {
      scopes.add(bookName);
    }
    final sourceUrl = _readState.bookSource?.bookSourceUrl;
    if (sourceUrl != null) {
      scopes.add(sourceUrl);
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ReplaceEditActivity(pattern: text, scope: scopes.join(';')),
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
      unawaited(showDialog<void>(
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
      ));
    }
    // confirmRestoreProcess == false: 不恢复，不做任何操作
  }

  // ========== 进度同步（对应原项目 sureNewProgress） ==========

  @override
  void sureNewProgress(dynamic progress) {
    if (progress is! BookProgress) return;
    unawaited(showDialog<void>(
      context: context,
      builder: (ctx) => _buildSyncBookProgressDialog(
        dialogContext: ctx,
        progress: progress,
        onJump: () => _readNotifier.setProgress(progress),
      ),
    ));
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

  /// 处理 TTS 进度事件 - 更新朗读高亮
  void _handleTtsProgress(int chapterStart) {
    final aloud = ref.read(readAloudProvider);
    if (!aloud.isSpeaking) return;

    final curTextChapter = _readState.curTextChapter;
    if (curTextChapter == null) return;

    // 更新朗读位置 - 对应原项目 ReadBook.durChapterPos = chapterStart
    _readNotifier.updateDurChapterPos(chapterStart);

    final pageIndex = _readState.durPageIndex;
    final aloudSpanStart =
        chapterStart - curTextChapter.getReadLength(pageIndex);
    final page = curTextChapter.getPage(pageIndex);
    if (page != null) {
      page.upPageAloudSpan(aloudSpanStart);
      setState(() {});
    }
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
    unawaited(_readNotifier.moveToNextChapter(false, upContentInPlace: upContentInPlace));
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    unawaited(_readNotifier.moveToPrevChapter(
      false,
      toLast: false,
      upContentInPlace: upContentInPlace,
    ));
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
    unawaited(_readNotifier.loadContentAwait(
      chapterIndex,
      upContent: upContent,
      resetPageOffset: resetPageOffset,
      forceReload: forceReload,
    ));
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

  /// 鼠标滚轮翻页（对应原项目 onGenericMotionEvent）
  ///
  /// 实现见 `read_book_activity_parts.dart` 的 [_onPointerSignalImpl]
  void _onPointerSignal(PointerSignalEvent event) {
    _onPointerSignalImpl(state: this, event: event);
  }

  void _showContentEditDialog() {
    if (!mounted) return;
    setState(() => _showMenu = false);
    unawaited(showDialog(
      context: context,
      builder: (context) => const ContentEditDialog(),
    ).then((result) {
      // 对应原项目 replaceContent 回调 Line 1102-1106
      // ContentEditDialog 保存后自动重新加载内容
    }));
  }

  /// 保存编辑后的内容到缓存并重新加载当前章节（对应原项目 ReadBookActivity.replaceContent Line 1102-1106）
  ///
  /// 原项目逻辑：
  /// - 保存编辑后的内容（viewModel.saveContent(it, content)）
  /// - 重新加载当前章节
  Future<void> replaceContent(String content) async {
    final book = _readState.book;
    if (book == null) return;

    // 获取当前章节
    final chapter = await appDb.bookChapterDao.getChapterByIndex(
      book.bookUrl,
      _readState.durChapterIndex,
    );
    if (chapter == null) return;

    // 保存编辑后的内容到缓存（对应原项目 viewModel.saveContent(it, content)）
    await BookHelp.saveText(book, chapter, content);

    // 重新加载当前章节
    await _readNotifier.loadContentAwait(
      _readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    );
  }

  // ========== OptionsMenu 回调实现 - 对应原项目 book_read.xml 菜单项 ==========

  /// 刷新当前章节 - 对应原项目 menu_refresh / menu_refresh_dur Line 477-488
  void _refreshCurrentChapter() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(_readNotifier.loadContentAwait(
      _readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ));
  }

  /// 刷新后续章节 - 对应原项目 menu_refresh_after Line 490-500
  void _refreshAfterChapters() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(_readNotifier.refreshContentAfter());
  }

  /// 刷新全部 - 对应原项目 menu_refresh_all Line 502-511
  void _refreshAllChapters() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(_readNotifier.refreshContentAll());
  }

  /// 翻页动画配置 - 对应原项目 menu_page_anim Line 560-563
  void _showPageAnimConfig() {
    setState(() => _showMenu = false);
    // 打开阅读样式对话框的翻页动画部分
    unawaited(showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (_) => const ReadStyleDialog(),
    ));
  }

  /// 重新分段 - 对应原项目 menu_re_segment Line 528-532
  void _toggleReSegment() {
    final book = _readState.book;
    if (book == null) return;
    book.setReSegment(!book.getReSegment());
    unawaited(_readNotifier.loadContentAwait(
      _readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ));
  }

  /// 更新目录 - 对应原项目 menu_update_toc Line 516-525
  void _updateToc() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(_readNotifier.loadChapterList(book.bookUrl));
  }

  /// 繁简转换 - 对应原项目 ChineseConverter
  void _chineseConvert() {
    setState(() => _showMenu = false);
    final type = AppConfig.instance.chineseConverterType;
    AppConfig.instance.chineseConverterType = (type + 1) % 3;
    // 重新加载当前章节内容以应用繁简转换
    unawaited(_readNotifier.loadContentAwait(
      _readState.durChapterIndex,
      upContent: true,
      resetPageOffset: false,
    ));
  }

  /// 复制章节URL - 对应原项目 ReadMenu 章节URL长按
  void _copyChapterUrl() {
    setState(() => _showMenu = false);
    final chapter = _readState.currentChapter;
    if (chapter == null) return;
    final url = chapter.url;
    if (url.isEmpty) return;
    unawaited(Clipboard.setData(ClipboardData(text: url)));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('url_copied'.getString(context)),
        duration: const Duration(seconds: 1),
      ),
    );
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
  void _getProgress() {
    setState(() => _showMenu = false);
    unawaited(_readNotifier.syncProgress(
      newProgressAction: (progress) {
        if (mounted) sureNewProgress(progress);
      },
    ));
  }

  /// 覆盖进度 - 对应原项目 menu_cover_progress
  void _coverProgress() {
    setState(() => _showMenu = false);
    unawaited(_readNotifier.saveProgress());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('progress_covered')),
          duration: const Duration(seconds: 1),
        ),
      );
    }
  }

  /// 移除重复标题 - 对应原项目 menu_same_title_removed
  void _sameTitleRemoved() {
    setState(() => _showMenu = false);
    unawaited(_readNotifier.reverseRemoveSameTitle());
  }

  /// 图片样式 - 对应原项目 menu_image_style
  void _imageStyle() {
    setState(() => _showMenu = false);
    final imgStyles = [
      Book.imgStyleDefault,
      Book.imgStyleFull,
      Book.imgStyleText,
      Book.imgStyleSingle,
    ];
    final styleNames = [
      'text_default'.getString(context),
      'full_screen'.getString(context),
      'text_wrap'.getString(context),
      'single_page'.getString(context),
    ];
    unawaited(showDialog(
      context: context,
      builder: (ctx) => _buildImageStyleDialog(
        dialogContext: ctx,
        imgStyles: imgStyles,
        styleNames: styleNames,
        onSelect: (index) {
          final book = _readState.book;
          if (book == null) return;
          book.setImageStyle(imgStyles[index]);
          if (imgStyles[index] == Book.imgStyleSingle) {
            // 切换图片样式single后，自动切换为覆盖模式（对应原项目 setPageAnim(0)）
            book.setPageAnim(0);
            ReadBookConfig.durConfig.setCurPageAnim(0);
          }
          unawaited(_readNotifier.loadContentAwait(
            _readState.durChapterIndex,
            upContent: true,
            resetPageOffset: false,
          ));
        },
      ),
    ));
  }

  /// 检查 WebDAV 可用性（对应原项目 upMenu 中 AppWebDav.isOk 检查）
  Future<void> _checkWebDavAvailable() async {
    try {
      final isOk = AppWebDav().isOk;
      if (mounted && _canSyncProgress != isOk) {
        setState(() => _canSyncProgress = isOk);
      }
    } catch (_) {
      if (mounted && _canSyncProgress) {
        setState(() => _canSyncProgress = false);
      }
    }
  }

  /// 目录正则 - 对应原项目 menu_toc_regex
  void _openTocRegexDialog() {
    setState(() => _showMenu = false);
    final book = _readState.book;
    if (book == null) return;
    unawaited(showDialog(
      context: context,
      builder: (_) => TxtTocRuleDialog(tocRegex: book.tocUrl),
    ));
  }

  /// 日志 - 对应原项目 menu_log
  void _showAppLogDialog() {
    setState(() => _showMenu = false);
    unawaited(showDialog(context: context, builder: (_) => const AppLogDialog()));
  }

  /// 帮助 - 对应原项目 menu_help -> showHelp("readMenuHelp")
  void _showReadMenuHelp() {
    setState(() => _showMenu = false);
    // 对应原项目 showHelp("readMenuHelp")
    unawaited(showDialog(
      context: context,
      builder: (ctx) => _buildReadMenuHelpDialog(dialogContext: ctx),
    ));
  }

  /// 启动定时备份任务（对应原项目 ReadBookActivity.startBackupJob Line 1568-1579）
  ///
  /// 原项目逻辑：
  /// - 5分钟延迟后执行
  /// - 上传书籍进度到 WebDAV
  /// - 更新书籍记录
  /// - 自动备份
  void _startBackupJob() {
    _backupTimer?.cancel();
    _backupTimer = Timer(const Duration(minutes: 5), () async {
      final book = _readState.book;
      if (book == null) return;
      try {
        // 对应原项目 AppWebDav.uploadBookProgress(it)
        await AppWebDav.uploadBookProgress(book);
        // 对应原项目 it.update()
        await appDb.bookDao.updateBook(book: book);
        // 对应原项目 Backup.autoBack(this@ReadBookActivity)
        await Backup.autoBack();
      } catch (_) {
        // 备份失败不影响阅读
      }
    });
  }
}
