import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/ui/book/read/page/api/data_source.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

class _FakeDataSource implements DataSource {
  _FakeDataSource({this.msg, this.currentChapter});

  @override
  String? msg;

  @override
  TextChapter? currentChapter;

  @override
  int get pageIndex => 0;

  @override
  void setPageIndex(int index) {}

  @override
  TextChapter? get nextChapter => null;

  @override
  TextChapter? get prevChapter => null;

  @override
  bool get isScroll => false;

  @override
  bool hasNextChapter() => false;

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

TextChapter _chapterWithPage() {
  final page = TextPage(
    text: 'body',
    title: 'Chapter 1',
    textLines: <TextLine>[TextLine()],
  );
  return TextChapter(
    chapter: BookChapter(index: 0, title: 'Chapter 1'),
    position: 0,
    title: 'Chapter 1',
    chaptersSize: 1,
    textPages: <TextPage>[page],
  )..isCompleted = true;
}

void main() {
  test('empty msg must not replace the current chapter with a blank page', () {
    final chapter = _chapterWithPage();
    final dataSource = _FakeDataSource(msg: '', currentChapter: chapter);
    final factory = TextPageFactory(dataSource);

    expect(factory.curPage, same(chapter.getPage(0)));
  });

  test('non-empty msg still takes precedence over chapter content', () {
    final chapter = _chapterWithPage();
    final dataSource = _FakeDataSource(msg: 'loading', currentChapter: chapter);
    final factory = TextPageFactory(dataSource);

    final page = factory.curPage;
    expect(page, isNot(same(chapter.getPage(0))));
    expect(page.isMsgPage, isTrue);
  });
}
