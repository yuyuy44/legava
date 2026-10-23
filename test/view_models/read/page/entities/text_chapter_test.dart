import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';

TextChapter _chapterWithPages(List<TextPage> pages) {
  return TextChapter(
    chapter: BookChapter(index: 3, title: 'Chapter 3'),
    position: 3,
    title: 'Chapter 3',
    chaptersSize: 10,
    textPages: pages,
  );
}

void main() {
  group('TextChapter page back-reference', () {
    test('constructor links every page back to its chapter', () {
      final pages = <TextPage>[
        TextPage(index: 0, text: 'first', title: 'Chapter 3'),
        TextPage(index: 1, text: 'second', title: 'Chapter 3'),
      ];

      final chapter = _chapterWithPages(pages);

      expect(pages[0].textChapter, same(chapter));
      expect(pages[1].textChapter, same(chapter));
    });

    test('addPage also links the page back to its chapter', () {
      final chapter = _chapterWithPages(<TextPage>[]);
      final page = TextPage(index: 0, text: 'added', title: 'Chapter 3');

      chapter.addPage(page);

      expect(page.textChapter, same(chapter));
      expect(chapter.getPage(0), same(page));
    });

    test('emptyTextChapter remains usable without pages', () {
      expect(TextChapter.emptyTextChapter.pageSize, 0);
      expect(TextChapter.emptyTextChapter.isLastIndex(0), isTrue);
    });
  });
}
