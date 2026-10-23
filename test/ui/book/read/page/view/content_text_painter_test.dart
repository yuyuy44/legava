import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/ui/book/read/page/api/data_source.dart';
import 'package:legava/ui/book/read/page/delegate/page_delegate.dart';
import 'package:legava/ui/book/read/page/view/content_text_view.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_pos.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

import '../../../../../test_helper.dart';

class _FakeDataSource implements DataSource {
  _FakeDataSource({
    this.currentChapter,
    this.nextChapter,
    bool hasNext = false,
    bool isScroll = false,
  }) : _hasNext = hasNext,
       _isScroll = isScroll;

  @override
  int get pageIndex => 0;

  @override
  void setPageIndex(int index) {}

  @override
  final TextChapter? currentChapter;

  @override
  final TextChapter? nextChapter;

  @override
  TextChapter? get prevChapter => null;

  @override
  String? get msg => null;

  final bool _isScroll;
  final bool _hasNext;

  @override
  bool get isScroll => _isScroll;

  @override
  bool hasNextChapter() => _hasNext;

  @override
  bool hasPrevChapter() => false;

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

class _FakeCallBack implements CallBack {
  _FakeCallBack(this.pageFactory);

  @override
  final TextPageFactory pageFactory;

  @override
  int get headerHeight => 0;

  @override
  PageDelegate? get pageDelegate => null;

  @override
  bool get isScroll => false;

  @override
  bool get selectAble => false;

  @override
  bool get previewImageByClick => false;

  @override
  bool get isSelectingSearchResult => false;

  @override
  double get visibleHeight => 0;

  @override
  void upSelectedStart(double x, double y, double top) {}

  @override
  void upSelectedEnd(double x, double y) {}

  @override
  void onImageLongPress(double x, double y, String src) {}

  @override
  void onTextLongPress(TextPos textPos) {}

  @override
  void onButtonClick() {}

  @override
  void onReviewClick({int count = 0, int paragraphNum = 0}) {}

  @override
  void onImageClick(String imageUrl) {}

  @override
  void onCancelSelect() {}

  @override
  bool onLongScreenshotTouchEvent(dynamic event) => false;

  @override
  String getSelectedText() => '';
}

void main() {
  setUp(setUpTestEnv);
  tearDown(tearDownTestEnv);

  final page = TextPage(text: 'body', title: 'Chapter 1');
  final callBack = _FakeCallBack(TextPageFactory(_FakeDataSource()));

  test('ContentTextPainter repaints when scroll mode changes', () {
    ContentTextPainter painter({required bool isScroll}) {
      return ContentTextPainter(
        textPage: page,
        pageOffset: 0,
        isScroll: isScroll,
        callBack: callBack,
      );
    }

    expect(
      painter(isScroll: false).shouldRepaint(painter(isScroll: true)),
      isTrue,
    );
    expect(
      painter(isScroll: true).shouldRepaint(painter(isScroll: false)),
      isTrue,
    );
    expect(
      painter(isScroll: false).shouldRepaint(painter(isScroll: false)),
      isFalse,
    );
  });

  testWidgets('ContentTextView resets pageOffset when scroll mode changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final key = GlobalKey<State<ContentTextView>>();

    Future<void> pump({required bool isScroll}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 400,
            height: 800,
            child: ContentTextView(
              key: key,
              textPage: page,
              isMainView: true,
              isScroll: isScroll,
              callBack: callBack,
            ),
          ),
        ),
      );
    }

    await pump(isScroll: true);

    // 模拟滚动模式停在页内 -100 的位置。
    (key.currentState as dynamic).pageOffset = -100;

    await pump(isScroll: false);

    expect((key.currentState as dynamic).pageOffset, 0);
  });

  testWidgets('scrolling past the last page keeps the current page visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final lastPage = TextPage(text: 'last page', title: 'Chapter 1');
    final chapter = TextChapter(
      chapter: BookChapter(index: 0, title: 'Chapter 1'),
      position: 0,
      title: 'Chapter 1',
      chaptersSize: 1,
      textPages: <TextPage>[lastPage],
    )..isCompleted = true;
    // 下一章“存在”但内容还没加载好：此时 factory.hasNext() 为 true，
    // moveToNext() 却会返回 false，旧逻辑会把当前页整体移出裁剪区。
    final source = _FakeDataSource(
      currentChapter: chapter,
      hasNext: true,
      isScroll: true,
    );
    final callback = _FakeCallBack(TextPageFactory(source));

    final key = GlobalKey<State<ContentTextView>>();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 400,
          height: 800,
          child: ContentTextView(
            key: key,
            textPage: lastPage,
            isMainView: true,
            isScroll: true,
            callBack: callback,
          ),
        ),
      ),
    );

    final state = key.currentState as dynamic;
    final height = (state.textPage as TextPage).height;
    state.pageOffset = -height.toInt() - 100;
    state.scroll(0);

    expect(state.pageOffset, 0);
  });
}
