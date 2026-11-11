import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';
import 'package:legava/view_models/read/page/entities/column/image_column.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';

TextLine line({
  required String text,
  required int paragraphNum,
  required int chapterPosition,
  bool isTitle = false,
  List<ImageColumn> images = const [],
}) {
  return TextLine(
    text: text,
    paragraphNum: paragraphNum,
    chapterPosition: chapterPosition,
    isTitle: isTitle,
    isImage: images.isNotEmpty,
    onlyTextColumn: images.isEmpty,
    textColumns: images,
  );
}

TextChapter chapterOf(List<List<TextLine>> pageLines) {
  final pages = <TextPage>[];
  for (final lines in pageLines) {
    pages.add(
      TextPage(
        index: pages.length,
        text: lines.map((e) => e.text).join(),
        title: '第一章',
        chapterSize: 10,
        chapterIndex: 0,
        textLines: lines,
      ),
    );
  }
  final chapter = TextChapter(
    chapter: null,
    position: 0,
    title: '第一章',
    chaptersSize: 10,
    textPages: pages,
  );
  for (final page in pages) {
    page.textChapter = chapter;
  }
  return chapter;
}

void main() {
  group('buildParagraphItems 段落项构建', () {
    test('同一段跨页的行合并为一个完整段落', () {
      final chapter = chapterOf([
        [
          line(text: '这是第一段的上半', paragraphNum: 1, chapterPosition: 0),
        ],
        [
          line(text: '部分', paragraphNum: 1, chapterPosition: 8),
          line(text: '第二段', paragraphNum: 2, chapterPosition: 10),
        ],
      ]);

      final items = buildParagraphItems(chapter);
      expect(items, hasLength(2));
      expect(items[0].text, '这是第一段的上半部分');
      expect(items[0].chapterPosition, 0);
      expect(items[1].text, '第二段');
      expect(items[1].chapterPosition, 10);
    });

    test('标题与正文拆分为独立段落项', () {
      final chapter = chapterOf([
        [
          line(
            text: '第一章 开端',
            paragraphNum: 0,
            chapterPosition: 0,
            isTitle: true,
          ),
          line(text: '正文内容', paragraphNum: 1, chapterPosition: 6),
        ],
      ]);

      final items = buildParagraphItems(chapter);
      expect(items, hasLength(2));
      expect(items[0].isTitle, isTrue);
      expect(items[0].text, '第一章 开端');
      expect(items[1].isTitle, isFalse);
    });

    test('图片单独成项，且进度位置取其后第一个文本段', () {
      final chapter = chapterOf([
        [
          line(text: '前文', paragraphNum: 1, chapterPosition: 0),
          line(
            text: ' ',
            paragraphNum: 2,
            chapterPosition: 2,
            images: [ImageColumn(imageUrl: 'https://example.com/a.png')],
          ),
          line(text: '后文', paragraphNum: 3, chapterPosition: 3),
        ],
      ]);

      final items = buildParagraphItems(chapter);
      expect(items, hasLength(3));
      expect(items[1].isImage, isTrue);
      expect(items[1].imageSrc, 'https://example.com/a.png');
      expect(items[1].chapterPosition, 2);
      expect(items[1].progressPosition, 3);
      expect(items[1].text, isEmpty);
    });

    test('图片带的 click 参数被解析，src 去掉参数后缀', () {
      final chapter = chapterOf([
        [
          line(
            text: ' ',
            paragraphNum: 1,
            chapterPosition: 0,
            images: [
              ImageColumn(
                imageUrl: 'https://example.com/a.png{"click":"next"}',
              ),
            ],
          ),
        ],
      ]);

      final image = buildParagraphItems(chapter).single;
      expect(image.imageSrc, 'https://example.com/a.png');
      expect(image.imageClick, 'next');
    });

    test('末尾图片的进度位置回落到章节末尾', () {
      final chapter = chapterOf([
        [
          line(text: '正文', paragraphNum: 1, chapterPosition: 0),
          line(
            text: ' ',
            paragraphNum: 2,
            chapterPosition: 2,
            images: [ImageColumn(imageUrl: 'https://example.com/b.png')],
          ),
        ],
      ]);

      final image = buildParagraphItems(chapter).last;
      expect(image.imageSrc, isNotNull);
      expect(image.progressPosition, greaterThanOrEqualTo(2));
    });

    test('空行不产生空白读屏焦点', () {
      final chapter = chapterOf([
        [
          line(text: '   ', paragraphNum: 1, chapterPosition: 0),
          line(text: '有内容', paragraphNum: 2, chapterPosition: 3),
        ],
      ]);
      expect(buildParagraphItems(chapter), hasLength(1));
    });
  });

  group('ParagraphPosition 位置换算', () {
    final chapter = chapterOf([
      [
        line(text: '第一段', paragraphNum: 1, chapterPosition: 0),
        line(text: '第二段', paragraphNum: 2, chapterPosition: 3),
        line(
          text: ' ',
          paragraphNum: 3,
          chapterPosition: 6,
          images: [ImageColumn(imageUrl: 'https://example.com/c.png')],
        ),
        line(text: '第四段', paragraphNum: 4, chapterPosition: 7),
      ],
    ]);

    test('空列表返回 -1', () {
      expect(ParagraphPosition.findItemIndex([], 5), -1);
    });

    test('落在文本段内时命中该段', () {
      final items = buildParagraphItems(chapter);
      expect(ParagraphPosition.findItemIndex(items, 0), 0);
      expect(ParagraphPosition.findItemIndex(items, 2), 0);
      expect(ParagraphPosition.findItemIndex(items, 4), 1);
      expect(ParagraphPosition.findItemIndex(items, 8), 3);
    });

    test('精确落在图片位置时命中图片', () {
      final items = buildParagraphItems(chapter);
      expect(ParagraphPosition.findItemIndex(items, 6), 2);
    });

    test('负位置按 0 处理，越界回退到最后一个起始点之前的段落', () {
      final items = buildParagraphItems(chapter);
      expect(ParagraphPosition.findItemIndex(items, -10), 0);
      expect(ParagraphPosition.findItemIndex(items, 999), 3);
    });

    test('进度沿用分页阅读百分比', () {
      final items = buildParagraphItems(chapter);
      final progress = ParagraphPosition.readProgress(chapter, items.first);
      expect(progress, matches(r'^\d+\.\d+%$'));
    });
  });
}
