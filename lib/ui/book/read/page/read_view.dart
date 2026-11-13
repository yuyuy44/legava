import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_line_range.dart'; // LineHighlightRange
import 'package:legava/helpers/highlight/highlight_action_trigger.dart'; // HighlightActionTrigger
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/helpers/read/pull_bookmark.dart'; // 下拉书签手势判定
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/config/read_tip_config.dart'; // ReadTipConfig
import 'package:legava/helpers/ui/display_safety.dart'; // DisplaySafety（顶部占位与排版同源）
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/view_models/read_aloud.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

import 'auto_pager.dart';
import 'delegate/cover_page_delegate.dart';
import 'delegate/no_anim_page_delegate.dart';
import 'delegate/page_delegate.dart';
import 'delegate/scroll_page_delegate.dart';
import 'delegate/simulation_page_delegate.dart';
import 'delegate/slide_page_delegate.dart';

import 'package:legava/view_models/read/page/entities/column/text_column.dart'; // ✅ 新增 - TextColumn
// ✅ 新增 - 获取 visibleHeight
// DataSource
import 'package:legava/view_models/read/page/entities/page_direction.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart'; // TextPage
import 'package:legava/view_models/read/page/entities/text_pos.dart'; // ✅ 新增 - TextPos

//import 'package:characters/characters.dart'; // ✅ 新增 - Unicode 字符处理
import 'package:legava/view_models/read/page/entities/text_line.dart';

import 'page_view.dart' as legado_page;

import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

import 'read_book_view_data_source.dart';
import 'read_view_state_interface.dart';

/// CallBack 接口 - 对应原项目的 ReadView.CallBack
abstract class ReadViewCallBack {
  /// 显示操作菜单
  void showActionMenu();

  /// 添加书签
  void addBookmark();

  /// 改变替换规则状态
  void changeReplaceRuleState();

  /// 打开章节列表
  void openChapterList();

  /// 打开搜索活动
  void openSearchActivity(String? keyword);

  /// 确认新进度
  void sureNewProgress(dynamic progress);

  /// 显示文本操作菜单
  /// [selectionRect] 选区在阅读视图中的位置
  void showTextActionMenu(Rect selectionRect);

  /// 点中了正文里的手动标注（对应原项目 CallBack.onHighlightClick）
  void onManualHighlightTap(BookHighlight highlight);

  /// 点中了正文里的**规则**高亮（对应原项目 CallBack.onHighlightRuleClick）
  ///
  /// [ruleId] 命中的高亮规则 id。弹出「编辑/停用/规则管理」操作。
  void onHighlightRuleTap(int ruleId);

  /// 下拉切换书签（对应原项目 CallBack.toggleBookmark）
  ///
  /// 语义是**切换**：当前页已有书签则删除，没有则添加。
  void toggleBookmark();

  /// 更新系统 UI 可见性
  void upSystemUiVisibility();

  /// 屏幕关闭定时器启动
  void screenOffTimerStart();

  /// 停止自动翻页（对应原项目 ReadView.kt Line 750）
  void autoPageStop();

  /// 显示正文编辑对话框（对应原项目 ReadView 点击动作 8）
  void Function()? get showContentEditDialog;

  /// 图片长按回调（对应原项目 ReadBookActivity.onImageLongPress）
  void onImageLongPress(double x, double y, String src);

  // ========== ReadBookNotifier 相关方法 ==========

  /// 是否有前一章（对应原项目 ReadBook.hasPrevChapter）
  bool hasPrevChapter();

  /// 是否有后一章（对应原项目 ReadBook.hasNextChapter）
  bool hasNextChapter();

  /// 移动到下一章（对应原项目 ReadBook.moveToNextChapter）
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  });

  /// 移动到前一章（对应原项目 ReadBook.moveToPrevChapter）
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  });

  /// 获取消息（加载状态/错误信息）
  String? get msg;

  // ========== 页面访问相关方法 ==========

  /// 获取上一页（对应原项目 ReadView.prevPage）
  legado_page.PageViewState? get prevPage;

  /// 获取当前页（对应原项目 ReadView.curPage）
  legado_page.PageViewState? get curPage;

  /// 获取下一页（对应原项目 ReadView.nextPage）
  legado_page.PageViewState? get nextPage;

  /// 重新加载章节内容（对应原项目 ReadBook.loadContentAwait）
  void loadContent(
    int chapterIndex, {
    required bool upContent,
    required bool resetPageOffset,
    bool forceReload = false,
  });

  /// 获取当前章节索引
  int get durChapterIndex;
}

/// 阅读视图 - 对应原 Android 项目的 ReadView.kt
///
/// 这是阅读器的核心视图，整合了 PageView、PageDelegate、AutoPager 等组件
///
/// ## 已实现模块 ✅
/// - TextPageFactory（页面工厂）
/// - PageDelegate（翻页代理）- 支持 5 种动画类型
/// - AutoPager（自动翻页）
/// - ReadBookConfig（阅读配置）- pageAnimation
/// - ChapterProvider（章节提供者）- visibleHeight
/// - ReadViewCallBack 扩展接口 - hasPrevChapter/hasNextChapter/moveToNext/moveToPrev/msg
/// - onChapterLoadComplete/onChapterLoadError - 章节加载回调
///
/// ## 待实现功能 🔄
/// - ReadBookNotifier 数据集成 - prevChapter/nextChapter getter（需要外部提供数据）
/// - ContentTextView 文本选择模块 - 核心逻辑已完成
/// - PageViewState.cancelSelect() - 取消文本选择方法
class ReadView extends ConsumerStatefulWidget {
  final ReadViewCallBack callBack;

  /// 自动翻页控制器就绪回调（供 ReadBookActivity 启动/停止自动翻页）
  final void Function(AutoPager autoPager)? onAutoPagerReady;

  const ReadView({super.key, required this.callBack, this.onAutoPagerReady});

  @override
  ConsumerState<ReadView> createState() => _ReadViewState();
}

class _ReadViewState extends ConsumerState<ReadView>
    with TickerProviderStateMixin
    implements ReadViewStateInterface {
  late ReadBookViewDataSource _readBookDataSource;
  bool _pageFactoryReady = false;
  // 页面工厂
  @override
  late TextPageFactory pageFactory;

  // 翻页代理
  PageDelegate? _pageDelegate;

  // 自动翻页
  late AutoPager autoPager;
  bool get isAutoPage => autoPager.isRunning;

  // 页面视图
  final GlobalKey<legado_page.PageViewState> curPageKey = GlobalKey();

  // 页面视图 getter（对应原项目 Line 32-34）
  // 架构差异：原项目 Android 使用 3 个 PageView 实例（prevPage, curPage, nextPage）进行预渲染，
  // 翻页时直接显示已渲染好的页面以提升流畅度。
  // Flutter 架构：仅使用 1 个 PageView（curPage）渲染当前页，prevPage/nextPage 的 TextPage 数据
  // 由 pageFactory 提供，翻页动画中由 PageDelegate.onDraw 直接绘制到 Canvas（无需 PageView widget）。
  // 因此 prevPage/nextPage 的 PageViewState 返回 null 是架构差异而非简化实现。
  // prevPage/nextPage 的 TextPage 数据通过 pageFactory.prevPage / pageFactory.nextPage 获取，
  // 用于：invalidateTextPage() 失效缓存、PageDelegate 翻页动画绘制。
  @override
  legado_page.PageViewState? get prevPage => null;

  @override
  legado_page.PageViewState? get curPage => curPageKey.currentState;

  @override
  legado_page.PageViewState? get nextPage => null;

  legado_page.PageView get curPageWidget => legado_page.PageView(
    key: curPageKey,
    isMainView: true,
    isScroll: isScroll,
    onSelectedStartChanged: _onSelectedStartChanged,
    onSelectedEndChanged: _onSelectedEndChanged,
    onImageLongPress: _onImageLongPress,
  );

  // 触摸相关
  @override
  double startX = 0;
  @override
  double startY = 0;
  @override
  double lastX = 0;
  @override
  double lastY = 0;
  @override
  double touchX = 0;
  @override
  double touchY = 0;

  bool pressDown = false;
  bool isMove = false;
  @override
  bool isAbortAnim = false;

  // 长按相关
  bool longPressed = false;
  Timer? _longPressTimer;
  static const int _longPressTimeout = 600; // ms（对应原项目 longPressTimeout = 600L）

  // 文本选择相关（对应原项目 ReadView Line 67-68）
  bool isTextSelected = false;
  bool pressOnTextSelected = false;
  TextPos initialTextPos =
      TextPos(); // 对应原项目 Line 68: val initialTextPos = TextPos()

  // 选择指针位置（对应原项目 cursorLeft/cursorRight ImageView）
  Offset? selectionStartHandlePos;
  Offset? selectionEndHandlePos;
  double? selectionTopPos;
  bool _draggingStartHandle = false;
  bool _draggingEndHandle = false;
  bool reverseStartCursor = false;
  bool reverseEndCursor = false;
  static const double _handleSize = 24.0;

  /// 查找单词边界（对应原项目 Line 348-359: boundary.setText...boundary.next()）
  ///
  /// 使用 characters 包模拟 Java 的 BreakIterator.getWordInstance()
  (int start, int end) _findWordBoundary(String text, int position) {
    if (text.isEmpty || position < 0 || position >= text.length) {
      return (position, position + 1);
    }

    final runes = text.runes.toList();
    if (position >= runes.length) {
      return (position, position);
    }

    final charAtPos = String.fromCharCode(runes[position]);

    if (_isCJKChar(charAtPos)) {
      return (position, position + 1);
    }

    if (_isWordCharacter(charAtPos)) {
      var start = position;
      while (start > 0) {
        final prevChar = String.fromCharCode(runes[start - 1]);
        if (!_isWordCharacter(prevChar) || _isCJKChar(prevChar)) break;
        start--;
      }
      var end = position + 1;
      while (end < runes.length) {
        final nextChar = String.fromCharCode(runes[end]);
        if (!_isWordCharacter(nextChar) || _isCJKChar(nextChar)) break;
        end++;
      }
      return (start, end);
    }

    return (position, position + 1);
  }

  bool _isCJKChar(String char) {
    if (char.isEmpty) return false;
    final codeUnit = char.codeUnitAt(0);
    return (codeUnit >= 0x4E00 && codeUnit <= 0x9FFF) ||
        (codeUnit >= 0x3400 && codeUnit <= 0x4DBF) ||
        (codeUnit >= 0x20000 && codeUnit <= 0x2A6DF) ||
        (codeUnit >= 0x2A700 && codeUnit <= 0x2B73F) ||
        (codeUnit >= 0xF900 && codeUnit <= 0xFAFF) ||
        (codeUnit >= 0x2F800 && codeUnit <= 0x2FA1F) ||
        (codeUnit >= 0x3000 && codeUnit <= 0x303F) ||
        (codeUnit >= 0xFF00 && codeUnit <= 0xFFEF) ||
        (codeUnit >= 0x3040 && codeUnit <= 0x309F) ||
        (codeUnit >= 0x30A0 && codeUnit <= 0x30FF) ||
        (codeUnit >= 0xAC00 && codeUnit <= 0xD7AF);
  }

  bool _isWordCharacter(String char) {
    if (char.isEmpty) return false;

    final codeUnit = char.codeUnitAt(0);

    if ((codeUnit >= 65 && codeUnit <= 90) ||
        (codeUnit >= 97 && codeUnit <= 122)) {
      return true;
    }

    if (codeUnit >= 48 && codeUnit <= 57) {
      return true;
    }

    if (codeUnit == 0x5F) {
      return true;
    }

    return false;
  }

  /// 默认滑动距离阈值
  ///
  /// 取值 18（等价 Flutter kTouchSlop），此处有意不用更小的 8：
  /// 用于解决 Windows 鼠标抖动导致的误判翻页。
  static const int _defaultTouchSlop = 18;

  // 滑动距离阈值
  //
  // 对齐原项目 ReadView.upPageSlopSquare()：
  //   pageSlopSquare = if (pageTouchSlop == 0) slopSquare else pageTouchSlop
  // 即 0 表示沿用默认阈值，否则使用用户设定值。
  // 此前本 getter 恒为默认值，完全没读 AppConfig.pageTouchSlop，
  // 导致「滑动翻页阈值」设置项形同虚设。
  @override
  int get slopSquare {
    final custom = AppConfig.instance.pageTouchSlop;
    return custom > 0 ? custom : _defaultTouchSlop;
  }

  // 滑动距离阈值平方 - 对应原项目 ReadView.pageSlopSquare2
  // 用于 deltaX² + deltaY² > slopSquare2 的比较
  @override
  int get slopSquare2 => slopSquare * slopSquare;

  // 九宫格点击区域
  Rect tlRect = Rect.zero;
  Rect tcRect = Rect.zero;
  Rect trRect = Rect.zero;
  Rect mlRect = Rect.zero;
  Rect mcRect = Rect.zero;
  Rect mrRect = Rect.zero;
  Rect blRect = Rect.zero;
  Rect bcRect = Rect.zero;
  Rect brRect = Rect.zero;

  // 是否滚动模式
  @override
  bool isScroll = false;

  // ========== 页面布局信息（供 PageDelegate 渲染全页使用）==========
  // 对应原项目 PageView.screenshot() 截取完整 PageView（含 header/footer），
  // Flutter 中 PageDelegate 需手动绘制全页，故需这些布局参数。
  double _pageStatusBarHeight = 0.0;
  double _pageNavBarHeight = 0.0;
  double _pageHeaderHeight = 0.0;
  double _pageFooterHeight = 0.0;
  int _pageContentHeight = 0;

  @override
  double get pageStatusBarHeight => _pageStatusBarHeight;

  @override
  double get pageNavBarHeight => _pageNavBarHeight;

  @override
  double get pageHeaderHeight => _pageHeaderHeight;

  @override
  double get pageFooterHeight => _pageFooterHeight;

  @override
  double get pageContentOffsetY => _pageStatusBarHeight + _pageHeaderHeight;

  @override
  int get pageContentHeight => _pageContentHeight;

  @override
  int get pageBattery => curPage?.battery ?? 100;

  @override
  // 翻页动画手绘页眉/页脚时用同一个 TextScaler，避免与真实 Widget 字号不一致
  TextScaler get textScaler => MediaQuery.textScalerOf(context);

  @override
  void initState() {
    super.initState();
    autoPager = AutoPager(this);
    autoPager.setVsync(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onAutoPagerReady?.call(autoPager);
    });
  }

  void _ensurePageFactory() {
    if (_pageFactoryReady) return;
    _readBookDataSource = ReadBookViewDataSource(ref, upContent);
    pageFactory = TextPageFactory(_readBookDataSource);
    _pageFactoryReady = true;
    upPageAnim();

    // 首次进入时主动同步一次内容。
    //
    // 原因：内容刷新原先只依赖 ref.listen 的「状态变化」事件。若打开的是近期读过的
    // 书，curTextChapter 在 ReadView 挂载前就已就绪，不会产生 previous→next 的
    // 变化，listen 不触发，PageView 会一直停留在 initState 创建的空 TextPage，
    // 表现为进入阅读页始终显示「数据加载中...」，只有翻页（durPageIndex 变化）后才
    // 显示正文；退出再进入又会复发。
    //
    // 延到首帧后执行：此处位于 LayoutBuilder.builder 内，curPageWidget 尚未入树，
    // curPageKey.currentState 仍为 null，同步调用 setContent 无效。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        upContent();
      }
    });
  }

  /// 更新翻页动画（对应原项目 Line 522-558）
  @override
  void upPageAnim() {
    // 从 ReadBookConfig.durConfig 读取动画类型（与 UI 保存路径一致）
    final pageAnim = ReadBookConfig.durConfig.curPageAnim();
    final wasScroll = isScroll;
    isScroll = pageAnim == 3;

    // 对应原项目：滚动翻页时禁用双页模式
    // 必须直接调用 upLayout()，因为 upViewSize() 在尺寸不变时不会触发 upLayout()
    // 切换翻页动画模式时 isScrollMode 变化，需要重新计算 doublePage
    final oldDoublePage = ChapterProvider.doublePage;
    ChapterProvider.upLayout();
    final doublePageChanged = oldDoublePage != ChapterProvider.doublePage;

    // 创建对应的 Delegate
    // 0=覆盖 1=滑动 2=仿真 3=滚动 4=无动画
    if (pageAnim == 0) {
      _pageDelegate = CoverPageDelegate(this);
    } else if (pageAnim == 1) {
      _pageDelegate = SlidePageDelegate(this);
    } else if (pageAnim == 2) {
      _pageDelegate = SimulationPageDelegate(this);
    } else if (pageAnim == 3) {
      _pageDelegate = ScrollPageDelegate(this);
    } else {
      _pageDelegate = NoAnimPageDelegate(this);
    }

    if (wasScroll != isScroll) {
      // 滚动/横向切换后必须重新同步一次当前页并清掉页内偏移。
      // ContentTextView.didUpdateWidget 也会做兜底，但这里主动触发可以保证
      // 即使外层没有因为 isScroll 重建，旧 pageOffset 也不会把正文移出裁剪区。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageFactoryReady) {
          upContent(resetPageOffset: true);
        }
      });
    }

    // 双页模式变化时需要重新加载内容（对应原项目 loadContentAwait + upContent）
    // 因为 doublePage 变化会影响页面排版，需要重新构建 TextChapter
    // 对齐原项目：doublePage 变化时先清除 TextChapter 缓存，再强制重新加载
    if (doublePageChanged) {
      // 清除 TextChapter 缓存，强制重新排版
      ref.read(readBookProvider.notifier).clearTextChapter();
      widget.callBack.loadContent(
        widget.callBack.durChapterIndex,
        upContent: true,
        resetPageOffset: false,
        forceReload: true,
      );
    }
  }

  /// 设置九宫格区域（对应原项目 Line 130-140）
  ///
  /// [n] 为左右边缘点击阈值，对齐上游 upPageTouchClick()。
  void _setRect9x(double width, double height) {
    final n = AppConfig.instance.pageTouchClick.toDouble();
    tlRect = Rect.fromLTRB(n, 0, width * 0.33, height * 0.33);
    tcRect = Rect.fromLTWH(width * 0.33, 0, width * 0.33, height * 0.33);
    trRect = Rect.fromLTRB(width * 0.36, 0, width - n, height * 0.33);
    mlRect = Rect.fromLTRB(n, height * 0.33, width * 0.33, height * 0.66);
    mcRect = Rect.fromLTWH(
      width * 0.33,
      height * 0.33,
      width * 0.33,
      height * 0.33,
    );
    mrRect = Rect.fromLTRB(
      width * 0.66,
      height * 0.33,
      width - n,
      height * 0.66,
    );
    blRect = Rect.fromLTRB(n, height * 0.66, width * 0.33, height);
    bcRect = Rect.fromLTWH(
      width * 0.33,
      height * 0.66,
      width * 0.33,
      height * 0.34,
    );
    brRect = Rect.fromLTRB(width * 0.66, height * 0.66, width - n, height);
  }

  // ========== ReadViewStateInterface 实现 ==========

  @override
  int get visibleHeight {
    // 对应原项目 ChapterProvider.visibleHeight
    return ChapterProvider.visibleHeight;
  }

  @override
  void post(VoidCallback callback) {
    // 对应原项目 readView.post { ... }
    // 使用 WidgetsBinding 在下一帧执行
    WidgetsBinding.instance.addPostFrameCallback((_) {
      callback();
    });
  }

  @override
  void showSnackBar(String message) {
    // 对应原项目 PageDelegate.snackBar.setText(...).show()
    // 使用 ScaffoldMessenger 显示 Snackbar
    final scaffoldContext = context;
    if (scaffoldContext.mounted) {
      ScaffoldMessenger.of(scaffoldContext).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
    }
  }

  /// TickerProvider 实现（用于动画控制）
  @override
  TickerProvider get vsync => this;

  /// 保存开始位置（对应原项目 Line 285-296）
  @override
  void setStartPoint(double x, double y, {bool invalidate = true}) {
    startX = x;
    startY = y;
    lastX = x;
    lastY = y;
    touchX = x;
    touchY = y;

    if (invalidate) {
      setState(() {});
    }
  }

  /// 保存当前位置（对应原项目 Line 301-312）
  @override
  void setTouchPoint(double x, double y, {bool invalidate = true}) {
    lastX = touchX;
    lastY = touchY;
    touchX = x;
    touchY = y;

    if (invalidate) {
      setState(() {});
    }

    _pageDelegate?.onScroll();

    final offset = touchY - lastY;
    touchY -= (offset - offset.toInt());
  }

  /// 翻页（对应原项目 Line 505-517）
  @override
  bool fillPage(PageDirection direction) {
    if (direction == PageDirection.none) {
      // 方向为无时不执行翻页（对应原项目 mDirection==NONE 时不翻页）
      return false;
    } else if (direction == PageDirection.prev) {
      // 跨章节时先同步显示 prevPage，避免动画移交瞬间显示旧页面
      // moveToPrevChapter 是异步的，.then 回调才更新 curPageWidget，
      // 若不先同步，移交瞬间 curPageWidget 仍显示旧页面（当前章第一页）导致抖动
      if (pageFactory.dataSource.pageIndex <= 0) {
        curPageKey.currentState?.setContent(
          pageFactory.prevPage,
          resetPageOffset: false,
        );
      }
      final moved = pageFactory.moveToPrev(upContent: true);
      // 滚动模式下自动翻页/E-Ink 不走 ContentTextView.scroll，换页后同样要
      // 清掉页内偏移，否则新页可能整体落在裁剪区外。
      if (moved && isScroll) {
        curPageKey.currentState?.contentTextViewState?.resetPageOffset();
      }
      return moved;
    } else {
      // 跨章节时先同步显示 nextPage，避免动画移交瞬间显示旧页面
      // moveToNextChapter 是异步的，.then 回调才更新 curPageWidget，
      // 若不先同步，移交瞬间 curPageWidget 仍显示旧页面（当前章最后一页）导致抖动
      final currentChapter = pageFactory.dataSource.currentChapter;
      final isChapterEnd =
          currentChapter == null ||
          currentChapter.isLastIndex(pageFactory.dataSource.pageIndex);
      if (isChapterEnd) {
        curPageKey.currentState?.setContent(
          pageFactory.nextPage,
          resetPageOffset: false,
        );
      }
      final moved = pageFactory.moveToNext(upContent: true);
      if (moved && isScroll) {
        curPageKey.currentState?.contentTextViewState?.resetPageOffset();
      }
      return moved;
    }
  }

  /// 更新内容（对应原项目 ReadView.upContent Line 565-587）
  @override
  void upContent({int relativePosition = 0, bool resetPageOffset = true}) {
    // 更新当前页面内容
    curPageKey.currentState?.setContent(
      pageFactory.curPage,
      resetPageOffset: resetPageOffset,
    );

    widget.callBack.screenOffTimerStart();
  }

  /// 刷新视图（对应原项目的 invalidate）
  @override
  void invalidate() {
    setState(() {});
  }

  /// 更新状态栏（对应原项目 ReadView.upStatusBar Line 276-280）
  ///
  /// 原项目 Android 调用 curPage/prevPage/nextPage 的 upStatusBar() 批量更新 3 个页面。
  /// Flutter 没有 3 个页面实例，通过 setState 自动重建。
  void upStatusBar() {
    setState(() {});
  }

  /// 更新样式（对应原项目 ReadView.upStyle Line 605-610）
  ///
  /// 原项目调用 ChapterProvider.upStyle() 后批量更新 3 个页面。
  /// Flutter 中 ChapterProvider.upStyle() 更新静态配置，setState 触发重建。
  void upStyle() {
    // 同步 textScaleFactor（对应原项目 spToPx() 中的 fontScale 补偿）
    ChapterProvider.textScaleFactor = MediaQuery.textScalerOf(context)
        .scale(1.0);
    ChapterProvider.upStyle();
    setState(() {});
  }

  /// 更新背景（对应原项目 ReadView.upBg Line 615-620）
  ///
  /// 原项目调用 ReadBookConfig.upBg(width, height) 后批量更新 3 个页面。
  /// Flutter 中通过 setState 自动重建。
  void upBg() {
    setState(() {});
  }

  /// 更新背景透明度（对应原项目 ReadView.upBgAlpha Line 625-629）
  ///
  /// 原项目批量更新 3 个页面的背景透明度。Flutter 中通过 setState 自动重建。
  void upBgAlpha() {
    setState(() {});
  }

  /// 更新时间信息（对应原项目 ReadView.upTime Line 634-638）
  ///
  /// 原项目批量更新 3 个页面的时间显示。Flutter 中通过 setState 自动重建。
  @override
  void upTime() {
    setState(() {});
  }

  /// 更新电量信息（对应原项目 ReadView.upBattery Line 643-647）
  ///
  /// 原项目批量更新 3 个页面的电量显示。Flutter 中通过 setState 自动重建。
  @override
  void upBattery(int battery) {
    curPage?.battery = battery;
    setState(() {});
  }

  /// 从选择位置开始朗读（对应原项目 ReadView.aloudStartSelect Line 652-665）
  Future<void> aloudStartSelect() async {
    final selectStartPos = curPage?.selectStartPos;
    if (selectStartPos == null) return;

    var pagePos = selectStartPos.relativePagePos;
    final line = selectStartPos.lineIndex;
    final column = selectStartPos.columnIndex;

    // 对应原项目 Line 657-662: 翻页直到到达选择起始页
    // ReadBook.moveToNextPage() 同章翻页返回 true，跨章返回 false 后调用 moveToNextChapterAwait
    final notifier = ref.read(readBookProvider.notifier);
    while (pagePos > 0) {
      if (!notifier.moveToNextPage()) {
        // 跨章节翻页（对应原项目 ReadBook.moveToNextChapterAwait(false)）
        await notifier.nextPage();
      }
      pagePos--;
    }

    // 对应原项目 Line 663: val startPos = curPage.textPage.getPosByLineColumn(line, column)
    final startPos = curPage?.textPage.getPosByLineColumn(line, column) ?? 0;
    // 对应原项目 Line 664: ReadBook.readAloud(startPos = startPos)
    // Flutter 的 ReadAloudNotifier.start 通过 paragraphIndex 传递字符起始位置
    unawaited(
      ref
          .read(readAloudProvider.notifier)
          .start(
            chapterIndex: widget.callBack.durChapterIndex,
            paragraphIndex: startPos,
          ),
    );
  }

  /// 获取朗读位置（对应原项目 ReadView.getReadAloudPos Line 678-680）
  legado_page.Pair<int, dynamic>? getReadAloudPos() {
    return curPage?.getReadAloudPos();
  }

  /// 失效文本页面（对应原项目 ReadView.invalidateTextPage Line 682-692）
  @override
  void invalidateTextPage() {
    // 对应原项目 Line 683-685: 未启用 optimizeRender 时直接返回
    if (!AppConfig.instance.optimizeRender) {
      return;
    }
    // 对应原项目 Line 686-692: prevPage/curPage/nextPage/nextPlusPage 的 invalidateAll()
    // Flutter 架构差异：prevPage/nextPage 不是 PageView widget 而是直接通过 pageFactory 获取 TextPage 数据
    // 在翻页动画中由 PageDelegate.onDraw 直接绘制，因此同样需要失效其 CanvasRecorder 缓存
    pageFactory.prevPage.invalidateAll();
    curPage?.textPage.invalidateAll();
    pageFactory.nextPage.invalidateAll();
  }

  /// 显示"没有上一页/下一页"提示（对应原项目 PageDelegate.snackBar）
  /// [isNext] true=没有下一页, false=没有上一页
  @override
  void showNoPageTip(bool isNext) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isNext
              ? 'no_next_page'.getString(context)
              : 'no_prev_page'.getString(context),
        ),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.only(bottom: 100, left: 20, right: 20),
      ),
    );
  }

  /// 停止自动翻页（对应原项目 ReadView.callBack.autoPageStop）
  /// 在 PageDelegate.hasNext 返回 false 时调用
  @override
  void autoPageStop() {
    widget.callBack.autoPageStop();
  }

  /// 关闭"没有上一页/下一页"提示（对应原项目 PageDelegate.dismissSnackBar）
  @override
  void dismissNoPageTip() {
    ScaffoldMessenger.of(context).clearSnackBars();
  }

  /// 滚动动画开始（对应原项目 ReadView.onScrollAnimStart Line 694-696）
  @override
  void onScrollAnimStart() {
    autoPager.pause();
  }

  /// 滚动动画结束（对应原项目 ReadView.onScrollAnimStop Line 698-700）
  @override
  void onScrollAnimStop() {
    autoPager.resume();
  }

  /// 默认动画速度（对应原项目 ReadView.defaultAnimationSpeed）
  @override
  int get defaultAnimationSpeed => 300;

  /// 获取当前可见页面（对应原项目 ReadView.getCurVisiblePage）
  @override
  TextPage getCurVisiblePage() {
    return curPage?.getCurVisiblePage() ?? TextPage();
  }

  /// 当前书籍（对应原项目 ReadBook.book）
  @override
  Book? get book => ref.read(readBookProvider).book;

  /// 下拉书签的当前状态
  PullBookmarkGestureState _pullState = PullBookmarkGestureState.none;

  /// 下拉时页面跟随下移的偏移
  double _pullOffset = 0;

  /// 下拉书签候选（对应原项目 pullBookmarkCandidate）
  ///
  /// 按下时确定：开关开 && 未点击已选文本 && 非自动翻页 && (非滚动 || 章节顶部)。
  /// 候选激活期间，纵向主导的 move 优先判定为下拉、不交给翻页 delegate ——
  /// 否则纵向移动会被翻页 delegate 的 `distance = deltaX² + deltaY²` 判定误判
  /// 成翻页（方向只看 x 符号），用户看到的就是「下拉却翻了页」。
  bool _pullBookmarkCandidate = false;

  void _resetPull() {
    _pullState = PullBookmarkGestureState.none;
    _pullOffset = 0;
    _pullBookmarkCandidate = false;
    if (mounted) setState(() {});
  }

  /// 判定当前位移是否构成下拉书签手势
  ///
  /// 关闭开关时一律返回 none；滚动模式只在**章节顶部**才允许（与上游文案
  /// 一致：滚动模式下拉会与滚动本身冲突）。
  PullBookmarkGestureState _classifyPull(Offset position) {
    if (!AppConfig.instance.pullToToggleBookmark) {
      return PullBookmarkGestureState.none;
    }
    if (isScroll && !_atChapterTop) {
      return PullBookmarkGestureState.none;
    }
    final deltaX = position.dx - startX;
    final deltaY = position.dy - startY;
    return classifyPullBookmarkGesture(
      deltaX: deltaX,
      deltaY: deltaY,
      touchSlop: slopSquare.toDouble(),
      triggerDistance: resolvePullBookmarkDistance(
        AppConfig.instance.pullBookmarkDistance.toDouble(),
        slopSquare.toDouble(),
      ),
    );
  }

  /// 是否位于章节顶部（滚动模式下用于限定下拉生效范围）
  bool get _atChapterTop {
    final page = curPage?.getCurVisiblePage();
    if (page == null) return false;
    return page.index <= 0;
  }

  /// 命中测试：返回触点下的手动标注，没有则返回 null
  ///
  /// 用只读的 [PageViewState.textPosAt]，**不碰选择状态**：
  /// - 早期版本用 selectStartMove，它会把 textPos 与 selectEnd 比较；无选区时
  ///   selectEnd 是 (-1,-1)，任何有效位置都大于它，于是 selectStartMoveIndex
  ///   永不执行 —— 单击始终解析不出位置（拖选能用，是因为长按已设好 selectEnd）
  /// - 也就不需要 cancelSelect，不会残留选区
  ///
  /// 行号属于**当前可见页**（滚动模式下不一定等于 textPage），所以取
  /// getCurVisiblePage 而不是 textPage。
  BookHighlight? _manualHighlightAt(double x, double y) {
    final page = curPage;
    if (page == null) return null;
    final found = page.textPosAt(x, y);
    if (found == null) {
      // 点击落在边距/行间空隙等无文本列处是正常输入（翻页点击区），
      // 与 _highlightRuleIdAt 一致：静默返回，不当失败打日志。
      return null;
    }
    final pos = found.pos;
    // 用触点所在页取行，不能用 getCurVisiblePage：lineIndex 是页内序号
    final line = found.page.getLine(pos.lineIndex);
    return line.manualHighlightAt(pos.columnIndex);
  }

  /// 点中的**规则**高亮所属的规则 id（没有命中返回 null）
  ///
  /// 对应原项目 ContentTextView 命中后回调
  /// `onHighlightRuleClick(ruleId, x, y)`：点正文里自动高亮的文字，
  /// 直接弹出「编辑/停用/规则管理」。手动标注的 ruleId 是固定负值
  /// （见 ChapterProvider），这里只认 >= 0 的。
  int? _highlightRuleIdAt(double x, double y) {
    final page = curPage;
    if (page == null) return null;
    final found = page.textPosAt(x, y);
    if (found == null) return null;
    final pos = found.pos;
    final line = found.page.getLine(pos.lineIndex);
    return LineHighlightRange.ruleIdAtColumn(
      line.highlightRanges,
      pos.columnIndex,
    );
  }

  // ==================== 高亮唤起方式（对应原项目 ContentTextView.click/longPress） ====================

  /// 上一次单击用于高亮双识别的信息（对应原项目 highlightTapTarget/highlightTapPage）
  ///
  /// 以「页面对象 + 类型 + 起点 + 终点」描述上次点中的高亮；双击判定要求
  /// 两次点中的是同一条，且间隔在系统双击超时内、位移在 slop 内。
  Object? _lastHighlightTapKey;
  DateTime? _lastHighlightTapTime;
  double _lastHighlightTapX = 0;
  double _lastHighlightTapY = 0;

  /// 处理高亮点按（含唤起方式判定与双击识别）
  ///
  /// 返回 true 表示本次手势已被高亮消费（调用方不应再走翻页/单击菜单）。
  ///
  /// - 唤起方式 off：不消费；
  /// - click：单击即消费；
  /// - longPress：单击不消费（交给长按），非单击入口直接消费；
  /// - doubleTap：需「同一条高亮 + 双击」才消费，首次点击只记录并消费
  ///   （避免首击把书翻过去，对应原项目 return true 的注释）。
  bool _handleHighlightTap(double x, double y) {
    final trigger = HighlightActionTrigger.fromValue(
      AppConfig.instance.highlightActionTrigger,
    );
    if (trigger == HighlightActionTrigger.off) return false;

    final manual = _manualHighlightAt(x, y);
    final ruleId = manual == null ? _highlightRuleIdAt(x, y) : null;

    // 单击方式：直接消费
    if (trigger == HighlightActionTrigger.click) {
      if (manual != null) {
        widget.callBack.onManualHighlightTap(manual);
        return true;
      }
      if (ruleId != null) {
        widget.callBack.onHighlightRuleTap(ruleId);
        return true;
      }
      return false;
    }

    // 长按方式：本方法只在长按分支被调用（单击不消费）
    if (trigger == HighlightActionTrigger.longPress) {
      if (manual != null) {
        widget.callBack.onManualHighlightTap(manual);
        return true;
      }
      if (ruleId != null) {
        widget.callBack.onHighlightRuleTap(ruleId);
        return true;
      }
      return false;
    }

    // 双击方式：命中高亮才进入双击判定；未命中不消费（单击照常翻页）
    if (manual == null && ruleId == null) return false;
    final key = Object.hash(manual?.time ?? -ruleId!, x.toInt(), y.toInt());
    final now = DateTime.now();
    final dt = _lastHighlightTapTime == null
        ? Duration.zero
        : now.difference(_lastHighlightTapTime!);
    final inSlop = _withinSlop(x, y, _lastHighlightTapX, _lastHighlightTapY);
    final isDoubleTap =
        _lastHighlightTapKey == key &&
        dt.inMilliseconds <= _doubleTapTimeout.inMilliseconds &&
        inSlop;
    _lastHighlightTapKey = key;
    _lastHighlightTapTime = now;
    _lastHighlightTapX = x;
    _lastHighlightTapY = y;
    if (!isDoubleTap) {
      // 首击消费掉，防止 300ms 内的第二次点击被判成翻页手势
      return true;
    }
    if (manual != null) {
      widget.callBack.onManualHighlightTap(manual);
    } else if (ruleId != null) {
      widget.callBack.onHighlightRuleTap(ruleId);
    }
    return true;
  }

  /// 双击判定超时（对应原项目 ViewConfiguration.getDoubleTapTimeout()）
  static const Duration _doubleTapTimeout = Duration(milliseconds: 300);

  /// 双击位移阈值（对应原项目 highlightDoubleTapSlop，约 8dp 量级）
  static const double _doubleTapSlop = 24;

  /// 位移是否在双击阈值内
  static bool _withinSlop(double x1, double y1, double x2, double y2) {
    final dx = x1 - x2;
    final dy = y1 - y2;
    return dx * dx + dy * dy <= _doubleTapSlop * _doubleTapSlop;
  }

  /// 单击处理（对应原项目 Line 391-430）
  void _onSingleTapUp() {
    if (isAbortAnim) return;
    final offset = Offset(startX, startY);
    final appConfig = AppConfig.instance;

    if (mcRect.contains(offset)) {
      _click(appConfig.clickActionMC);
    } else if (tlRect.contains(offset)) {
      _click(appConfig.clickActionTL);
    } else if (tcRect.contains(offset)) {
      _click(appConfig.clickActionTC);
    } else if (trRect.contains(offset)) {
      _click(appConfig.clickActionTR);
    } else if (mlRect.contains(offset)) {
      _click(appConfig.clickActionML);
    } else if (mrRect.contains(offset)) {
      _click(appConfig.clickActionMR);
    } else if (blRect.contains(offset)) {
      _click(appConfig.clickActionBL);
    } else if (bcRect.contains(offset)) {
      _click(appConfig.clickActionBC);
    } else if (brRect.contains(offset)) {
      _click(appConfig.clickActionBR);
    }
  }

  /// 点击动作（对应原项目 Line 435-466）
  void _click(int action) {
    switch (action) {
      case 0: // 显示菜单
        widget.callBack.showActionMenu();
        break;
      case 1: // 下一页
        _pageDelegate?.nextPageByAnim(defaultAnimationSpeed);
        break;
      case 2: // 上一页
        _pageDelegate?.prevPageByAnim(defaultAnimationSpeed);
        break;
      case 3: // 下一章
        widget.callBack.moveToNextChapter(
          upContent: true,
          upContentInPlace: false,
        );
        break;
      case 4: // 上一章
        widget.callBack.moveToPrevChapter(
          upContent: true,
          upContentInPlace: false,
        );
        break;
      case 5: // 上一朗读段落
        unawaited(ref.read(readAloudProvider.notifier).prevParagraph());
        break;
      case 6: // 下一朗读段落
        unawaited(ref.read(readAloudProvider.notifier).nextParagraph());
        break;
      case 7: // 添加书签
        widget.callBack.addBookmark();
        break;
      case 8: // 正文编辑
        widget.callBack.showContentEditDialog?.call();
        break;
      case 9: // 替换切换
        widget.callBack.changeReplaceRuleState();
        break;
      case 10: // 打开章节列表
        widget.callBack.openChapterList();
        break;
      case 11: // 搜索
        widget.callBack.openSearchActivity(null);
        break;
      case 12: // 替换规则
        widget.callBack.changeReplaceRuleState();
        break;
      case 13: // 朗读暂停/恢复
        unawaited(ref.read(readAloudProvider.notifier).toggle());
        break;
      default:
        break;
    }
  }

  /// 长按处理（对应原项目 Line 317-386）
  void _onLongPress() {
    try {
      // 唤起方式为「长按」时，长按高亮直接弹操作（对应原项目 longPress 里
      // trigger == longPress 时优先 notifyHighlightClick）
      if (_handleHighlightTap(startX, startY)) return;
      // 对应原项目：startY 为 ReadView 级全屏坐标，longPress 内部会减去 headerHeight
      curPage?.longPress(startX, startY, (textPos) {
        setState(() {
          isTextSelected = true;
          pressOnTextSelected = true;
        });

        // 对应原项目 Line 322: initialTextPos.upData(textPos)
        initialTextPos.updateFrom(textPos);

        // 对应原项目 Line 323-324: val startPos = textPos.copy(), val endPos = textPos.copy()
        final startPos = TextPos(
          relativePagePos: textPos.relativePagePos,
          lineIndex: textPos.lineIndex,
          columnIndex: textPos.columnIndex,
        );
        final endPos = TextPos(
          relativePagePos: textPos.relativePagePos,
          lineIndex: textPos.lineIndex,
          columnIndex: textPos.columnIndex,
        );

        // 对应原项目 Line 325: val page = curPage.relativePage(textPos.relativePagePos)
        // relativePagePos: 0=当前页, 1=下一页, 2=下下页
        legado_page.PageViewState? targetPage;
        if (textPos.relativePagePos == 0) {
          targetPage = curPage;
        } else if (textPos.relativePagePos == 1) {
          targetPage = nextPage;
        } else {
          return;
        }

        final page = targetPage?.textPage;
        if (page == null) {
          return;
        }

        // 长按选择整段（对应上游 AppConfig.longPressSelectParagraph）：
        // 找到按下行所在段落的起止行，直接选中整段，不再走单词边界
        if (AppConfig.instance.longPressSelectParagraph) {
          var first = textPos.lineIndex;
          while (first > 0 && !page.textLines[first - 1].isParagraphEnd) {
            first--;
          }
          var last = textPos.lineIndex;
          while (last < page.textLines.length - 1 &&
              !page.textLines[last].isParagraphEnd) {
            last++;
          }
          // 跳过段内空行（对应上游 selectableParagraphRange）
          while (first <= last && page.textLines[first].columns.isEmpty) {
            first++;
          }
          while (last >= first && page.textLines[last].columns.isEmpty) {
            last--;
          }
          if (first <= last) {
            startPos.lineIndex = first;
            startPos.columnIndex = _firstParagraphColumn(page.textLines[first]);
            endPos.lineIndex = last;
            endPos.columnIndex = page.textLines[last].columns.length - 1;
            curPage?.selectStartMoveIndex(startPos);
            curPage?.selectEndMoveIndex(endPos);
          }
          return;
        }

        // 对应原项目 Line 326-347: 构建段落文本
        final lines = <String>[];
        var cIndex = textPos.columnIndex;
        var lineStart = textPos.lineIndex;
        var lineEnd = textPos.lineIndex;

        // 向前遍历行（Line 330-339）
        for (var index = textPos.lineIndex - 1; index >= 0; index--) {
          if (index >= page.textLines.length) break;
          final textLine = page.textLines[index];
          if (textLine.isParagraphEnd) {
            break;
          } else {
            lines.insert(0, textLine.text);
            lineStart -= 1;
            cIndex += textLine.charSize;
          }
        }

        // 向后遍历行（Line 340-347）
        for (
          var index = textPos.lineIndex;
          index < page.textLines.length;
          index++
        ) {
          final textLine = page.textLines[index];
          lines.add(textLine.text);
          lineEnd += 1;
          if (textLine.isParagraphEnd) {
            break;
          }
        }

        final paragraphText = lines.join();

        // 对应原项目 Line 348-359: 使用 BreakIterator 查找单词边界
        final (wordStart, wordEnd) = _findWordBoundary(paragraphText, cIndex);

        // 对应原项目 Line 360-381: 遍历行列计算 startPos 和 endPos
        var ci = 0;
        for (var index = lineStart; index <= lineEnd; index++) {
          if (index < 0 || index >= page.textLines.length) continue;
          final textLine = page.textLines[index];

          for (var j = 0; j < textLine.columns.length; j++) {
            if (ci == wordStart) {
              startPos.lineIndex = index;
              startPos.columnIndex = j;
            } else if (ci == wordEnd - 1) {
              endPos.lineIndex = index;
              endPos.columnIndex = j;
              break;
            }

            final column = textLine.getColumn(j);
            // 对应原项目 Line 374-378: 检查 column 类型并获取 charData.length
            if (column is TextColumn) {
              ci += column.charData.length.toInt();
            } else {
              ci += 1; // 非 TextColumn 类型，计为 1 个字符
            }
          }
        }

        // 对应原项目 Line 382-383: curPage.selectStartMoveIndex(startPos) / selectEndMoveIndex(endPos)
        curPage?.selectStartMoveIndex(startPos);
        curPage?.selectEndMoveIndex(endPos);
      });
    } catch (_) {
      // 忽略长按处理错误
    }
  }

  /// 段落选择的起始列：跳过行首空白/缩进
  ///
  /// 对应上游 `firstParagraphSelectionColumnIndex`。
  int _firstParagraphColumn(TextLine line) {
    for (var i = 0; i < line.columns.length; i++) {
      final column = line.columns[i];
      // 空白/缩进列跳过，第一个非空字符就是选区起点
      if (column is TextColumn && column.charData.trim().isNotEmpty) {
        return i;
      }
    }
    return 0;
  }

  void onChapterLoadComplete(TextChapter textChapter) {
    // 对应原项目 ReadView.onChapterLoadComplete
    // 章节加载完成回调，更新 pageFactory 和 UI
    setState(() {
      // 更新当前页面内容
      curPageKey.currentState?.setContent(pageFactory.curPage);
    });
  }

  void onChapterLoadError(String msg) {
    showSnackBar(msg);
  }

  Offset _convertToReadViewLocal(double x, double y) {
    final pageState = curPageKey.currentState;
    if (pageState != null) {
      final headerH = pageState.headerHeight;
      return Offset(x, y + headerH);
    }
    return Offset(x, y);
  }

  void _onSelectedStartChanged(double x, double y, double top) {
    final pos = _convertToReadViewLocal(x, y);
    final topPos = _convertToReadViewLocal(x, top);
    setState(() {
      selectionStartHandlePos = pos;
      selectionTopPos = topPos.dy;
    });
  }

  void _onSelectedEndChanged(double x, double y) {
    final pos = _convertToReadViewLocal(x, y);
    setState(() {
      selectionEndHandlePos = pos;
    });
  }

  /// 图片长按回调（对应原项目 ReadBookActivity.onImageLongPress）
  void _onImageLongPress(double x, double y, String src) {
    widget.callBack.onImageLongPress(x, y, src);
  }

  bool _hitTestStartHandle(double x, double y) {
    if (selectionStartHandlePos == null) return false;
    final handleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(
          selectionStartHandlePos!.dx - _handleSize / 2,
          selectionStartHandlePos!.dy + _handleSize / 2,
        ),
        width: _handleSize * 2,
        height: _handleSize * 2,
      ),
      const Radius.circular(_handleSize),
    );
    return handleRect.contains(Offset(x, y));
  }

  bool _hitTestEndHandle(double x, double y) {
    if (selectionEndHandlePos == null) return false;
    final handleRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(
          selectionEndHandlePos!.dx + _handleSize / 2,
          selectionEndHandlePos!.dy + _handleSize / 2,
        ),
        width: _handleSize * 2,
        height: _handleSize * 2,
      ),
      const Radius.circular(_handleSize),
    );
    return handleRect.contains(Offset(x, y));
  }

  Rect _getSelectionRect() {
    if (selectionStartHandlePos != null && selectionEndHandlePos != null) {
      final left = selectionStartHandlePos!.dx;
      final right = selectionEndHandlePos!.dx;
      final bottom = selectionEndHandlePos!.dy;
      final top = selectionTopPos ?? selectionStartHandlePos!.dy;
      final localRect = Rect.fromLTRB(
        left < right ? left : right,
        top < bottom ? top : bottom,
        left < right ? right : left,
        top < bottom ? bottom : top,
      );
      final renderBox = context.findRenderObject() as RenderBox?;
      if (renderBox != null && renderBox.hasSize) {
        final offset = renderBox.localToGlobal(Offset.zero);
        return localRect.shift(offset);
      }
      return localRect;
    }
    return Rect.zero;
  }

  @override
  String getSelectText() {
    return curPage?.getSelectedText() ?? '';
  }

  @override
  BookHighlight? createHighlight([HighlightStyle? style]) {
    // createHighlight 经 PageViewState 转发，静态类型是 dynamic，这里断言回来
    return curPage?.createHighlight(style) as BookHighlight?;
  }

  @override
  void cancelSelect() {
    if (isTextSelected) {
      curPage?.cancelSelect();
      isTextSelected = false;
      selectionStartHandlePos = null;
      selectionEndHandlePos = null;
      selectionTopPos = null;
      pressOnTextSelected = false;
      _draggingStartHandle = false;
      _draggingEndHandle = false;
      reverseStartCursor = false;
      reverseEndCursor = false;
    }
  }

  @override
  void keyTurnPage(PageDirection direction) {
    cancelSelect();
    _pageDelegate?.isCancel = false;
    _pageDelegate?.keyTurnPage(direction);
  }

  /// 销毁（对应原项目 Line 495-499）
  void onDestroy() {
    _pageDelegate?.onDestroy();
    // 取消文本选择（对应原项目 curPage.cancelSelect()）
    curPageKey.currentState?.cancelSelect();
  }

  @override
  void dispose() {
    _longPressTimer?.cancel();
    onDestroy();
    autoPager.dispose(); // ✅ 停止自动翻页并释放资源
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ref.listen 必须在 build 方法的直接作用域内调用，不能在 LayoutBuilder 的 builder 内
    ref.listen<ReadBookState>(readBookProvider, (previous, next) {
      if (previous?.curTextChapter != next.curTextChapter ||
          previous?.prevTextChapter != next.prevTextChapter ||
          previous?.nextTextChapter != next.nextTextChapter ||
          previous?.msg != next.msg ||
          previous?.durPageIndex != next.durPageIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageFactoryReady) {
            // 对应原项目：滚动模式下 pageOffset 由 ContentTextView.scroll() 管理
            // 仅当 curTextChapter 变化（新章节加载）时才重置 pageOffset
            // 仅 durPageIndex 变化（翻页）时，滚动模式下不重置 pageOffset
            final curChapterChanged =
                previous?.curTextChapter != next.curTextChapter;
            upContent(resetPageOffset: curChapterChanged || !isScroll);
          }
        });
      }
    });

    // 使用 LayoutBuilder 获取实际可用尺寸，而非 MediaQuery（MediaQuery 包含系统 UI 区域）
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.toInt();
        final height = constraints.maxHeight.toInt();
        // 计算 PageView 内容区域的实际高度
        // PageView 包含：状态栏占位 + Header(Padding+TipRow+Divider) + 内容 + Footer(Padding+TipRow+Divider) + 导航栏占位
        // 需要从总高度中减去这些非内容区域的高度，否则文本排版会超出底部边界
        final hideStatusBar = ReadBookConfig.instance.hideStatusBar;
        final hideNavigationBar = ReadBookConfig.instance.hideNavigationBar;
        final padding = MediaQuery.paddingOf(context);
        // 与 PageView 共用同一个顶部占位高度（DisplaySafety.readerStatusBarHeight）：
        // 隐藏状态栏且未开启「扩展到刘海」时仍要让出剪裁区，
        // 否则这里算出的 contentHeight 会比实际可用高度多 44~59pt，
        // 排版出来的正文会画到底部信息栏下面。
        final statusBarHeight = DisplaySafety.readerStatusBarHeight(context);
        final navBarHeight = hideNavigationBar ? 0.0 : padding.bottom;
        // Header/Footer 区域高度 = Padding + SizedBox(20.0) + Divider(0.5)
        // 使用 instance.config 尊重 shareLayout 配置（与 PageView / delegate 保持一致）
        final config = ReadBookConfig.instance.config;
        final headerMode = ReadTipConfig.headerMode;
        final showHeader =
            headerMode == 1 || (!(headerMode == 2) && hideStatusBar);
        final footerMode = ReadTipConfig.footerMode;
        final showFooter = footerMode != 1;
        // divider 高度仅在 showHeaderLine/showFooterLine 时为 0.5（与 PageView.build 一致）
        // 此前始终包含 0.5 导致 showHeader && !showHeaderLine 时内容 Y 偏差 0.5px
        final headerDividerHeight = (showHeader && config.showHeaderLine)
            ? 0.5
            : 0.0;
        final footerDividerHeight = (showFooter && config.showFooterLine)
            ? 0.5
            : 0.0;
        final headerHeight = showHeader
            ? config.headerPaddingTop.toDouble() +
                  20.0 +
                  headerDividerHeight +
                  config.headerPaddingBottom.toDouble()
            : 0.0;
        final footerHeight = showFooter
            ? config.footerPaddingTop.toDouble() +
                  20.0 +
                  footerDividerHeight +
                  config.footerPaddingBottom.toDouble()
            : 0.0;
        final contentHeight =
            (constraints.maxHeight -
                    statusBarHeight -
                    navBarHeight -
                    headerHeight -
                    footerHeight)
                .toInt();
        // 存储布局信息供 PageDelegate 渲染全页使用
        _pageStatusBarHeight = statusBarHeight;
        _pageNavBarHeight = navBarHeight;
        _pageHeaderHeight = headerHeight;
        _pageFooterHeight = footerHeight;
        _pageContentHeight = contentHeight > 0 ? contentHeight : height;
        // 必须先初始化 ChapterProvider，否则章节内容无法排版
        // ChapterProvider 使用内容区域尺寸进行排版
        ChapterProvider.upViewSize(width, _pageContentHeight);
        _ensurePageFactory();
        // delegate 使用全屏尺寸（对应原项目 ReadView 的完整宽高）
        // 翻页动画覆盖整个页面（含 header/footer），与原项目一致
        _pageDelegate?.setViewSize(width, height);

        // 只订阅 isInitFinish。这里位于 LayoutBuilder.builder 内，
        // 若订阅整个 readBookProvider，任何状态变更都会重建下面整个
        // Stack（当前页 + 翻页动画 CustomPaint + 选择指针 + 手势层）。
        final isInitFinish = ref.watch(
          readBookProvider.select((s) => s.isInitFinish),
        );
        if (!isInitFinish) {
          return const Center(child: CircularProgressIndicator());
        }
        // 注意: 不在此处对 msg 做早返回处理。
        // msg（对应原项目 ReadBook.msg）通过 TextPageFactory.curPage 渲染为 TextPage，
        // 由 PageView 正常显示（含手势检测、翻页动画、菜单点击等）。
        // 早返回会导致非交互式 Text 替换整个 ReadView，用户无法执行任何操作。
        // ref.listen 监听 msg 变化时会调用 upContent -> setContent(pageFactory.curPage)，
        // pageFactory.curPage 在 msg 非空时返回 TextPage(text: msg)。

        // 设置九宫格区域（对应原项目 ReadView.setRect9x 使用 ReadView 完整尺寸）
        _setRect9x(width.toDouble(), constraints.maxHeight);

        return Stack(
          children: [
            // 当前页 - 对应原项目 curPage 始终 VISIBLE
            // 原项目 curPage 始终可见，PageDelegate.onDraw 在 dispatchDraw 中叠加绘制覆盖 curPage
            // Flutter 中同样保持始终可见，动画层叠加在上方
            //
            // 下拉书签时整页跟着下移（对应原项目 resolvePullBookmarkPageOffset），
            // 给用户"拉得够了吗"的直观反馈。
            Positioned.fill(
              child: Transform.translate(
                offset: Offset(0, _pullOffset),
                child: curPageWidget,
              ),
            ),

            // 翻页动画绘制层（对应原项目 ReadView.dispatchDraw 中 pageDelegate.onDraw）
            // 原项目：dispatchDraw 先绘制子 View（curPage 可见），再叠加 PageDelegate.onDraw
            // Flutter：动画层始终在 curPage 之上，onDraw 中直接绘制全页 Picture（含 header/footer）
            Positioned.fill(
              child: CustomPaint(painter: _PageAnimPainter(_pageDelegate)),
            ),

            // 选择指针层（对应原项目 cursorLeft/cursorRight ImageView）
            // 始终存在于 Stack 中，避免条件插入导致 GestureDetector 重建丢失手势
            Positioned.fill(
              child: CustomPaint(
                painter:
                    isTextSelected &&
                        selectionStartHandlePos != null &&
                        selectionEndHandlePos != null
                    ? _SelectionHandlePainter(
                        startPos: selectionStartHandlePos!,
                        endPos: selectionEndHandlePos!,
                        handleSize: _handleSize,
                        color: Color(ThemeConfig.getAccentColor()),
                      )
                    : null,
              ),
            ),

            // 手势检测层
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanStart: (details) {
                  widget.callBack.screenOffTimerStart();

                  // 检测是否触摸到选择指针（对应原项目 ReadBookActivity.onTouch）
                  if (isTextSelected) {
                    final touchX = details.localPosition.dx;
                    final touchY = details.localPosition.dy;
                    if (_hitTestStartHandle(touchX, touchY)) {
                      _draggingStartHandle = true;
                      _draggingEndHandle = false;
                      return;
                    } else if (_hitTestEndHandle(touchX, touchY)) {
                      _draggingEndHandle = true;
                      _draggingStartHandle = false;
                      return;
                    }

                    // 未触摸到指针，取消选择
                    curPage?.cancelSelect();
                    isTextSelected = false;
                    selectionStartHandlePos = null;
                    selectionEndHandlePos = null;
                    selectionTopPos = null;
                    pressOnTextSelected = true;
                  } else {
                    pressOnTextSelected = false;
                  }

                  longPressed = false;
                  pressDown = true;
                  isMove = false;

                  // 对应原项目 ReadView：触摸坐标为 ReadView 级全屏坐标
                  setStartPoint(
                    details.localPosition.dx,
                    details.localPosition.dy,
                  );

                  // 下拉书签候选（对应原项目 Line 335-337）
                  _pullBookmarkCandidate =
                      AppConfig.instance.pullToToggleBookmark &&
                      !pressOnTextSelected &&
                      !isAutoPage &&
                      (!isScroll || _atChapterTop);

                  _longPressTimer?.cancel();
                  _longPressTimer = Timer(
                    const Duration(milliseconds: _longPressTimeout),
                    () {
                      if (pressDown && !isMove) {
                        longPressed = true;
                        _onLongPress();
                      }
                    },
                  );

                  // 顺序不能调换（对应原项目 ReadView.kt Line 338-339）：
                  // 先 onTouch 触发 abortAnim，让它在状态被清空前用上一次的
                  // mDirection 完成翻页；后 onDown 才重置 isCancel/mDirection。
                  // 反过来的话 abortAnim 拿到 NONE，fillPage 空转 —— 表现为
                  // 「动画中再次点击会取消翻页、停回原页」。
                  _pageDelegate?.onTouch({'action': 'down'});
                  _pageDelegate?.onDown();
                },
                onPanUpdate: (details) {
                  if (_draggingStartHandle) {
                    final x = details.localPosition.dx + _handleSize;
                    final y = details.localPosition.dy - _handleSize;
                    if (!reverseStartCursor) {
                      curPage?.selectStartMove(x, y);
                    } else {
                      curPage?.selectEndMove(x, y);
                    }
                    return;
                  }
                  if (_draggingEndHandle) {
                    final x = details.localPosition.dx - _handleSize;
                    final y = details.localPosition.dy - _handleSize;
                    if (!reverseEndCursor) {
                      curPage?.selectEndMove(x, y);
                    } else {
                      curPage?.selectStartMove(x, y);
                    }
                    return;
                  }

                  if (!pressDown) return;

                  final absX = (startX - details.localPosition.dx).abs();
                  final absY = (startY - details.localPosition.dy).abs();

                  // 下拉书签候选（对应原项目 Line 348-374）
                  // 候选激活期间，纵向主导的 move 优先判定为下拉；只有确定是
                  // 横向（超过阈值）才取消候选交给翻页。否则纵向移动会被翻页
                  // delegate 的 distance 判定（含 deltaY²）误判成翻页。
                  if (_pullBookmarkCandidate ||
                      _pullState != PullBookmarkGestureState.none) {
                    final pull = _classifyPull(details.localPosition);
                    if (_pullState != PullBookmarkGestureState.none ||
                        pull != PullBookmarkGestureState.none) {
                      _pullState = pull == PullBookmarkGestureState.none
                          ? PullBookmarkGestureState.pulling
                          : pull;
                      isMove = true;
                      longPressed = false;
                      _longPressTimer?.cancel();
                      final deltaY = details.localPosition.dy - startY;
                      _pullOffset = resolvePullBookmarkPageOffset(
                        deltaY,
                        MediaQuery.of(context).size.height,
                      );
                      if (mounted) setState(() {});
                      return;
                    }
                    if (absX > slopSquare || absY > slopSquare) {
                      _pullBookmarkCandidate = false;
                    }
                  }

                  if (!isMove) {
                    isMove = absX > slopSquare || absY > slopSquare;
                  }

                  if (isMove) {
                    longPressed = false;
                    _longPressTimer?.cancel();

                    // 选区存在时，拖动是**移动选区终点**，不能再把 move 交给
                    // 翻页代理 —— 否则会一边选词一边翻页。
                    if (isTextSelected) {
                      curPage?.selectEndMove(
                        details.localPosition.dx,
                        details.localPosition.dy,
                      );
                      return;
                    }

                    setTouchPoint(
                      details.localPosition.dx,
                      details.localPosition.dy,
                    );

                    _pageDelegate?.onTouch({
                      'action': 'move',
                      'x': details.localPosition.dx,
                      'y': details.localPosition.dy,
                    });
                  }
                },
                onPanEnd: (details) {
                  widget.callBack.screenOffTimerStart();
                  _longPressTimer?.cancel();

                  if (_draggingStartHandle || _draggingEndHandle) {
                    _draggingStartHandle = false;
                    _draggingEndHandle = false;
                    reverseStartCursor = false;
                    reverseEndCursor = false;
                    widget.callBack.showTextActionMenu(_getSelectionRect());
                    return;
                  }

                  if (!pressDown) return;
                  pressDown = false;

                  // 下拉书签：松手时按状态决定是否切换（对应原项目 ACTION_UP 分支）
                  if (_pullState != PullBookmarkGestureState.none) {
                    final wasReady =
                        _pullState == PullBookmarkGestureState.ready;
                    _resetPull();
                    if (wasReady) {
                      widget.callBack.toggleBookmark();
                    }
                    // 无论是否达到触发距离，下拉手势都不该再走翻页/点击逻辑
                    // （对应上游 return true）。之前漏了这个 return，未到阈值
                    // 松手时会继续往下走，可能触发翻页。
                    return;
                  }

                  if (!isMove && !longPressed && !pressOnTextSelected) {
                    if (_handleHighlightTap(startX, startY)) return;
                    // 对应原项目：startY 为 ReadView 级全屏坐标，onClick 内部会减去 headerHeight
                    if (!(curPage?.onClick(startX, startY) ?? false)) {
                      _onSingleTapUp();
                    }
                    return;
                  }

                  if (isTextSelected) {
                    pressOnTextSelected = false;
                    widget.callBack.showTextActionMenu(_getSelectionRect());
                  } else if (_pageDelegate != null && _pageDelegate!.isMoved) {
                    _pageDelegate!.onTouch({'action': 'up'});
                  }
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SelectionHandlePainter extends CustomPainter {
  final Offset startPos;
  final Offset endPos;
  final double handleSize;
  final Color color;

  _SelectionHandlePainter({
    required this.startPos,
    required this.endPos,
    required this.handleSize,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 复用 Paint 对象：fillPaint 用于 drawPath，linePaint 用于 drawLine
    // 避免在 _drawLeftHandle/_drawRightHandle 中重复创建 Paint
    final fillPaint = Paint()..color = color;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 2.0;

    _drawLeftHandle(canvas, fillPaint, linePaint, startPos);
    _drawRightHandle(canvas, fillPaint, linePaint, endPos);
  }

  void _drawLeftHandle(
    Canvas canvas,
    Paint fillPaint,
    Paint linePaint,
    Offset pos,
  ) {
    final cx = pos.dx - handleSize / 2;
    final cy = pos.dy + handleSize / 2;
    final r = handleSize / 2;

    final path = Path();
    path.moveTo(cx, cy - r);
    path.arcToPoint(Offset(cx, cy + r), radius: Radius.circular(r));
    path.arcToPoint(Offset(cx, cy - r), radius: Radius.circular(r));
    path.close();

    canvas.drawPath(path, fillPaint);

    canvas.drawLine(
      Offset(pos.dx, pos.dy - r),
      Offset(pos.dx, pos.dy),
      linePaint,
    );
  }

  void _drawRightHandle(
    Canvas canvas,
    Paint fillPaint,
    Paint linePaint,
    Offset pos,
  ) {
    final cx = pos.dx + handleSize / 2;
    final cy = pos.dy + handleSize / 2;
    final r = handleSize / 2;

    final path = Path();
    path.moveTo(cx, cy - r);
    path.arcToPoint(Offset(cx, cy + r), radius: Radius.circular(r));
    path.arcToPoint(Offset(cx, cy - r), radius: Radius.circular(r));
    path.close();

    canvas.drawPath(path, fillPaint);

    canvas.drawLine(
      Offset(pos.dx, pos.dy - r),
      Offset(pos.dx, pos.dy),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SelectionHandlePainter oldDelegate) {
    return startPos != oldDelegate.startPos ||
        endPos != oldDelegate.endPos ||
        color != oldDelegate.color;
  }
}

class _PageAnimPainter extends CustomPainter {
  final PageDelegate? delegate;

  _PageAnimPainter(this.delegate);

  @override
  void paint(Canvas canvas, Size size) {
    if (delegate == null) return;
    delegate!.onDraw(canvas);
  }

  @override
  bool shouldRepaint(covariant _PageAnimPainter oldDelegate) {
    return true;
  }
}
