import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/ui/book/read/page/api/data_source.dart';
import 'package:legava/ui/book/read/page/delegate/cover_page_delegate.dart';
import 'package:legava/ui/book/read/page/delegate/slide_page_delegate.dart';
import 'package:legava/ui/book/read/page/page_view.dart';
import 'package:legava/view_models/read/page/entities/page_direction.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';
import 'package:legava/ui/book/read/page/read_view_state_interface.dart';

void main() {
  group('HorizontalPageDelegate 边界手势（防抖动）', () {
    testWidgets('首页继续前翻：不启动回弹动画', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: false,
        hasNextChapterFlag: true,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 向右滑动 —— 前翻手势（首页已无上一页）
      delegate.onTouch({'action': 'move', 'x': 200.0, 'y': 400.0});

      // 无上一页：方向未被设置、noNext 置位；
      // isMoved 复位，允许同一次按住里反向再翻（见下一个用例）
      expect(delegate.isMoved, isFalse);
      expect(delegate.mDirection, PageDirection.none);
      expect(delegate.noNext, isTrue);

      // 松手：修复前会在此启动一次约整屏宽的动画，
      // 而 onDraw 在 none 下只绘制整屏不透明背景 → 视觉抖动
      delegate.onTouch({'action': 'up'});

      expect(delegate.isRunning, isFalse);
      expect(delegate.isStarted, isFalse);
    });

    testWidgets('末页继续后翻：不启动回弹动画', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: false,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 向左滑动 —— 后翻手势（末页已无下一页）
      delegate.onTouch({'action': 'move', 'x': 20.0, 'y': 400.0});

      expect(delegate.isMoved, isFalse);
      expect(delegate.mDirection, PageDirection.none);

      delegate.onTouch({'action': 'up'});

      expect(delegate.isRunning, isFalse);
      expect(delegate.isStarted, isFalse);
    });

    testWidgets('存在上一页时：仍正常启动翻页动画', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      delegate.onTouch({'action': 'move', 'x': 200.0, 'y': 400.0});

      // 有上一页 → 方向被正确设置
      expect(delegate.mDirection, PageDirection.prev);
      expect(delegate.noNext, isFalse);

      delegate.onTouch({'action': 'up'});

      // 修复不得影响正常翻页：动画仍应启动
      expect(delegate.isRunning, isTrue);
      expect(delegate.isStarted, isTrue);

      // 清理动画，避免 Ticker 泄漏影响后续用例
      delegate.abortAnim();
    });

    testWidgets('首页先朝上一页滑（被拦）再反向滑：正常翻到下一页', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: false,
        hasNextChapterFlag: true,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 第一步：朝「上一页」方向按住拖（首页没有上一页 → 被拦）
      delegate.onTouch({'action': 'move', 'x': 300.0, 'y': 400.0});
      expect(delegate.mDirection, PageDirection.none);
      expect(delegate.isMoved, isFalse);

      // 第二步：不松手，反向朝「下一页」拖
      delegate.onTouch({'action': 'move', 'x': 40.0, 'y': 400.0});

      // 修复前：isMoved 一直为 true、noNext 一直为 true，
      // 方向不再判定、触摸点也不更新 → 松手后停在空白帧
      expect(delegate.mDirection, PageDirection.next);
      expect(delegate.isMoved, isTrue);
      expect(delegate.noNext, isFalse);

      delegate.onTouch({'action': 'up'});
      expect(delegate.isRunning, isTrue);
      expect(delegate.isStarted, isTrue);

      delegate.abortAnim();
    });

    testWidgets('中间页来回拖：位移不越过起点（避免反向空白帧）', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 1,
      );
      final delegate = SlidePageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 向左拖 → 下一页
      delegate.onTouch({'action': 'move', 'x': 20.0, 'y': 400.0});
      expect(delegate.mDirection, PageDirection.next);

      final startX = delegate.startX;
      // 不松手反向拖回，越过起点
      delegate.onTouch({'action': 'move', 'x': 380.0, 'y': 400.0});

      // touchX 必须被钳在起点，否则绘制层 offsetX 与方向相反 →
      // 只能画背景色，用户看到的就是「空白」
      expect(delegate.touchX, lessThanOrEqualTo(startX));
      expect(delegate.isCancel, isTrue);

      delegate.onTouch({'action': 'up'});
      delegate.abortAnim();
    });

    testWidgets('未达滑动阈值的小幅移动：不误判为翻页', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 移动量小于阈值
      delegate.onTouch({'action': 'move', 'x': 102.0, 'y': 400.0});

      expect(delegate.isMoved, isFalse);
      expect(delegate.mDirection, PageDirection.none);

      delegate.onTouch({'action': 'up'});

      expect(delegate.isRunning, isFalse);
    });

    testWidgets('纯纵向移动不触发翻页（下拉书签/滚动不被误判）', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 0,
      );
      final delegate = CoverPageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 纯纵向移动：横向 0、纵向 100。翻页是横向手势，纵向主导不应触发。
      // 修复前 isMoved 用 distance（含 deltaY²）判定，这里会误判为翻页。
      delegate.onTouch({'action': 'move', 'x': 100.0, 'y': 500.0});

      expect(delegate.isMoved, isFalse);
      expect(delegate.mDirection, PageDirection.none);

      delegate.onTouch({'action': 'up'});

      expect(delegate.isRunning, isFalse);
    });
  });

  group('翻页动画「无可画页」时不得涂背景（防空白页）', () {
    testWidgets('方向为 none：onDraw 既不填背景也不画页面', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 1,
      );
      final delegate = _ProbeSlideDelegate(readView)..setViewSize(400, 800);

      delegate.isRunning = true;
      delegate.setDirection(PageDirection.none);
      readView.startX = 100;
      readView.touchX = 200;

      delegate.onDraw(Canvas(ui.PictureRecorder()));

      // 修复前：先 drawPageBackground 再 return → 整屏只剩底色
      //（用户看到的「拖动中变成空白页」）；修复后动画层保持透明，
      // 静态层的当前页照常可见
      expect(delegate.bgCount, 0);
      expect(delegate.pageCount, 0);
    });

    testWidgets('方向 next 但手指反向越过起点：同样什么都不画', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 1,
      );
      final delegate = _ProbeCoverDelegate(readView)..setViewSize(400, 800);

      delegate.isRunning = true;
      delegate.setDirection(PageDirection.next);
      readView.startX = 100;
      readView.touchX = 200; // offsetX = +100，与 next 相反

      delegate.onDraw(Canvas(ui.PictureRecorder()));

      expect(delegate.bgCount, 0);
      expect(delegate.pageCount, 0);
    });

    testWidgets('方向 next 且位移在允许一侧：正常绘制（背景 + 两页）', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 1,
      );
      final delegate = _ProbeSlideDelegate(readView)..setViewSize(400, 800);

      delegate.isRunning = true;
      delegate.setDirection(PageDirection.next);
      readView.startX = 100;
      readView.touchX = 0; // offsetX = -100

      delegate.onDraw(Canvas(ui.PictureRecorder()));

      // 修复不得影响正常翻页：先铺背景，再画下一页与当前页
      expect(delegate.bgCount, 1);
      expect(delegate.pageCount, 2);
    });

    testWidgets('松手时位移已反向（越过起点）：复位且不启动动画', (tester) async {
      final vsync = await _provideVsync(tester);
      final readView = _FakeReadView(
        vsync: vsync,
        hasPrevChapter: true,
        hasNextChapterFlag: true,
        pageIndex: 1,
      );
      final delegate = SlidePageDelegate(readView)..setViewSize(400, 800);

      delegate.onDown();
      // 向左拖 → next
      delegate.onTouch({'action': 'move', 'x': 20.0, 'y': 400.0});
      expect(delegate.mDirection, PageDirection.next);

      // 模拟「又被拖回起点右侧」（正常路径会被 _clampToDirectionSide 挡住，
      // 这里直接改字段以覆盖兜底逻辑）
      readView.touchX = 200;

      delegate.onTouch({'action': 'up'});

      expect(delegate.isRunning, isFalse, reason: '反向状态不能启动翻页动画');
      expect(delegate.isStarted, isFalse);
      expect(delegate.mDirection, PageDirection.none);

      delegate.abortAnim();
    });
  });
}

/// 记录绘制调用的探针（slide）
class _ProbeSlideDelegate extends SlidePageDelegate {
  _ProbeSlideDelegate(super.readView);

  int bgCount = 0;
  int pageCount = 0;

  @override
  void drawPageBackground(Canvas canvas) => bgCount++;

  @override
  void drawFullPage(Canvas canvas, TextPage? textPage) => pageCount++;
}

/// 记录绘制调用的探针（cover）
class _ProbeCoverDelegate extends CoverPageDelegate {
  _ProbeCoverDelegate(super.readView);

  int bgCount = 0;
  int pageCount = 0;

  @override
  void drawPageBackground(Canvas canvas) => bgCount++;

  @override
  void drawFullPage(Canvas canvas, TextPage? textPage) => pageCount++;
}

/// 提供 TickerProvider（AnimationController 需要）
Future<TickerProvider> _provideVsync(WidgetTester tester) async {
  late TickerProvider vsync;
  await tester.pumpWidget(
    MaterialApp(home: _VsyncHost(onReady: (v) => vsync = v)),
  );
  return vsync;
}

class _VsyncHost extends StatefulWidget {
  const _VsyncHost({required this.onReady});

  final ValueChanged<TickerProvider> onReady;

  @override
  State<_VsyncHost> createState() => _VsyncHostState();
}

class _VsyncHostState extends State<_VsyncHost> with TickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// 测试用 ReadViewStateInterface 实现
///
/// 只为「横向翻页 delegate 的动画与方向判断」提供必要成员。
/// 接口要求的其余方法在本组测试里不会被调用，故一律空实现（刻意如此，
/// 不是待办）；少数方法故意抛 [UnimplementedError] 作为陷阱——
/// 若将来测试意外走到，立刻失败好过静默返回错误的值。
class _FakeReadView implements ReadViewStateInterface {
  _FakeReadView({
    required this.vsync,
    required this.hasPrevChapter,
    required this.hasNextChapterFlag,
    required this.pageIndex,
  }) {
    pageFactory = TextPageFactory(
      _FakeDataSource(
        hasPrevChapter: hasPrevChapter,
        hasNextChapter: hasNextChapterFlag,
        pageIndex: pageIndex,
      ),
    );
  }

  final bool hasPrevChapter;
  final bool hasNextChapterFlag;

  @override
  bool hasNextChapter() => hasNextChapterFlag;
  final int pageIndex;

  @override
  bool isScroll = false;

  @override
  double startX = 100.0;

  @override
  double startY = 400.0;

  @override
  double lastX = 100.0;

  @override
  double lastY = 400.0;

  @override
  double touchX = 100.0;

  @override
  double touchY = 400.0;

  @override
  int get slopSquare => 10;

  @override
  int get slopSquare2 => 100;

  @override
  PageViewState? get prevPage => null;

  @override
  PageViewState? get curPage => null;

  @override
  PageViewState? get nextPage => null;

  @override
  bool fillPage(PageDirection direction) => false;

  @override
  void invalidate() {}

  @override
  void setStartPoint(double x, double y, {bool invalidate = true}) {
    startX = x;
    startY = y;
    touchX = x;
    touchY = y;
  }

  @override
  void setTouchPoint(double x, double y, {bool invalidate = true}) {
    lastX = touchX;
    lastY = touchY;
    touchX = x;
    touchY = y;
  }

  @override
  late final TextPageFactory pageFactory;

  @override
  int get visibleHeight => 800;

  @override
  void post(VoidCallback callback) => callback();

  @override
  void showSnackBar(String message) {}

  @override
  void showNoPageTip(bool isNext) {}

  @override
  void autoPageStop() {}

  @override
  void dismissNoPageTip() {}

  @override
  final TickerProvider vsync;

  @override
  void onScrollAnimStart() {}

  @override
  void onScrollAnimStop() {}

  @override
  bool isAbortAnim = false;

  @override
  int get defaultAnimationSpeed => 300;

  @override
  TextPage getCurVisiblePage() => throw UnimplementedError();

  @override
  Book? get book => null;

  @override
  double get pageStatusBarHeight => 0;

  @override
  double get pageNavBarHeight => 0;

  @override
  double get pageHeaderHeight => 0;

  @override
  double get pageFooterHeight => 0;

  @override
  double get pageContentOffsetY => 0;

  @override
  int get pageContentHeight => 800;

  @override
  int get pageBattery => 100;

  @override
  // 测试环境不跟随系统字体缩放
  TextScaler get textScaler => TextScaler.noScaling;

  @override
  void cancelSelect() {}

  @override
  String getSelectText() {
    // 陷阱：本组测试不应走到选区逻辑，见类注释
    throw UnimplementedError();
  }

  @override
  BookHighlight? createHighlight([HighlightStyle? style]) {
    // 该桩对象不参与选区相关测试
    return null;
  }

  @override
  void invalidateTextPage() {}

  @override
  void keyTurnPage(PageDirection direction) {}

  @override
  void upBattery(int battery) {}

  @override
  void upContent({int relativePosition = 0, bool resetPageOffset = true}) {}

  @override
  void upPageAnim() {}

  @override
  void upTime() {}
}

/// 测试用 DataSource
///
/// [TextPageFactory.hasPrev] = hasPrevChapter || pageIndex > 0
/// [TextPageFactory.hasNext] = hasNextChapter ||
///     (currentChapter != null && !currentChapter.isLastIndex(pageIndex))
/// 令 currentChapter 恒为 null，即可用 hasPrevChapter/hasNextChapter 直接控制。
class _FakeDataSource implements DataSource {
  /// 字段名不能与 hasPrevChapter()/hasNextChapter() 方法同名，故用私有字段
  _FakeDataSource({
    required this._hasPrevChapter,
    required this._hasNextChapter,
    required this.pageIndex,
  });

  final bool _hasPrevChapter;
  final bool _hasNextChapter;

  @override
  final int pageIndex;

  @override
  void setPageIndex(int index) {}

  @override
  TextChapter? get currentChapter => null;

  @override
  TextChapter? get nextChapter => null;

  @override
  TextChapter? get prevChapter => null;

  @override
  String? get msg => null;

  @override
  bool get isScroll => false;

  @override
  bool hasNextChapter() => _hasNextChapter;

  @override
  bool hasPrevChapter() => _hasPrevChapter;

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {}

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {}

  @override
  void upContent({required bool resetPageOffset}) {}
}
