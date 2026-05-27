import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ✅ 新增 - 读取配置
import 'package:legado_flutter/models/read_book.dart';
import 'package:legado_flutter/ui/book/read/page/provider/chapter_provider.dart';

import 'auto_pager.dart';
import 'delegate/no_anim_page_delegate.dart';
import 'delegate/page_delegate.dart';
import 'delegate/scroll_page_delegate.dart'; // ✅ 新增
import 'delegate/simulation_page_delegate.dart'; // ✅ 新增
import 'delegate/slide_page_delegate.dart'; // ✅ 新增
import 'entities/column/text_column.dart'; // ✅ 新增 - TextColumn
// ✅ 新增 - 获取 visibleHeight
// DataSource
import 'entities/page_direction.dart';
import 'entities/text_chapter.dart';
import 'entities/text_page.dart'; // TextPage
import 'entities/text_pos.dart'; // ✅ 新增 - TextPos
//import 'package:characters/characters.dart'; // ✅ 新增 - Unicode 字符处理
import 'page_view.dart' as legado_page;
import 'provider/text_page_factory.dart';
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
  void showTextActionMenu();

  /// 更新系统 UI 可见性
  void upSystemUiVisibility();

  /// 屏幕关闭定时器启动
  void screenOffTimerStart();

  /// 停止自动翻页（对应原项目 ReadView.kt Line 750）
  void autoPageStop();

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

  // 三个页面视图
  final GlobalKey<legado_page.PageViewState> prevPageKey = GlobalKey();
  final GlobalKey<legado_page.PageViewState> curPageKey = GlobalKey();
  final GlobalKey<legado_page.PageViewState> nextPageKey = GlobalKey();

  // 页面视图 getter（对应原项目 Line 32-34）
  @override
  legado_page.PageViewState? get prevPage => prevPageKey.currentState;

  @override
  legado_page.PageViewState? get curPage => curPageKey.currentState;

  @override
  legado_page.PageViewState? get nextPage => nextPageKey.currentState;

  legado_page.PageView get prevPageWidget => legado_page.PageView(
    key: prevPageKey,
    isMainView: false,
    isScroll: false,
  );

  legado_page.PageView get curPageWidget => legado_page.PageView(
    key: curPageKey,
    isMainView: true,
    isScroll: isScroll,
  );

  legado_page.PageView get nextPageWidget => legado_page.PageView(
    key: nextPageKey,
    isMainView: false,
    isScroll: false,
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

  // 文本选择相关（对应原项目 ReadView Line 67-68）
  bool isTextSelected = false;
  bool pressOnTextSelected = false;
  TextPos initialTextPos =
      TextPos(); // 对应原项目 Line 68: val initialTextPos = TextPos()

  /// 查找单词边界（对应原项目 Line 348-359: boundary.setText...boundary.next()）
  ///
  /// 使用 characters 包模拟 Java 的 BreakIterator.getWordInstance()
  (int start, int end) _findWordBoundary(String text, int position) {
    if (text.isEmpty || position < 0 || position >= text.length) {
      return (0, 0);
    }

    final chars = text.characters;
    var charIndex = 0;
    var currentPos = 0;

    // 找到 position 所在的字符索引
    for (final char in chars) {
      if (currentPos <= position && position < currentPos + char.length) {
        break;
      }
      currentPos += char.length;
      charIndex++;
    }

    // 向前查找单词开始位置
    var start = charIndex;
    while (start > 0 && _isWordCharacter(chars.elementAt(start - 1))) {
      start--;
    }

    // 向后查找单词结束位置
    var end = charIndex;
    while (end < chars.length && _isWordCharacter(chars.elementAt(end))) {
      end++;
    }

    // 转换为字节位置
    final startPos = chars.take(start).toString().length;
    final endPos = chars.take(end).toString().length;

    return (startPos, endPos);
  }

  /// 判断字符是否是单词字符（对应原项目的 BreakIterator 逻辑）
  bool _isWordCharacter(String char) {
    if (char.isEmpty) return false;

    final codeUnit = char.codeUnitAt(0);

    // 英文字母
    if ((codeUnit >= 65 && codeUnit <= 90) || // A-Z
        (codeUnit >= 97 && codeUnit <= 122)) {
      // a-z
      return true;
    }

    // 数字
    if (codeUnit >= 48 && codeUnit <= 57) {
      // 0-9
      return true;
    }

    // 中文汉字（基本范围）
    if (codeUnit >= 0x4E00 && codeUnit <= 0x9FFF) {
      return true;
    }

    // 其他 Unicode 字母
    if (char.contains(RegExp(r'[\w]'))) {
      return true;
    }

    return false;
  }

  // 滑动距离阈值
  final int _slopSquare = 8;

  @override
  int get slopSquare => _slopSquare;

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
  bool isScroll = false;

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
    _upPageAnim();
  }

  /// 更新翻页动画（对应原项目 Line 522-558）
  void _upPageAnim() {
    // 从 ReadBookConfig 读取动画类型（对应原项目 Line 524）
    final pageAnim = ReadBookConfig.instance.pageAnimation;
    isScroll = pageAnim == 3;

    // 创建对应的 Delegate（对应原项目 Line 530-556）
    if (pageAnim == 0) {
      _pageDelegate = NoAnimPageDelegate(this);
    } else if (pageAnim == 1) {
      _pageDelegate = SlidePageDelegate(this); // ✅ 使用 SlidePageDelegate
    } else if (pageAnim == 2) {
      _pageDelegate = SimulationPageDelegate(
        this,
      ); // ✅ 使用 SimulationPageDelegate
    } else if (pageAnim == 3) {
      _pageDelegate = ScrollPageDelegate(this); // ✅ 使用 ScrollPageDelegate
    } else {
      _pageDelegate = NoAnimPageDelegate(this);
    }
  }

  /// 设置九宫格区域（对应原项目 Line 130-140）
  void _setRect9x(double width, double height) {
    tlRect = Rect.fromLTWH(0, 0, width * 0.33, height * 0.33);
    tcRect = Rect.fromLTWH(width * 0.33, 0, width * 0.33, height * 0.33);
    trRect = Rect.fromLTWH(width * 0.36, 0, width * 0.64, height * 0.33);
    mlRect = Rect.fromLTWH(0, height * 0.33, width * 0.33, height * 0.33);
    mcRect = Rect.fromLTWH(
      width * 0.33,
      height * 0.33,
      width * 0.33,
      height * 0.33,
    );
    mrRect = Rect.fromLTWH(
      width * 0.66,
      height * 0.33,
      width * 0.34,
      height * 0.33,
    );
    blRect = Rect.fromLTWH(0, height * 0.66, width * 0.33, height * 0.34);
    bcRect = Rect.fromLTWH(
      width * 0.33,
      height * 0.66,
      width * 0.33,
      height * 0.34,
    );
    brRect = Rect.fromLTWH(
      width * 0.66,
      height * 0.66,
      width * 0.34,
      height * 0.34,
    );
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
    if (direction == PageDirection.prev) {
      return pageFactory.moveToPrev();
    } else {
      return pageFactory.moveToNext();
    }
  }

  /// 更新内容（对应原项目 Line 565-587）
  @override
  void upContent({int relativePosition = 0, bool resetPageOffset = true}) {
    // 更新页面内容
    curPageKey.currentState?.setContent(
      pageFactory.curPage,
      resetPageOffset: resetPageOffset,
    );
    nextPageKey.currentState?.setContent(pageFactory.nextPage);
    prevPageKey.currentState?.setContent(pageFactory.prevPage);

    widget.callBack.screenOffTimerStart();
  }

  /// 截取指定页面的图像（供 delegate 调用）
  ///
  /// 对应原项目 HorizontalPageDelegate.setBitmap()
  @override
  Future<void> screenshotPage(PageDirection direction, dynamic delegate) async {
    // 根据方向选择对应的 recorder
    ui.PictureRecorder? firstRecorder;
    ui.PictureRecorder? secondRecorder;

    switch (direction) {
      case PageDirection.prev:
        firstRecorder = delegate.prevRecorder;
        secondRecorder = delegate.curRecorder;
        break;
      case PageDirection.next:
        firstRecorder = delegate.nextRecorder;
        secondRecorder = delegate.curRecorder;
        break;
      default:
        return;
    }

    // 截取第一个页面
    if (firstRecorder != null) {
      await _screenshotToRecorder(
        firstRecorder,
        direction == PageDirection.prev ? prevPageKey : nextPageKey,
      );
    }

    // 截取当前页面
    if (secondRecorder != null) {
      await _screenshotToRecorder(secondRecorder, curPageKey);
    }
  }

  /// 将页面截图到指定的 recorder
  Future<void> _screenshotToRecorder(
    ui.PictureRecorder recorder,
    GlobalKey key,
  ) async {
    final state = key.currentState as dynamic;
    if (state != null && state is legado_page.PageViewState) {
      await state.screenshot(recorder);
    }
  }

  /// 刷新视图（对应原项目的 invalidate）
  @override
  void invalidate() {
    setState(() {});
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

  /// 单击处理（对应原项目 Line 391-430）
  void _onSingleTapUp() {
    // 根据点击区域执行不同动作
    final offset = Offset(startX, startY);

    if (mcRect.contains(offset)) {
      // 中间区域 - 显示菜单
      _click(0);
    } else if (tlRect.contains(offset) ||
        tcRect.contains(offset) ||
        trRect.contains(offset)) {
      // 上部区域 - 上一页
      _click(2);
    } else if (blRect.contains(offset) ||
        bcRect.contains(offset) ||
        brRect.contains(offset)) {
      // 下部区域 - 下一页
      _click(1);
    } else if (mlRect.contains(offset)) {
      // 左侧区域 - 上一页
      _click(2);
    } else if (mrRect.contains(offset)) {
      // 右侧区域 - 下一页
      _click(1);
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
      case 7: // 添加书签
        widget.callBack.addBookmark();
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
      default:
        // 其他动作
        break;
    }
  }

  /// 长按处理（对应原项目 Line 317-386）
  void _onLongPress() {
    // 对应原项目 ReadView.onLongClick
    try {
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
        // relativePagePos: -1=上一页, 0=当前页, 1=下一页
        legado_page.PageViewState? targetPage;
        if (textPos.relativePagePos == -1) {
          targetPage = prevPage;
        } else if (textPos.relativePagePos == 0) {
          targetPage = curPage;
        } else if (textPos.relativePagePos == 1) {
          targetPage = nextPage;
        } else {
          print('警告：无效的 relativePagePos: ${textPos.relativePagePos}');
          return;
        }

        final page = targetPage?.textPage;
        if (page == null) {
          print('警告：目标页面为空 (relativePagePos=${textPos.relativePagePos})');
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

        print(
          '文本选择开始: lineIndex=${textPos.lineIndex}, columnIndex=${textPos.columnIndex}',
        );
      });
    } catch (e) {
      print('长按处理失败: $e');
    }
  }

  void onChapterLoadComplete(TextChapter textChapter) {
    // 对应原项目 ReadView.onChapterLoadComplete
    // 章节加载完成回调，更新 pageFactory 和 UI
    setState(() {
      // 更新当前页面内容
      curPageKey.currentState?.setContent(
        pageFactory.curPage,
        resetPageOffset: true,
      );
    });
  }

  void onChapterLoadError(String msg) {
    // 对应原项目 ReadView.onChapterLoadError
    // 章节加载错误回调，显示错误信息
    showSnackBar(msg);
  }

  /// 销毁（对应原项目 Line 495-499）
  void onDestroy() {
    _pageDelegate?.onDestroy();
    // 取消文本选择（对应原项目 curPage.cancelSelect()）
    curPageKey.currentState?.cancelSelect();
  }

  @override
  void dispose() {
    onDestroy();
    autoPager.dispose(); // ✅ 停止自动翻页并释放资源
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 必须先初始化 ChapterProvider，否则章节内容无法排版
    final size = MediaQuery.of(context).size;
    ChapterProvider.upViewSize(size.width.toInt(), size.height.toInt());
    _ensurePageFactory();

    ref.listen<ReadBookState>(readBookProvider, (previous, next) {
      if (previous?.curTextChapter != next.curTextChapter ||
          previous?.prevTextChapter != next.prevTextChapter ||
          previous?.nextTextChapter != next.nextTextChapter ||
          previous?.msg != next.msg ||
          previous?.durPageIndex != next.durPageIndex) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageFactoryReady) {
            upContent();
          }
        });
      }
    });

    final readState = ref.watch(readBookProvider);
    if (!readState.isInitFinish) {
      return const Center(child: CircularProgressIndicator());
    }
    if (readState.msg != null && readState.msg!.isNotEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(readState.msg!, textAlign: TextAlign.center),
        ),
      );
    }

    // 设置九宫格区域
    _setRect9x(size.width, size.height);

    return Stack(
      children: [
        // 下一页（底层）- 对应原项目 Line 32
        Positioned.fill(child: nextPageWidget),

        // 当前页（中层）- 对应原项目 Line 33
        Positioned.fill(child: curPageWidget),

        // 上一页（顶层，初始隐藏）- 对应原项目 Line 34
        Positioned.fill(child: Offstage(offstage: true, child: prevPageWidget)),

        // 手势检测层
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapUp: (details) {
              widget.callBack.screenOffTimerStart();

              if (!pressDown) return;
              pressDown = false;

              // 处理单击（对应原项目 Line 391-430）
              _onSingleTapUp();

              // 重置文本选择状态（对应原项目 Line 393）
              if (isTextSelected) {
                pressOnTextSelected = false;
              }
            },
            onPanStart: (details) {
              widget.callBack.screenOffTimerStart();

              pressDown = true;
              isMove = false;

              setStartPoint(details.localPosition.dx, details.localPosition.dy);

              // 调用 delegate.onDown（对应原项目 Line 207）
              _pageDelegate?.onDown();

              // 调用 delegate.onTouch 处理按下事件（对应原项目 Line 206）
              _pageDelegate?.onTouch({'action': 'down'});
            },
            onPanUpdate: (details) {
              if (!pressDown) return;

              final absX = (startX - details.localPosition.dx).abs();
              final absY = (startY - details.localPosition.dy).abs();

              if (!isMove) {
                isMove = absX > slopSquare || absY > slopSquare;
              }

              if (isMove) {
                // 处理滑动（对应原项目 Line 218-225）
                longPressed = false;

                // 设置触摸点并触发重绘（对应原项目 Line 108）
                setTouchPoint(
                  details.localPosition.dx,
                  details.localPosition.dy,
                );

                // 调用 delegate.onTouch 处理滑动事件（对应原项目 ReadView.kt Line 224）
                _pageDelegate?.onTouch({
                  'action': 'move',
                  'x': details.localPosition.dx,
                  'y': details.localPosition.dy,
                });
              }
            },
            onLongPress: () {
              longPressed = true;
              _onLongPress();
            },
            onPanEnd: (details) {
              widget.callBack.screenOffTimerStart();

              if (!pressDown) return;
              pressDown = false;

              // 如果已经移动过，调用 delegate.onTouch 处理抬起事件（对应原项目 Line 244-246）
              if (_pageDelegate != null && _pageDelegate!.isMoved) {
                _pageDelegate!.onTouch({'action': 'up'});
              }

              // 重置文本选择状态（对应原项目 Line 247）
              if (isTextSelected) {
                pressOnTextSelected = false;
              }
            },
          ),
        ),
      ],
    );
  }
}
