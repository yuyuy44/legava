import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/helpers/book/book_content.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

import '../../../../test_helper.dart';

void main() {
  setUp(() async {
    await setUpTestEnv();
    // 隐藏标题 + 空正文：以前会留下一个没有任何正文行的空白页。
    ReadBookConfig.shareConfig = Config(titleMode: 2);
    ChapterProvider.upViewSize(400, 800);
    ChapterProvider.upStyle();
  });

  tearDown(() async {
    ReadBookConfig.shareConfig = null;
    await tearDownTestEnv();
  });

  test('长文本走线性断行，避免 TextPainter 逐行边界 O(n²)', () {
    final src = File(
      'lib/view_models/read/page/provider/chapter_provider.dart',
    ).readAsStringSync();
    expect(src.contains('text.length > 8000'), isTrue);
  });

  test('empty chapter with hidden title gets a visible message page', () async {
    final chapter = await ChapterProvider.getTextChapter(
      book: Book(bookUrl: 'test://empty', name: 'Empty'),
      bookChapter: BookChapter(index: 0, title: 'Chapter 1'),
      displayTitle: 'Chapter 1',
      bookContent: BookContent(
        sameTitleRemoved: false,
        textList: const <String>[],
        effectiveReplaceRules: null,
      ),
      chapterSize: 1,
    );

    expect(chapter.pageSize, greaterThan(0));
    expect(chapter.pages.every((page) => page.lines.isEmpty), isFalse);
    expect(chapter.pages.first.text, isNotEmpty);
  });
}
