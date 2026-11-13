library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:io';

import 'package:screen_brightness/screen_brightness.dart'; // ScreenBrightness
import 'package:legava/helpers/image_loader.dart';
import 'package:legava/models/image_provider.dart'; // ImageProviderManager（退出时释放解码位图）
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/book_progress.dart'; // BookProgress
import 'package:legava/view_models/read_manga.dart'; // ReadMangaNotifier, readMangaProvider
import 'package:legava/constants/event_bus.dart'; // EventBus, observeEvent
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/constants/book_type.dart'; // BookType
import 'package:legava/helpers/book/book_extensions.dart'; // isImage, removeType
import 'package:legava/receivers/network_changed_listener.dart'; // NetworkChangedListener
import 'package:legava/helpers/storage/backup.dart'; // Backup
import 'package:legava/utils/network_utils.dart'; // NetworkUtils
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava/ui/widget/text/accent_bg_text_view.dart'; // AccentBgTextView
import 'package:legava/ui/book/read/chapter_web_view_page.dart'; // ChapterWebViewPage
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/color_utils.dart'; // ColorUtils
import 'package:url_launcher/url_launcher.dart'; // url_launcher
import 'package:file_selector/file_selector.dart'; // getSaveLocation
import 'package:legava/helpers/book/book_help.dart'; // BookHelp.saveImage
import 'package:legava/utils/app_toast.dart'; // AppToast
import 'package:legava/utils/http_header_utils.dart'; // refererOf

import 'config/manga_footer_setting_dialog.dart'; // MangaFooterSettingDialog
import 'config/manga_footer_config.dart'; // MangaFooterConfig
import 'config/manga_color_filter_dialog.dart'; // MangaColorFilterDialog
import 'config/manga_color_filter_config.dart'; // MangaColorFilterConfig
import 'config/manga_epaper_dialog.dart'; // MangaEpaperDialog
import '../changesource/change_book_source_dialog.dart'; // ChangeSourceDialog
import '../toc/toc_activity.dart'; // TocScreen
import '../toc/toc_activity_result.dart'; // TocActivityResult

import 'dart:async'; // Timer
import 'dart:convert'; // jsonDecode

part 'read_manga_activity_parts.dart';

/// 漫画阅读界面 - 对应原 Android 项目的 ReadMangaActivity
class ReadMangaActivity extends ConsumerStatefulWidget {
  final String bookUrl;
  final bool inBookshelf;

  const ReadMangaActivity({
    super.key,
    required this.bookUrl,
    this.inBookshelf = true,
  });

  @override
  ConsumerState<ReadMangaActivity> createState() => _ReadMangaActivityState();
}

class _ReadMangaActivityState extends ConsumerState<ReadMangaActivity>
    with WidgetsBindingObserver {
  // 事件订阅者（用于清理）
  final List<void Function()> _unsubscribers = [];

  // 滚动控制器（对应原项目 binding.recyclerView）
  final ScrollController _scrollController = ScrollController();

  // 菜单栏是否可见（对应原项目 binding.mangaMenu.isVisible）
  bool _isMenuVisible = false;

  // 底部信息栏配置（对应原项目 mMangaFooterConfig）
  late MangaFooterConfig _mangaFooterConfig;

  // 是否正在加载更多（对应原项目 loadMoreView.isLoading）
  bool _isLoadingMore = false;

  // 当前页码（用于 seekBar 同步）
  // 改用 ValueNotifier 局部重建信息栏，避免滚动时 setState 重建整个漫画页
  // （对应原项目 upInfoBar 仅更新信息栏文本，不重建整个 Activity）
  final ValueNotifier<int> _currentPageNotifier = ValueNotifier<int>(0);

  // 是否为横向滚动（对应原项目 AppConfig.enableMangaHorizontalScroll）
  bool _isHorizontal = false;

  // 是否禁用缩放（对应原项目 AppConfig.disableMangaScale）
  bool _disableMangaScale = false;

  // 是否禁用点击翻页（对应原项目 AppConfig.disableClickScroll）
  bool _disableClickScroll = false;

  // 是否启用自动翻页（对应原项目 enableAutoScrollPage）
  bool _enableAutoPage = false;

  // 是否启用自动滚动（对应原项目 enableAutoScroll）
  bool _enableAutoScroll = false;

  // 是否禁用横向翻页吸附（对应原项目 AppConfig.disableHorizontalPageSnap）
  bool _disableHorizontalPageSnap = false;

  // 是否禁用翻页动画（对应原项目 AppConfig.disableMangaPageAnim）
  bool _disableMangaPageAnim = false;

  // 是否隐藏漫画标题（对应原项目 AppConfig.hideMangaTitle）
  bool _hideMangaTitle = false;

  // 是否启用电子墨水模式（对应原项目 AppConfig.enableMangaEInk）
  bool _enableMangaEInk = false;

  // 是否启用灰度模式（对应原项目 AppConfig.enableMangaGray）
  bool _enableMangaGray = false;

  // 电子墨水阈值（对应原项目 AppConfig.mangaEInkThreshold，用于 ColorFilter.matrix 计算）
  int _mangaEInkThreshold = 150;

  // 自动翻页定时器（对应原项目 autoPageTimer）
  Timer? _autoPageTimer;

  // 自动滚动定时器（对应原项目 autoScrollTimer）
  Timer? _autoScrollTimer;

  // 音量键翻页事件处理器注册标记
  bool _keyHandlerRegistered = false;

  // 网络状态监听器（对应原项目 networkChangedListener Line 252-254）
  final NetworkChangedListener _networkChangedListener =
      NetworkChangedListener();

  // 是否刚初始化数据（对应原项目 justInitData Line 255）
  bool _justInitData = false;

  /// 保存 ReadMangaNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
  ReadMangaNotifier? _readMangaNotifier;

  @override
  void initState() {
    super.initState();

    // 保存 ReadMangaNotifier 引用，避免在 dispose 中使用 ref（Riverpod 规范）
    _readMangaNotifier = ref.read(readMangaProvider.notifier);

    // 注册生命周期观察者（对应原项目 onResume/onPause）
    WidgetsBinding.instance.addObserver(this);

    // 初始化底部信息栏配置（对应原项目 Line 177-179）
    _loadMangaFooterConfig();

    // 加载配置
    _isHorizontal = AppConfig.instance.enableMangaHorizontalScroll;
    _disableMangaScale = AppConfig.instance.disableMangaScale;
    _disableClickScroll = AppConfig.instance.disableClickScroll;
    _disableHorizontalPageSnap = AppConfig.instance.disableHorizontalPageSnap;
    _disableMangaPageAnim = AppConfig.instance.disableMangaPageAnim;
    _hideMangaTitle = AppConfig.instance.hideMangaTitle;
    _enableMangaEInk = AppConfig.instance.enableMangaEInk;
    _enableMangaGray = AppConfig.instance.enableMangaGray;
    // 初始化电子墨水阈值（对应原项目 AppConfig.mangaEInkThreshold）
    _mangaEInkThreshold = AppConfig.instance.mangaEInkThreshold;

    // 初始化（对应原项目 onPostCreate Line 248-252）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initData());
    });

    // 注册事件监听（对应原项目 ReadManga.register(this) Line 158）
    _registerEventListeners();

    // 监听滚动位置（对应原项目 setPreScrollListener）
    _scrollController.addListener(_onScroll);

    // 注册音量键翻页监听（对应原项目 onKeyDown KEYCODE_VOLUME_UP/DOWN Line 838-851）
    _keyHandlerRegistered = true;
    ServicesBinding.instance.keyboard.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    // 释放本话漫画的解码位图（对应上游 Glide 按 Activity 生命周期回收内存）：
    // 条漫一页解码后 15-20MB，几页就会占满默认 50MB 的图片缓存上限，
    // 把封面/缩略图全部挤出——退出阅读回到详情页就出现「封面不见了」。
    // 这里整体清空，让缓存预算还给详情页；重进阅读页重新解码（有磁盘缓存）。
    ImageProviderManager.clear();

    // 取消生命周期观察者
    WidgetsBinding.instance.removeObserver(this);

    // 取消网络监听（对应原项目 onPause Line 379: networkChangedListener.unRegister()）
    _networkChangedListener.unRegister();

    // 取消事件监听（对应原项目 ReadManga.unregister(this) Line 398）
    for (final unsubscribe in _unsubscribers) {
      unsubscribe();
    }
    _unsubscribers.clear();

    // 取消音量键监听
    if (_keyHandlerRegistered) {
      ServicesBinding.instance.keyboard.removeHandler(_handleKeyEvent);
      _keyHandlerRegistered = false;
    }

    _autoPageTimer?.cancel();
    _autoScrollTimer?.cancel();

    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _currentPageNotifier.dispose();

    // 对应原项目 onDestroy -> ReadManga.unregister(this) -> close()
    // 退出阅读页面时取消所有后台任务(预下载/下载队列/瞬态索引), 防止退出后旧任务
    // 继续运行修改 state, 导致重开同一本漫画时卡死。close 不清空 state(对齐原项目)。
    _readMangaNotifier?.close();

    super.dispose();
  }

  /// 生命周期变化处理（对应原项目 onResume/onPause Line 346-382）
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _onResume();
    } else if (state == AppLifecycleState.paused) {
      _onPause();
    }
  }

  /// 应用回到前台（对应原项目 onResume Line 346-361）
  void _onResume() {
    // 注册网络监听器（对应原项目 Line 348）
    _networkChangedListener.register();
    // 网络变化时同步进度（对应原项目 Line 349-354）
    _networkChangedListener.onNetworkChanged = () async {
      if (AppConfig.instance.syncBookProgressPlus &&
          await NetworkUtils.isAvailable() &&
          !_justInitData &&
          ref.read(readMangaProvider).inBookshelf) {
        unawaited(
          ref
              .read(readMangaProvider.notifier)
              .syncProgress(
                newProgressAction: (progress) {
                  if (mounted) sureNewProgress(progress);
                },
              ),
        );
      }
    };
    // 恢复自动翻页（对应原项目 Line 355-357）
    if (_enableAutoPage) {
      _startAutoPageTimer();
    }
    // 恢复自动滚动（对应原项目 Line 358-360）
    if (_enableAutoScroll) {
      _startAutoScrollTimer();
    }
  }

  /// 应用进入后台（对应原项目 onPause Line 363-382）
  void _onPause() {
    final notifier = ref.read(readMangaProvider.notifier);
    final state = ref.read(readMangaProvider);

    // 保存进度并同步（对应原项目 Line 365-374）
    if (state.inBookshelf) {
      unawaited(notifier.saveProgress());
      if (!kDebugMode) {
        if (AppConfig.instance.syncBookProgressPlus) {
          unawaited(notifier.syncProgress());
        } else {
          unawaited(notifier.uploadProgress());
        }
      }
    }

    // 自动备份（对应原项目 Line 375-377）
    if (!kDebugMode) {
      unawaited(Backup.autoBack());
    }

    // 取消预下载任务（对应原项目 Line 378）
    unawaited(notifier.cancelPreDownloadTask());

    // 取消网络监听（对应原项目 Line 379）
    _networkChangedListener.unRegister();

    // 暂停自动翻页和自动滚动（对应原项目 Line 380-381）
    _autoPageTimer?.cancel();
    _autoScrollTimer?.cancel();

    // 初始化已完成，允许下次 onResume 时网络监听触发同步（对应原项目 justInitData = false Line 380）
    _justInitData = false;
  }

  /// 加载底部信息栏配置（对应原项目 Line 177-179）
  void _loadMangaFooterConfig() {
    final configJson = AppConfig.instance.mangaFooterConfig;
    if (configJson.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(configJson);
        _mangaFooterConfig = MangaFooterConfig.fromJson(data);
      } catch (e) {
        _mangaFooterConfig = MangaFooterConfig();
      }
    } else {
      _mangaFooterConfig = MangaFooterConfig();
    }
  }

  /// 初始化数据（对应原项目 viewModel.initData）
  Future<void> _initData() async {
    // 标记初始化中（对应原项目 justInitData = true Line 251）
    // 在网络监听器中判断，初始化中不再触发同步进度
    _justInitData = true;

    final notifier = ref.read(readMangaProvider.notifier);
    // 先从数据库获取书籍（对应原项目 ReadManga.inBookshelf = inBookshelf）
    final book = await notifier.openBookFromUrl(
      widget.bookUrl,
      inBookshelf: widget.inBookshelf,
    );
    if (book != null && !mounted) return;

    // 如果在书架内，初始化时同步进度（对应原项目 onResume 中 justInitData 判断）
    if (widget.inBookshelf && mounted) {
      await notifier.syncProgress(
        newProgressAction: (progress) {
          if (mounted) sureNewProgress(progress);
        },
      );
    }
  }

  /// 注册事件监听器（对应原项目 Callback 接口）
  void _registerEventListeners() {
    // 监听 showLoading 事件（对应原项目 mCallback?.showLoading() Line 418-422）
    final showLoadingUnsubscribe = observeEvent(EventBus.showLoading, (_) {
      _showLoading();
    });
    _unsubscribers.add(showLoadingUnsubscribe);

    // 监听 upContent 事件（对应原项目 mCallback?.upContent() Line 254-290）
    final upContentUnsubscribe = observeEvent(EventBus.upContent, (_) {
      _upContent();
    });
    _unsubscribers.add(upContentUnsubscribe);

    // 监听底部配置更新事件（对应原项目 observeLiveBus Line 182-188）
    final upMangaConfigUnsubscribe = observeEvent(EventBus.upMangaConfig, (_) {
      _loadMangaFooterConfig();
      if (mounted) setState(() {});
    });
    _unsubscribers.add(upMangaConfigUnsubscribe);
  }

  /// 滚动监听（对应原项目 setPreScrollListener Line 208-226）
  void _onScroll() {
    if (!_scrollController.hasClients) return;

    final state = ref.read(readMangaProvider);
    if (state.currentChapter == null) return;

    // 更新当前页码（对应原项目 ReadManga.durChapterPos = item.index）
    final pages = state.currentChapter!.pages;
    if (pages.isEmpty) return;

    // 计算当前可见页（根据滚动位置估算）
    final scrollOffset = _scrollController.offset;
    final viewportHeight = _scrollController.position.viewportDimension;
    if (viewportHeight <= 0) return;

    // 估算当前页码
    int estimatedPage = 0;
    if (pages.isNotEmpty) {
      // 简单估算：根据滚动比例
      final maxScroll = _scrollController.position.maxScrollExtent;
      if (maxScroll > 0) {
        estimatedPage = ((scrollOffset / maxScroll) * (pages.length - 1))
            .round()
            .clamp(0, pages.length - 1);
      }
    }

    if (estimatedPage != _currentPageNotifier.value) {
      _currentPageNotifier.value = estimatedPage;
    }

    // 检查是否滚动到底部，触发加载更多（对应原项目 loadMoreView）
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      unawaited(_loadMoreIfNeeded());
    }
  }

  /// 加载更多（对应原项目 loadMoreView 点击加载下一章）
  Future<void> _loadMoreIfNeeded() async {
    if (_isLoadingMore) return;

    final state = ref.read(readMangaProvider);
    if (!state.hasNextChapter) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      await ref.read(readMangaProvider.notifier).loadNextChapter();
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readMangaProvider);

    // 全屏沉浸式（对应原项目 upSystemUiVisibility）
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        _isMenuVisible ? SystemUiMode.edgeToEdge : SystemUiMode.immersiveSticky,
      ),
    );

    // 使用 PopScope 拦截返回键（对应原项目 onBackPressedDispatcher / finish() Line 781-802）
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBackPress();
      },
      // 桌面端没有系统返回键：错误页 / 加载卡住时原本无路可退
      //（错误视图盖住了整个页面，连菜单都点不出来），这里补 Esc 退出。
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): () {
            unawaited(_handleBackPress());
          },
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: state.isLoading && state.currentChapter == null
                ? _buildLoadingView(state)
                : state.error != null && state.currentChapter == null
                ? _buildErrorView(state)
                : _buildMangaReader(state),
          ),
        ),
      ),
    );
  }

  /// 处理返回键 / finish（对应原项目 finish() Line 781-802）
  ///
  /// 逻辑：
  /// 1. 如果没有书籍，直接退出
  /// 2. 如果已在书架内，直接退出
  /// 3. 如果不显示加入书架提示，从书架移除并退出
  /// 4. 如果显示加入书架提示，弹出对话框：
  ///    - 确认：移除 notShelf 类型，保存，标记为已在书架，返回 RESULT_OK
  ///    - 取消：从书架移除并退出
  Future<void> _handleBackPress() async {
    final state = ref.read(readMangaProvider);
    final book = state.book;

    // 1. 没有书籍，直接退出（对应原项目 Line 782）
    if (book == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // 2. 已在书架内，直接退出（对应原项目 Line 784-786）
    if (state.inBookshelf) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // 3. 不显示加入书架提示，从书架移除并退出（对应原项目 Line 788-789）
    if (!AppConfig.instance.showAddToShelfAlert) {
      await _removeFromBookshelfAndExit();
      return;
    }

    // 4. 显示加入书架提示对话框（对应原项目 Line 790-801）
    if (!mounted) return;
    await _showAddToShelfDialogImpl(context: context, state: this, book: book);
  }

  /// 加入书架（对应原项目 okButton Line 793-798）
  ///
  /// 移除 notShelf 类型，保存书籍，标记为已在书架
  Future<void> _addToBookshelf() async {
    final notifier = ref.read(readMangaProvider.notifier);
    final state = ref.read(readMangaProvider);
    final book = state.book;
    if (book == null) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // 移除 notShelf 类型（对应原项目 Line 794: book.removeType(BookType.notShelf)）
    book.removeType([BookType.notShelf]);
    // 保存书籍（对应原项目 Line 795: book.save()）
    await book.update();
    // 标记为已在书架（对应原项目 Line 796: ReadManga.inBookshelf = true）
    notifier.setInBookshelf(true);

    // 对应原项目 Line 797: setResult(RESULT_OK)
    if (mounted) Navigator.of(context).pop(true);
  }

  /// 从书架移除并退出（对应原项目 noButton Line 799: viewModel.removeFromBookshelf { super.finish() }）
  Future<void> _removeFromBookshelfAndExit() async {
    final state = ref.read(readMangaProvider);
    final book = state.book;
    if (book != null) {
      try {
        await book.delete();
      } catch (e) {
        AppLog().put('从书架移除失败: $e');
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// 构建加载视图（对应原项目 binding.flLoading）
  Widget _buildLoadingView(ReadMangaState state) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
          const SizedBox(height: 16),
          Text(
            state.book?.name ?? 'is_loading'.getString(context),
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }

  /// 构建错误视图（对应原项目 binding.llRetry）
  Widget _buildErrorView(ReadMangaState state, {String? message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              message ?? AppI18n.tFormat('error_with_arg', [state.error]),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                unawaited(_initData());
              },
              // 对齐原项目 activity_manga.xml:91 tv_retry 文案
              child: Text('reload'.getString(context)),
            ),
            const SizedBox(height: 4),
            // 上游靠 Android 系统返回键退出；桌面端没有，必须给个入口，
            // 否则错误页会把人困住（错误视图覆盖整页，菜单也点不出来）
            TextButton(
              onPressed: () => unawaited(_handleBackPress()),
              child: Text(
                'back'.getString(context),
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建漫画阅读器（对应原项目 initRecyclerView + binding.recyclerView）
  Widget _buildMangaReader(ReadMangaState state) {
    final currentChapter = state.currentChapter;
    final pages = currentChapter?.pages ?? [];

    if (pages.isEmpty) {
      // 章节没有内容时不能一直停在加载视图（它没有退出入口）：
      // 不在加载中就按「章节列表为空」给错误视图，可重试 / 返回
      if (state.isLoading) return _buildLoadingView(state);
      return _buildErrorView(
        state,
        message: 'chapter_list_empty_manga'.getString(context),
      );
    }

    // 计算总项数（页面 + 加载更多/没有更多）
    final totalItemCount = pages.length + 1;

    return Stack(
      children: [
        // 主内容区域（对应原项目 binding.recyclerView）
        GestureDetector(
          onTapDown: (details) {
            _lastTapPosition = details.globalPosition;
          },
          onTap: _onTap,
          child: ListView.builder(
            controller: _scrollController,
            itemCount: totalItemCount,
            itemBuilder: (context, index) {
              if (index >= pages.length) {
                // 加载更多或没有更多
                if (state.hasNextChapter) {
                  return _buildLoadMore(state);
                } else {
                  return _buildNoMore();
                }
              }
              return _buildMangaPage(pages[index], index, pages.length);
            },
          ),
        ),

        // 加载动画覆盖层（对应原项目 binding.flLoading.isVisible）
        if (state.isLoading && currentChapter != null)
          const ColoredBox(
            color: Colors.black54,
            child: Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),

        // 底部信息栏（对应原项目 binding.infobar）
        // ValueListenableBuilder 仅重建信息栏，避免滚动时 setState 重建整个漫画页
        if (!_mangaFooterConfig.hideFooter && currentChapter != null)
          ValueListenableBuilder<int>(
            valueListenable: _currentPageNotifier,
            builder: (context, pageIndex, _) {
              return _buildInfoBar(state, currentChapter, pageIndex);
            },
          ),

        // 菜单栏（对应原项目 binding.mangaMenu）
        _buildMangaMenu(state),
      ],
    );
  }

  /// 构建单个漫画页面（对应原项目 PageViewHolder / ItemBookMangaPageBinding）
  Widget _buildMangaPage(MangaPage page, int index, int totalPages) {
    // 标题页（对应原项目 ReaderLoading / ItemBookMangaEdgeBinding）
    if (page.imageUrl.isEmpty) {
      return _buildTitlePage(page);
    }

    // 图片页面（对应原项目 ItemBookMangaPageBinding）
    return _buildImagePage(page, index, totalPages);
  }

  /// 构建标题页面（对应原项目 PageMoreViewHolder / ItemBookMangaEdgeBinding）
  Widget _buildTitlePage(MangaPage page) {
    return Container(
      height: 96,
      // 对齐原项目 R.color.book_ant_10 (#141414)
      // 这是固定的深色字幕条（配白色文字），不随主题变化，故直接内联
      color: const Color(0xFF141414),
      child: Center(
        child: Text(
          page.chapterName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  /// 构建图片页面（对应原项目 PageViewHolder / ItemBookMangaPageBinding）
  Widget _buildImagePage(MangaPage page, int index, int totalPages) {
    final imageUrl = page.imageUrl;

    // 使用 InteractiveViewer 支持缩放（对应原项目 webtoonFrame 缩放手势）
    Widget imageWidget = RustNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.fitWidth,
      width: double.infinity,
      placeholder: (context, url) => _buildImagePlaceholder(index, totalPages),
      errorWidget: (context, url, error) => _buildImageError(url, error),
      httpHeaders: _getImageHeaders(),
    );

    // 如果不禁用缩放，用 InteractiveViewer 包裹（对应原项目 disableMangaScale）
    if (!_disableMangaScale) {
      imageWidget = InteractiveViewer(
        minScale: 0.5,
        maxScale: 4.0,
        child: imageWidget,
      );
    }

    // 灰度模式（对应原项目 enableMangaGray）
    if (_enableMangaGray) {
      imageWidget = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.299,
          0.587,
          0.114,
          0,
          0,
          0.299,
          0.587,
          0.114,
          0,
          0,
          0.299,
          0.587,
          0.114,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    }

    // 电子墨水模式（对应原项目 enableMangaEInk），高对比度黑白近似二值化
    // 使用阈值进行二值化：factor = 255 / (255 - threshold), offset = -threshold * factor
    // 对应原项目 mAdapter.updateThreshold(value) 中的 ColorMatrix 计算
    if (_enableMangaEInk) {
      final threshold = _mangaEInkThreshold.toDouble();
      // 避免除零：当 threshold = 255 时，所有像素都会变成黑色
      final factor = threshold < 255.0 ? 255.0 / (255.0 - threshold) : 255.0;
      final offset = -threshold * factor;
      imageWidget = ColorFiltered(
        colorFilter: ColorFilter.matrix(<double>[
          factor * 0.299,
          factor * 0.587,
          factor * 0.114,
          0,
          offset,
          factor * 0.299,
          factor * 0.587,
          factor * 0.114,
          0,
          offset,
          factor * 0.299,
          factor * 0.587,
          factor * 0.114,
          0,
          offset,
          0,
          0,
          0,
          1,
          0,
        ]),
        child: imageWidget,
      );
    }

    // 长按保存图片（对应原项目 longTapListener + mangaLongClickSaveImage）
    if (AppConfig.instance.mangaLongClickSaveImage) {
      imageWidget = GestureDetector(
        onLongPress: () => unawaited(_saveMangaImage(imageUrl)),
        child: imageWidget,
      );
    }

    return imageWidget;
  }

  /// 长按保存图片（对应原项目 saveImage Line 284-291 + ViewModel.saveImage）
  ///
  /// 先把图片下载进书籍缓存目录，再让用户选择保存位置并复制过去。
  /// 上游用 SAF 选目录（selectImageDir），桌面端用系统保存对话框。
  Future<void> _saveMangaImage(String imageUrl) async {
    final state = ref.read(readMangaProvider);
    final book = state.book;
    if (book == null) return;

    try {
      // 1. 下载到缓存（对应上游 BookHelp.saveImage）
      if (!await BookHelp.isImageExist(book, imageUrl)) {
        await BookHelp.saveImage(state.bookSource, book, imageUrl);
      }
      final cached = await BookHelp.getImage(book, imageUrl);
      if (!await cached.exists()) {
        throw Exception('图片下载失败');
      }

      // 2. 选择保存位置并复制（对应上游 FileDoc.writeFile）
      final fileName = cached.uri.pathSegments.last;
      final suffix = fileName.contains('.') ? fileName.split('.').last : 'jpg';
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: [
          XTypeGroup(label: suffix.toUpperCase(), extensions: [suffix]),
        ],
      );
      if (location == null) return;
      await cached.copy(location.path);

      if (!mounted) return;
      AppToast.show(context, 'save_success'.getString(context));
    } catch (e) {
      AppLog().put('保存漫画图片出错\n$e');
      if (!mounted) return;
      AppToast.show(context, AppI18n.tFormat('save_image_failed_format', [e]));
    }
  }

  /// 获取图片请求头（对应原项目 BookCover.preloadManga 的 sourceOrigin 处理）
  Map<String, String>? _getImageHeaders() {
    final state = ref.read(readMangaProvider);
    final book = state.book;
    if (book == null) return null;

    // 对应原项目 ReadManga.book?.origin 的 Referer 头
    return {'Referer': refererOf(book.bookUrl)};
  }

  /// 构建图片加载占位符（对应原项目 binding.loading / binding.progress）
  Widget _buildImagePlaceholder(int index, int totalPages) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.6,
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Colors.white54),
            ),
            const SizedBox(height: 8),
            Text(
              '${index + 1}/$totalPages',
              style: const TextStyle(color: Colors.white54, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建图片加载错误视图（对应原项目 binding.retry）
  Widget _buildImageError(String url, dynamic error) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.6,
      color: Colors.black,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.white54, size: 48),
            const SizedBox(height: 8),
            Text(
              'manga_image_load_failed'.getString(context),
              style: const TextStyle(color: Colors.white54),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                // 重试加载（对应原项目 binding.retry.setOnClickListener）
                setState(() {});
              },
              child: Text('retry'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建加载更多视图（对应原项目 LoadMoreView）
  Widget _buildLoadMore(ReadMangaState state) {
    return GestureDetector(
      onTap: _isLoadingMore
          ? null
          : () {
              unawaited(_loadMoreIfNeeded());
            },
      child: Container(
        height: 96,
        color: const Color(0x1A000000), // book_ant_10
        child: Center(
          child: _isLoadingMore
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // 对齐原项目 strings.xml:273 loading 文案
                    Text(
                      'is_loading'.getString(context),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.arrow_downward, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(
                      'click_load_next_chapter'.getString(context),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// 构建没有更多章节视图（对应原项目 loadMoreView.noMore）
  Widget _buildNoMore() {
    return Container(
      height: 48,
      color: const Color(0x1A000000),
      child: Center(
        child: Text(
          'no_more_chapters'.getString(context),
          style: const TextStyle(color: Colors.white54),
        ),
      ),
    );
  }

  /// 构建底部信息栏（对应原项目 binding.infobar）
  Widget _buildInfoBar(
    ReadMangaState state,
    MangaChapter currentChapter,
    int pageIndex,
  ) {
    final pages = currentChapter.pages;
    if (pages.isEmpty) return const SizedBox.shrink();

    // 获取当前页面信息（对应原项目 upInfoBar）
    final currentPageIndex = pageIndex.clamp(0, pages.length - 1);
    final currentPage = pages[currentPageIndex];

    // 如果当前页不是图片页（标题页等），不显示信息栏
    if (currentPage.imageUrl.isEmpty) return const SizedBox.shrink();

    final chapterIndex = state.durChapterIndex;
    final chapterSize = state.simulatedChapterSize;
    final chapterPos = currentPage.index;
    final imageCount = pages.where((p) => p.imageUrl.isNotEmpty).length;
    final chapterName = currentChapter.chapter.title;

    // 构建信息文本（对应原项目 upInfoBar Line 287-344）
    final labelBuilder = StringBuffer();

    if (!_mangaFooterConfig.hideChapterName) {
      labelBuilder.write(chapterName);
      labelBuilder.write(' ');
    }

    if (!_mangaFooterConfig.hidePageNumber) {
      if (!_mangaFooterConfig.hidePageNumberLabel) {
        labelBuilder.write('page_label'.getString(context));
      }
      labelBuilder.write('${chapterPos + 1}/$imageCount ');
    }

    if (!_mangaFooterConfig.hideChapter) {
      if (!_mangaFooterConfig.hideChapterLabel) {
        labelBuilder.write('chapter_label'.getString(context));
      }
      labelBuilder.write('${chapterIndex + 1}/$chapterSize ');
    }

    if (!_mangaFooterConfig.hideProgressRatio) {
      if (!_mangaFooterConfig.hideProgressRatioLabel) {
        labelBuilder.write('progress_label'.getString(context));
      }
      final percent = _calculateProgress(
        chapterIndex,
        chapterSize,
        chapterPos,
        imageCount,
      );
      labelBuilder.write(percent);
    }

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          color: Colors.black.withValues(alpha: 0.5),
          alignment: _mangaFooterConfig.footerOrientation == 1
              ? Alignment.center
              : Alignment.centerLeft,
          child: Text(
            labelBuilder.toString(),
            style: const TextStyle(color: Colors.white70, fontSize: 12),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  /// 计算阅读进度（对应原项目 upInfoBar 中的进度计算 Line 323-339）
  String _calculateProgress(
    int chapterIndex,
    int chapterSize,
    int chapterPos,
    int imageCount,
  ) {
    if (chapterSize == 0 || (imageCount == 0 && chapterIndex == 0)) {
      return '0.0%';
    } else if (imageCount == 0) {
      return '${((chapterIndex + 1.0) / chapterSize * 100).toStringAsFixed(1)}%';
    } else {
      var percent =
          (chapterIndex * 1.0 / chapterSize +
              1.0 / chapterSize * (chapterPos + 1) / imageCount) *
          100;
      if (percent >= 100.0 &&
          (chapterIndex + 1 != chapterSize || chapterPos + 1 != imageCount)) {
        percent = 99.9;
      }
      return '${percent.toStringAsFixed(1)}%';
    }
  }

  /// 构建菜单栏（对应原项目 binding.mangaMenu）
  Widget _buildMangaMenu(ReadMangaState state) {
    final currentChapter = state.currentChapter;
    final totalPages = currentChapter?.pages.length ?? 0;
    final currentPage = state.durChapterPos;

    return AnimatedOpacity(
      opacity: _isMenuVisible ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 300),
      child: IgnorePointer(
        ignoring: !_isMenuVisible,
        child: Stack(
          children: [
            // 顶部工具栏（对应原项目 MangaMenu 顶部 titleBar + title_bar_addition）
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // AppBar 标题栏（对应原项目 TitleBar + toolbar）
                    // toolbar 可点击打开书籍信息（对应原项目 Line 171-173）
                    AppBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      leading: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        // 调用 finish 处理（对应原项目 finish() Line 781-802）
                        onPressed: () => _handleBackPress(),
                      ),
                      title: GestureDetector(
                        onTap: _openBookInfoActivity,
                        child: Text(
                          state.book?.name ?? 'manga_read'.getString(context),
                          style: const TextStyle(color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      actions: [
                        // 换源按钮（对应原项目 R.id.menu_change_source, showAsAction=always）
                        IconButton(
                          icon: const Icon(
                            Icons.swap_horiz,
                            color: Colors.white,
                          ),
                          tooltip: 'change_origin'.getString(context),
                          onPressed: () {
                            _toggleMenu();
                            unawaited(_changeSource());
                          },
                        ),
                        // 刷新按钮（对应原项目 R.id.menu_refresh, showAsAction=always）
                        IconButton(
                          icon: const Icon(Icons.refresh, color: Colors.white),
                          tooltip: 'refresh'.getString(context),
                          onPressed: () {
                            _toggleMenu();
                            unawaited(_refreshContent());
                          },
                        ),
                        // 目录按钮（对应原项目 R.id.menu_catalog, showAsAction=always）
                        IconButton(
                          icon: const Icon(Icons.toc, color: Colors.white),
                          tooltip: 'chapter_list'.getString(context),
                          onPressed: () {
                            _toggleMenu();
                            _openChapterList();
                          },
                        ),
                        // 更多菜单（对应原项目 PopupMenuButton，仅包含 never 项）
                        PopupMenuButton<String>(
                          color: Colors.grey[900],
                          onSelected: (value) {
                            switch (value) {
                              case 'toggle_horizontal':
                                _toggleHorizontalScroll();
                                break;
                              case 'toggle_right_to_left':
                                // 从右往左阅读（对应上游 mangaRightToLeft）
                                setState(() {
                                  AppConfig.instance.mangaRightToLeft =
                                      !AppConfig.instance.mangaRightToLeft;
                                });
                                break;
                              case 'toggle_scale':
                                _toggleMangaScale();
                                break;
                              case 'toggle_long_click_save_image':
                                // 长按保存图片（对应上游 mangaLongClickSaveImage）
                                setState(() {
                                  AppConfig.instance.mangaLongClickSaveImage =
                                      !AppConfig
                                          .instance
                                          .mangaLongClickSaveImage;
                                });
                                break;
                              case 'toggle_click_scroll':
                                _toggleClickScroll();
                                break;
                              case 'pre_manga_number':
                                _showPreMangaNumberDialog();
                                break;
                              case 'toggle_auto_page':
                                _toggleAutoPage();
                                break;
                              case 'toggle_auto_scroll':
                                _toggleAutoScroll();
                                break;
                              case 'manga_auto_page_speed':
                                _showMangaAutoPageSpeedDialog();
                                break;
                              case 'toggle_horizontal_page_snap':
                                _toggleHorizontalPageSnap();
                                break;
                              case 'toggle_manga_page_anim':
                                _toggleMangaPageAnim();
                                break;
                              case 'manga_color_filter':
                                _showMangaColorFilterDialog();
                                break;
                              case 'toggle_hide_manga_title':
                                _toggleHideMangaTitle();
                                break;
                              case 'toggle_epaper_manga':
                                _toggleEpaperManga();
                                break;
                              case 'epaper_manga_setting':
                                _showEpaperMangaSettingDialog();
                                break;
                              case 'toggle_gray_manga':
                                _toggleGrayManga();
                                break;
                              case 'manga_footer_config':
                                _showMangaSettings();
                                break;
                            }
                          },
                          itemBuilder: (context) => [
                            // 预下载数量（对应原项目 menu_pre_manga_number）
                            PopupMenuItem<String>(
                              value: 'pre_manga_number',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.download,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppI18n.tFormat(
                                      'manga_pre_download_pages',
                                      [AppConfig.instance.mangaPreDownloadNum],
                                    ),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 禁用漫画缩放（对应原项目 menu_disable_manga_scale）
                            PopupMenuItem<String>(
                              value: 'toggle_scale',
                              child: Row(
                                children: [
                                  Icon(
                                    _disableMangaScale
                                        ? Icons.zoom_out_map
                                        : Icons.zoom_in,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _disableMangaScale
                                        ? 'enable_manga_scale'.getString(
                                            context,
                                          )
                                        : 'disable_manga_scale'.getString(
                                            context,
                                          ),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 长按保存图片（对应原项目 menu_manga_long_click_save_image）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_long_click_save_image',
                              checked:
                                  AppConfig.instance.mangaLongClickSaveImage,
                              label: 'manga_long_click_save_image'.getString(
                                context,
                              ),
                            ),
                            // 禁用点击翻页（对应原项目 menu_disable_click_scroll）
                            PopupMenuItem<String>(
                              value: 'toggle_click_scroll',
                              child: Row(
                                children: [
                                  Icon(
                                    _disableClickScroll
                                        ? Icons.touch_app
                                        : Icons.do_not_touch,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _disableClickScroll
                                        ? 'enable_click_page'.getString(context)
                                        : 'disable_manga_click_scroll'
                                              .getString(context),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 开启自动翻页（对应原项目 menu_enable_auto_page）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_auto_page',
                              checked: _enableAutoPage,
                              label: 'enable_auto_page_scroll'.getString(
                                context,
                              ),
                            ),
                            // 开启滚动（对应原项目 menu_enable_auto_scroll）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_auto_scroll',
                              checked: _enableAutoScroll,
                              label: 'enable_auto_scroll'.getString(context),
                            ),
                            // 翻页速度（对应原项目 menu_manga_auto_page_speed，仅当自动翻页启用时显示）
                            if (_enableAutoPage)
                              PopupMenuItem<String>(
                                value: 'manga_auto_page_speed',
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.speed,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppI18n.tFormat('manga_auto_page_speed', [
                                        AppConfig.instance.mangaAutoPageSpeed,
                                      ]),
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            // 水平滚动（对应原项目 menu_enable_horizontal_scroll）
                            PopupMenuItem<String>(
                              value: 'toggle_horizontal',
                              child: Row(
                                children: [
                                  Icon(
                                    _isHorizontal
                                        ? Icons.swap_vert
                                        : Icons.swap_horiz,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _isHorizontal
                                        ? 'vertical_scroll'.getString(context)
                                        : 'enable_manga_horizontal_scroll'
                                              .getString(context),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 从右往左阅读（对应上游 menu_right_to_left，仅横向滚动时显示）
                            if (_isHorizontal)
                              AccentCheckedPopupMenuItem<String>(
                                value: 'toggle_right_to_left',
                                checked: AppConfig.instance.mangaRightToLeft,
                                label: 'manga_right_to_left'.getString(context),
                              ),
                            // 禁用水平翻页效果（对应原项目 menu_disable_horizontal_page_snap，仅当水平滚动启用且未禁用翻页动画时显示）
                            if (_isHorizontal && !_disableMangaPageAnim)
                              AccentCheckedPopupMenuItem<String>(
                                value: 'toggle_horizontal_page_snap',
                                checked:
                                    _disableHorizontalPageSnap ||
                                    _disableMangaPageAnim,
                                label: 'disable_horizontal_page_snap'.getString(
                                  context,
                                ),
                              ),
                            // 禁用翻页动画（对应原项目 menu_disable_manga_page_anim）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_manga_page_anim',
                              checked: _disableMangaPageAnim,
                              label: 'disable_manga_page_anim'.getString(
                                context,
                              ),
                            ),
                            // 页脚配置（对应原项目 menu_manga_footer_config）
                            PopupMenuItem<String>(
                              value: 'manga_footer_config',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.settings_display,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'manga_footer_config'.getString(context),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 滤镜（对应原项目 menu_manga_color_filter）
                            PopupMenuItem<String>(
                              value: 'manga_color_filter',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.color_lens,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'manga_color_filter'.getString(context),
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                            // 隐藏漫画列表标题（对应原项目 menu_hide_manga_title）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_hide_manga_title',
                              checked: _hideMangaTitle,
                              label: 'hide_manga_title'.getString(context),
                            ),
                            // 墨水屏（对应原项目 menu_epaper_manga）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_epaper_manga',
                              checked: _enableMangaEInk,
                              label: 'manga_epaper'.getString(context),
                            ),
                            // 墨水屏设置（对应原项目 menu_epaper_manga_setting，仅当墨水屏启用时显示）
                            if (_enableMangaEInk)
                              PopupMenuItem<String>(
                                value: 'epaper_manga_setting',
                                child: Row(
                                  children: [
                                    const Icon(Icons.tune, color: Colors.white),
                                    const SizedBox(width: 8),
                                    Text(
                                      'manga_epaper_stting'.getString(context),
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            // 开启图片灰色（对应原项目 menu_gray_manga）
                            AccentCheckedPopupMenuItem<String>(
                              value: 'toggle_gray_manga',
                              checked: _enableMangaGray,
                              label: 'enable_manga_gray'.getString(context),
                            ),
                          ],
                        ),
                      ],
                    ),
                    // title_bar_addition（对应原项目 view_manga_menu.xml ConstraintLayout Line 25-72）
                    // 章节名 + 章节URL + AccentBgTextView 换源按钮
                    // 仅在 AppConfig.showReadTitleBarAddition 为 true 时显示
                    if (AppConfig.instance.showReadTitleBarAddition &&
                        currentChapter != null)
                      Container(
                        color: _getBottomBackgroundColor(),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            // 章节名和URL（对应原项目 tv_chapter_name + tv_chapter_url）
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: () => _openChapterUrl(
                                      currentChapter.chapter.url,
                                      currentChapter.chapter.title,
                                    ),
                                    onLongPress: _showOpenMethodDialog,
                                    child: Text(
                                      currentChapter.chapter.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => _openChapterUrl(
                                      currentChapter.chapter.url,
                                      currentChapter.chapter.title,
                                    ),
                                    onLongPress: _showOpenMethodDialog,
                                    child: Text(
                                      currentChapter.chapter.url,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // AccentBgTextView 换源按钮（对应原项目 tv_source_action Line 56-70）
                            // 显示书源名称，点击触发换源
                            AccentBgTextView(
                              text:
                                  state.bookSource?.bookSourceName ??
                                  'book_source'.getString(context),
                              radius: 2,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              style: const TextStyle(fontSize: 12),
                              onTap: () {
                                _toggleMenu();
                                unawaited(_changeSource());
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // 底部菜单（对应原项目 view_manga_menu.xml bottom_menu Line 85-129）
            // 上一章 TextView + SeekBar(layout_height=25dp) + 下一章 TextView
            if (currentChapter != null && totalPages > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: _getBottomBackgroundColor(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        // 上一章（对应原项目 tv_pre）
                        GestureDetector(
                          onTap: state.hasPrevChapter ? _prevChapter : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Text(
                              'previous_chapter'.getString(context),
                              style: TextStyle(
                                color: ColorUtils.getPrimaryTextColor(
                                  ColorUtils.isColorLight(
                                    _getBottomBackgroundColor(),
                                  ),
                                ),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                        // SeekBar（对应原项目 seek_read_page, layout_height=25dp, layout_weight=1）
                        Expanded(
                          child: SizedBox(
                            height: 25,
                            child: Slider(
                              value: currentPage.toDouble().clamp(
                                0,
                                (totalPages - 1).toDouble(),
                              ),
                              max: totalPages > 1
                                  ? (totalPages - 1).toDouble()
                                  : 1,
                              divisions: totalPages > 1 ? totalPages - 1 : 1,
                              label: totalPages > 0
                                  ? '${currentPage + 1}/$totalPages'
                                  : '',
                              onChanged: totalPages > 0
                                  ? (value) {
                                      _skipToPage(value.toInt());
                                    }
                                  : null,
                            ),
                          ),
                        ),
                        // 下一章（对应原项目 tv_next）
                        GestureDetector(
                          onTap: state.hasNextChapter ? _nextChapter : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            child: Text(
                              'next_chapter'.getString(context),
                              style: TextStyle(
                                color: ColorUtils.getPrimaryTextColor(
                                  ColorUtils.isColorLight(
                                    _getBottomBackgroundColor(),
                                  ),
                                ),
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 点击手势处理（对应原项目 webtoonFrame onTouchMiddle/onNextPage/onPrevPage）
  void _onTap() {
    if (_disableClickScroll) return;

    final state = ref.read(readMangaProvider);
    if (state.isLoading) return;

    final tapPosition = _lastTapPosition;
    if (tapPosition == null) {
      _toggleMenu();
      return;
    }

    // 使用屏幕宽度判断左/中/右区域（对应原项目 webtoonFrame 的区域划分）
    final screenWidth = MediaQuery.of(context).size.width;
    final x = tapPosition.dx;
    final thirdWidth = screenWidth / 3;

    if (x < thirdWidth) {
      // 点击左侧1/3 - 上一页（对应原项目 webtoonFrame.onPrevPage）
      _prevPage();
    } else if (x > thirdWidth * 2) {
      // 点击右侧1/3 - 下一页（对应原项目 webtoonFrame.onNextPage）
      _nextPage();
    } else {
      // 点击中间1/3 - 显示/隐藏菜单（对应原项目 webtoonFrame.onTouchMiddle）
      _toggleMenu();
    }
  }

  // 记录最后点击位置（用于判断左/中/右区域）
  Offset? _lastTapPosition;

  /// 切换菜单显示（对应原项目 binding.mangaMenu.runMenuIn/runMenuOut）
  void _toggleMenu() {
    setState(() {
      _isMenuVisible = !_isMenuVisible;
    });
    // 对应原项目 upSystemUiVisibility
    if (_isMenuVisible) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    } else {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    }
  }

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    final isNight = AppConfig.instance.isNightTheme;
    if (isNight) {
      return Color(AppConfig.instance.colorBottomBackgroundNight);
    } else {
      return Color(AppConfig.instance.colorBottomBackground);
    }
  }

  /// 打开书籍信息页面（对应原项目 titleBar.toolbar.setOnClickListener Line 171-173）
  Future<void> _openBookInfoActivity() async {
    final book = ref.read(readMangaProvider).book;
    if (book == null) return;
    if (!mounted) return;
    await Navigator.pushNamed(
      context,
      '/book/${Uri.encodeComponent(book.bookUrl)}',
    );
  }

  /// 打开章节URL（对应原项目 chapterViewClickListener Line 174-188）
  Future<void> _openChapterUrl(String url, String title) async {
    if (url.isEmpty) return;
    if (AppConfig.instance.readUrlInBrowser) {
      // 在浏览器中打开（对应原项目 Line 176: context.openUrl）
      final uri = Uri.parse(_substringBefore(url, ',{'));
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        AppLog().put('ReadMangaActivity: 无法打开URL: $url');
      }
    } else {
      // 在应用内 WebView 中打开（对应原项目 Line 178-186: context.startActivity<WebViewActivity>）
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChapterWebViewPage(url: url, title: title),
        ),
      );
    }
  }

  /// 长按章节名/URL 弹出打开方式选择（对应原项目 chapterViewLongClickListener Line 189-200）
  Future<void> _showOpenMethodDialog() =>
      _showOpenMethodDialogImpl(context: context, state: this);

  /// String 扩展：对齐原项目 String.substringBefore
  String _substringBefore(String str, String separator) {
    final index = str.indexOf(separator);
    return index == -1 ? str : str.substring(0, index);
  }

  /// 上一页（对应原项目 scrollToPrev Line 737-739）
  void _prevPage() {
    if (!_scrollController.hasClients) return;

    final state = ref.read(readMangaProvider);
    final currentChapter = state.currentChapter;
    if (currentChapter == null) return;

    final pages = currentChapter.pages;
    if (pages.isEmpty) return;

    // 如果当前在第一页，加载上一章（对应原项目 ReadManga.moveToPrevChapter）
    if (state.durChapterPos <= 0) {
      if (state.hasPrevChapter) {
        unawaited(_prevChapter());
      }
      return;
    }

    // 滚动到上一页（对应原项目 scrollPageTo(-1)）
    final viewportHeight = _scrollController.position.viewportDimension;
    final targetOffset = (_scrollController.offset - viewportHeight).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (_disableMangaPageAnim) {
      _scrollController.jumpTo(targetOffset);
    } else {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// 下一页（对应原项目 scrollToNext Line 733-735）
  void _nextPage() {
    if (!_scrollController.hasClients) return;

    final state = ref.read(readMangaProvider);
    final currentChapter = state.currentChapter;
    if (currentChapter == null) return;

    final pages = currentChapter.pages;
    if (pages.isEmpty) return;

    // 如果当前在最后一页，加载下一章（对应原项目 ReadManga.moveToNextChapter）
    if (state.durChapterPos >= pages.length - 1) {
      if (state.hasNextChapter) {
        unawaited(_nextChapter());
      }
      return;
    }

    // 滚动到下一页（对应原项目 scrollPageTo(1)）
    final viewportHeight = _scrollController.position.viewportDimension;
    final targetOffset = (_scrollController.offset + viewportHeight).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (_disableMangaPageAnim) {
      _scrollController.jumpTo(targetOffset);
    } else {
      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  /// 跳转到指定页（对应原项目 skipToPage Line 813-836）
  void _skipToPage(int index) {
    final notifier = ref.read(readMangaProvider.notifier);
    notifier.skipToPage(index);
  }

  /// 上一章（对应原项目 ReadManga.moveToPrevChapter）
  Future<void> _prevChapter() async {
    final notifier = ref.read(readMangaProvider.notifier);
    await notifier.loadPrevChapter();
  }

  /// 下一章（对应原项目 ReadManga.moveToNextChapter）
  Future<void> _nextChapter() async {
    final notifier = ref.read(readMangaProvider.notifier);
    await notifier.loadNextChapter();
  }

  /// 刷新当前章节内容（对应原项目 menu_refresh Line 486-490）
  Future<void> _refreshContent() async {
    _toggleMenu();
    final notifier = ref.read(readMangaProvider.notifier);
    await notifier.loadContent(ref.read(readMangaProvider).durChapterIndex);
  }

  /// 切换横向/竖向滚动（对应原项目 menu_enable_horizontal_scroll Line 545-551）
  void _toggleHorizontalScroll() {
    setState(() {
      _isHorizontal = !_isHorizontal;
    });
    AppConfig.instance.enableMangaHorizontalScroll = _isHorizontal;
  }

  /// 切换缩放（对应原项目 menu_disable_manga_scale Line 504-508）
  void _toggleMangaScale() {
    setState(() {
      _disableMangaScale = !_disableMangaScale;
    });
    AppConfig.instance.disableMangaScale = _disableMangaScale;
  }

  /// 切换点击翻页（对应原项目 menu_disable_click_scroll Line 510-514）
  void _toggleClickScroll() {
    setState(() {
      _disableClickScroll = !_disableClickScroll;
    });
    AppConfig.instance.disableClickScroll = _disableClickScroll;
  }

  /// 显示预下载数量对话框（对应原项目 menu_pre_manga_number Line 496-498）
  void _showPreMangaNumberDialog() =>
      _showPreMangaNumberDialogImpl(context: context, state: this);

  /// 切换自动翻页（对应原项目 menu_enable_auto_page Line 516-525）
  void _toggleAutoPage() {
    setState(() {
      _enableAutoPage = !_enableAutoPage;
      // 自动翻页和自动滚动互斥
      if (_enableAutoPage) {
        _enableAutoScroll = false;
        _autoScrollTimer?.cancel();
        _startAutoPageTimer();
      } else {
        _autoPageTimer?.cancel();
      }
    });
  }

  /// 切换自动滚动（对应原项目 menu_enable_auto_scroll Line 558-571）
  void _toggleAutoScroll() {
    setState(() {
      _enableAutoScroll = !_enableAutoScroll;
      // 自动滚动和自动翻页互斥
      if (_enableAutoScroll) {
        _enableAutoPage = false;
        _autoPageTimer?.cancel();
        _startAutoScrollTimer();
      } else {
        _autoScrollTimer?.cancel();
      }
    });
  }

  /// 启动自动翻页定时器（对应原项目 autoPageTimer）
  void _startAutoPageTimer() {
    _autoPageTimer?.cancel();
    _autoPageTimer = Timer.periodic(
      Duration(seconds: AppConfig.instance.mangaAutoPageSpeed),
      (_) => _nextPage(),
    );
  }

  /// 自动滚动的节拍间隔
  static const int _autoScrollTickMs = 50;

  /// 启动自动滚动（对齐原项目 ScrollTimer）
  ///
  /// 原项目**并非定时器**，而是链式平滑滚动：
  /// `isEnabled` → `startScroll()` → `scrollBy(distance)`
  /// → `smoothScrollBy(10000, 10000, linear, ceil(16/speed*10000)ms)`
  /// → 滚动停下时 `onScrollStateChanged(IDLE)` 再次触发，如此循环。
  ///
  /// 速率 = 10000px / (16/speed × 10000)ms = **speed / 16 (px/ms)**，
  /// 其中 speed 即 [AppConfig.mangaAutoPageSpeed]。
  ///
  /// 此处用 Timer 驱动等价的短段：每 [_autoScrollTickMs] 以 `animateTo`
  /// 平滑推进对应像素（而非 `jumpTo` 瞬时跳变），既保持相同速率，
  /// 又得到与原项目一致的连续平滑观感。
  ///
  /// 曾用 `jumpTo` 逐段跳变：速率虽同为 speed/16，但每 50ms 跳约 9px
  /// 在视觉上是"一跳一跳"，不如原项目平滑。
  /// 另：原实现写死 `2px / 50ms`（0.04 px/ms），与该设置脱钩，
  /// 默认速度 3 时应为 0.1875 px/ms，实际慢约 4.7 倍，且调速**完全无效**。
  void _startAutoScrollTimer() {
    _autoScrollTimer?.cancel();

    final speed = AppConfig.instance.mangaAutoPageSpeed;
    if (speed <= 0) return; // 速度为 0 则不滚动

    final pixelsPerTick = (speed / 16.0) * _autoScrollTickMs;
    _autoScrollTimer = Timer.periodic(
      const Duration(milliseconds: _autoScrollTickMs),
      (_) {
        if (!_scrollController.hasClients) return;
        final position = _scrollController.position;
        // 对齐原项目 scrollBy 的 `canScroll(1)` 检查：已到底则停止
        if (position.pixels >= position.maxScrollExtent - 0.5) return;
        _scrollController.animateTo(
          (position.pixels + pixelsPerTick).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
          duration: const Duration(milliseconds: _autoScrollTickMs),
          curve: Curves.linear,
        );
      },
    );
  }

  /// 显示自动翻页速度对话框（对应原项目 menu_manga_auto_page_speed Line 527-539）
  void _showMangaAutoPageSpeedDialog() =>
      _showMangaAutoPageSpeedDialogImpl(context: context, state: this);

  /// 切换横向翻页吸附（对应原项目 menu_disable_horizontal_page_snap Line 592-600）
  void _toggleHorizontalPageSnap() {
    setState(() {
      _disableHorizontalPageSnap = !_disableHorizontalPageSnap;
    });
    AppConfig.instance.disableHorizontalPageSnap = _disableHorizontalPageSnap;
    // 横向翻页吸附通过切换 ListView 的 ScrollPhysics 控制
    // 启用吸附时使用 PageScrollPhysics，禁用时使用 ClampingScrollPhysics
  }

  /// 切换翻页动画（对应原项目 menu_disable_manga_page_anim Line 602-613）
  void _toggleMangaPageAnim() {
    setState(() {
      _disableMangaPageAnim = !_disableMangaPageAnim;
      // 禁用翻页动画时，自动禁用横向翻页吸附
      if (_disableMangaPageAnim) {
        _disableHorizontalPageSnap = true;
      }
    });
    AppConfig.instance.disableMangaPageAnim = _disableMangaPageAnim;
  }

  /// 显示颜色滤镜对话框（对应原项目 menu_manga_color_filter Line 553-556）
  void _showMangaColorFilterDialog() =>
      _showMangaColorFilterDialogImpl(context: context, state: this);

  /// 切换隐藏漫画标题（对应原项目 menu_hide_manga_title Line 573-577）
  void _toggleHideMangaTitle() {
    setState(() {
      _hideMangaTitle = !_hideMangaTitle;
    });
    AppConfig.instance.hideMangaTitle = _hideMangaTitle;
    // 重新加载内容以应用标题隐藏
    unawaited(
      ref
          .read(readMangaProvider.notifier)
          .loadContent(ref.read(readMangaProvider).durChapterIndex),
    );
  }

  /// 切换电子墨水模式（对应原项目 menu_epaper_manga Line 579-586）
  void _toggleEpaperManga() {
    setState(() {
      _enableMangaEInk = !_enableMangaEInk;
      // 电子墨水模式和灰度模式互斥
      if (_enableMangaEInk) {
        _enableMangaGray = false;
        AppConfig.instance.enableMangaGray = false;
      }
    });
    AppConfig.instance.enableMangaEInk = _enableMangaEInk;
  }

  /// 显示电子墨水设置对话框（对应原项目 menu_epaper_manga_setting Line 588-590）
  void _showEpaperMangaSettingDialog() =>
      _showEpaperMangaSettingDialogImpl(context: context, state: this);

  /// 切换灰度模式（对应原项目 menu_gray_manga Line 615-622）
  void _toggleGrayManga() {
    setState(() {
      _enableMangaGray = !_enableMangaGray;
      // 灰度模式和电子墨水模式互斥
      if (_enableMangaGray) {
        _enableMangaEInk = false;
        AppConfig.instance.enableMangaEInk = false;
      }
    });
    AppConfig.instance.enableMangaGray = _enableMangaGray;
  }

  /// 打开目录页面（对应原项目 menu_catalog）
  void _openChapterList() {
    final book = ref.read(readMangaProvider).book;
    if (book == null) return;

    unawaited(
      Navigator.push<TocActivityResult>(
        context,
        MaterialPageRoute(builder: (_) => TocScreen(bookUrl: book.bookUrl)),
      ).then((result) {
        if (result != null && mounted) {
          // 跳转到选中的章节（对应原项目 ReadManga.moveToChapter）
          final notifier = ref.read(readMangaProvider.notifier);
          unawaited(notifier.jumpToChapter(result.index));
        }
      }),
    );
  }

  /// 显示漫画设置对话框（对应原项目 Line 45-47, 540-543）
  void _showMangaSettings() =>
      _showMangaSettingsImpl(context: context, state: this);

  /// 换源（对应原项目 Line 53）
  Future<void> _changeSource() =>
      _changeSourceImpl(context: context, state: this);

  /// 显示加载动画（对应原项目 showLoading Line 418-422）
  void _showLoading() {
    // ReadMangaNotifier 的 isLoading 状态会自动更新 UI
  }

  /// 更新内容（对应原项目 upContent Line 254-290）
  void _upContent() {
    // ReadMangaNotifier 的状态变化会自动更新 UI
    // 滚动到当前位置（对应原项目 mLayoutManager.scrollToPositionWithOffset(pos, 0)）
    if (_scrollController.hasClients) {
      // 延迟一帧以确保列表已构建
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients && mounted) {
          // 简单滚动到顶部（对应原项目 scrollToPositionWithOffset(pos, 0)）
          _scrollController.jumpTo(0);
        }
      });
    }
  }

  // ==================== 音量键翻页（对应原项目 ReadMangaActivity.onKeyDown Line 838-851） ====================

  /// 处理键盘事件（对应原项目 ReadMangaActivity.onKeyDown Line 838-851）
  ///
  /// 音量键上翻页，音量键下翻页
  bool _handleKeyEvent(KeyEvent event) {
    // 只处理 KeyDownEvent
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

    // 菜单可见时不处理音量键翻页
    if (_isMenuVisible) return false;

    // 音量键上 - 上一页（对应原项目 KEYCODE_VOLUME_UP Line 840-843）
    if (event.logicalKey == LogicalKeyboardKey.audioVolumeUp) {
      if (AppConfig.instance.volumeKeyPage) {
        _prevPage();
        return true;
      }
    }

    // 音量键下 - 下一页（对应原项目 KEYCODE_VOLUME_DOWN Line 845-848）
    if (event.logicalKey == LogicalKeyboardKey.audioVolumeDown) {
      if (AppConfig.instance.volumeKeyPage) {
        _nextPage();
        return true;
      }
    }

    // PageUp / 左箭头 - 上一页
    if (event.logicalKey == LogicalKeyboardKey.pageUp ||
        event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _prevPage();
      return true;
    }

    // PageDown / 右箭头 / 空格 - 下一页
    if (event.logicalKey == LogicalKeyboardKey.pageDown ||
        event.logicalKey == LogicalKeyboardKey.arrowRight ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _nextPage();
      return true;
    }

    return false;
  }

  // ==================== 窗口亮度调节（对应原项目 ReadMangaActivity.updateWindowBrightness Line 804-811） ====================

  /// 更新窗口亮度（对应原项目 ReadMangaActivity.updateWindowBrightness Line 804-811）
  ///
  /// 根据阅读配置调节窗口亮度
  /// [brightness] 亮度值 0-255
  Future<void> updateWindowBrightness(int brightness) async {
    // 桌面平台不支持 ScreenBrightness
    if (Platform.isWindows || Platform.isMacOS) return;
    try {
      final normalizedBrightness = brightness.toDouble() / 255.0;
      final clampedBrightness = normalizedBrightness.clamp(0.0, 1.0);
      await ScreenBrightness().setApplicationScreenBrightness(
        clampedBrightness,
      );
    } catch (e) {
      // 忽略亮度设置错误（某些平台可能不支持）
    }
  }

  /// 重置窗口亮度为系统默认（对应原项目退出阅读器时恢复亮度）
  Future<void> resetWindowBrightness() async {
    // 桌面平台不支持 ScreenBrightness
    if (Platform.isWindows || Platform.isMacOS) return;
    try {
      await ScreenBrightness().resetApplicationScreenBrightness();
    } catch (e) {
      // 忽略亮度重置错误
    }
  }

  // ==================== 云端进度同步弹窗（对应原项目 ReadMangaActivity.sureNewProgress Line 407-416） ====================

  /// 云端进度同步弹窗（对应原项目 ReadMangaActivity.sureNewProgress Line 407-416）
  ///
  /// WebDAV 进度冲突时弹出确认对话框，用户选择是否使用服务器进度
  void sureNewProgress(BookProgress progress) =>
      _sureNewProgressImpl(context: context, state: this, progress: progress);

  /// 供分片文件在回调中触发重建（避免在 part 中直接调用受保护的 setState）
  void _requestRebuild() {
    if (mounted) setState(() {});
  }

  /// 实时更新电子墨水阈值并重绘（对应原项目 Callback.updateEepaper Line 853-855）
  void _setMangaEInkThreshold(int value) {
    setState(() {
      _mangaEInkThreshold = value;
    });
  }
}
