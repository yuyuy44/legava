import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/view_models/read_book.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/ui/book/read/page/page_view.dart' show PageViewState;
import 'package:legava/ui/book/read/page/view/content_text_view.dart';
import 'package:legava/ui/book/read/page/read_view.dart';

import '../../../test_helper.dart';

/// 阅读页安全网。
///
/// 此前回归：进入阅读页一直显示「数据加载中」，根因是 `ReadBookActivity` /
/// `ReadView` 的订阅被改成 `ref.read`，内容就绪后没有任何订阅触发重建，
/// `curPageWidget` 停留在首次构建的空 TextPage。修复后必须保持 `ref.watch`
/// （见 read_book_activity.dart:159-165、read_view.dart:1161 注释）。
///
/// 说明：三个用例分别覆盖
///   - 测试1 加载分支（`CircularProgressIndicator` 可构建）；
///   - 测试2 用极小 Consumer 复刻订阅契约，验证 `ref.watch` 能驱动重建；
///   - 测试3 真实 `ReadView` 内容就绪分支（单帧 pump + 内存库，渲染 ContentTextView，
///     加载指示消失），直接守护「卡在数据加载中」不再回归。
/// 全局依赖初始化与 ProviderContainer 桩由 `../test_helper.dart` 统一提供。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(setUpTestEnv);

  tearDown(tearDownTestEnv);

  testWidgets(
    '阅读页：未初始化时显示加载指示（ReadView 加载分支可构建）',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = makeReadBookContainer();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ReadView(callBack: _FakeCallBack())),
        ),
      );

      // 未初始化：ReadView 应渲染加载指示且不应抛错
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // 释放排版期间的墨迹测量超时定时器（ChapterProvider 600ms 上限）。
      // 测试环境没有真实光栅化，测量不会完成，只剩该超时兜底；不推进时间
      // 就会留下 pending Timer，被框架判为「树已销毁仍有定时器」。
      // 生产环境超时到点即走 TimeoutException 分支释放，无泄漏。
      await tester.pump(const Duration(milliseconds: 700));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    '阅读页契约：watch(readBookProvider) 在内容就绪时驱动 UI 重建',
    (tester) async {
      // 复刻 ReadView 的订阅契约：ref.watch(readBookProvider.select(isInitFinish))。
      // 若改为 ref.read，状态变更不会触发重建，加载指示将一直停留 —— 正是此前回归。
      final container = makeReadBookContainer();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(home: _ReadinessWidget()),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      container.read(readBookProvider.notifier).state = ReadBookState(
        isInitFinish: true,
        book: Book(bookUrl: 'test-url'),
        curTextChapter: TextChapter.emptyTextChapter,
      );
      await tester.pump();

      // 加载指示消失且内容文本出现：说明 watch 驱动了重建
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('CONTENT_READY'), findsOneWidget);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    '阅读页：内容就绪后渲染内容页（加载指示消失，防「数据加载中」回归）',
    (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final container = makeReadBookContainer();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ReadView(callBack: _FakeCallBack())),
        ),
      );

      // 送入「内容就绪」状态：此前回归正是卡在“数据加载中”，因为订阅用了 ref.read
      container.read(readBookProvider.notifier).state = ReadBookState(
        isInitFinish: true,
        book: Book(bookUrl: 'test-url'),
        curTextChapter: TextChapter.emptyTextChapter,
      );
      // 单帧 pump：不等待动画/排版 settle，避免测试卡死
      await tester.pump();

      // 加载指示已消失 —— 证明 watch 驱动了重建，UI 不再停留在「数据加载中」
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // 阅读页主体（内容页）已渲染
      expect(find.byType(ContentTextView), findsWidgets);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );
}

/// 复刻「阅读页加载门控」的最小 Consumer 契约。
class _ReadinessWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(readBookProvider.select((s) => s.isInitFinish));
    if (!ready) return const Center(child: CircularProgressIndicator());
    return const Center(child: Text('CONTENT_READY'));
  }
}

/// 实现 ReadViewCallBack 全部抽象成员的无操作桩。
class _FakeCallBack implements ReadViewCallBack {
  const _FakeCallBack();
  @override
  void showActionMenu() {}

  @override
  void addBookmark() {}

  @override
  void changeReplaceRuleState() {}

  @override
  void openChapterList() {}

  @override
  void openSearchActivity(String? keyword) {}

  @override
  void sureNewProgress(dynamic progress) {}

  @override
  void showTextActionMenu(Rect selectionRect) {}

  @override
  void onManualHighlightTap(BookHighlight highlight) {}

  @override
  void onHighlightRuleTap(int ruleId) {}

  @override
  void toggleBookmark() {}

  @override
  void upSystemUiVisibility() {}

  @override
  void screenOffTimerStart() {}

  @override
  void autoPageStop() {}

  @override
  void Function()? get showContentEditDialog => null;

  @override
  void onImageLongPress(double x, double y, String src) {}

  @override
  bool hasPrevChapter() => false;

  @override
  bool hasNextChapter() => false;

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
  String? get msg => null;

  @override
  PageViewState? get prevPage => null;

  @override
  PageViewState? get curPage => null;

  @override
  PageViewState? get nextPage => null;

  @override
  void loadContent(
    int chapterIndex, {
    required bool upContent,
    required bool resetPageOffset,
    bool forceReload = false,
  }) {}

  @override
  int get durChapterIndex => 0;
}
