import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_aloud_highlight.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 移植上游 ParagraphSpeechQueueTest / ParagraphAloudHighlightTest，
/// 逐条校验切块、坐标换算、过滤与导航行为一致。
void main() {
  ParagraphItem text(String id, String content, int position) => ParagraphItem(
    id: id,
    text: content,
    chapterPosition: position,
    positionRanges: <ParagraphPositionRange>[
      ParagraphPositionRange(0, content.length, position),
    ],
  );

  ParagraphItem image(String id, int position, {String caption = ''}) =>
      ParagraphItem(
        id: id,
        text: caption,
        imageSrc: 'image.png',
        chapterPosition: position,
      );

  group('ParagraphSpeechQueue.build', () {
    test('图片不进队列，前后正文的坐标保持 canonical', () {
      final before = text('before', '图前文字', 100);
      final after = text('after', '图后文字', 117);
      final queue = ParagraphSpeechQueue.build(
        <ParagraphItem>[before, image('image', 104), after],
        0x7FFFFFFF,
      );
      expect(queue.map((e) => e.item.id), <String>['before', 'after']);
      expect(queue.map((e) => e.chapterPosition), <int>[100, 117]);
    });

    test('长段优先在句末切块，同一显示项的 chunk 拼接后等于原文', () {
      final item = text('long', '第一句。第二句很长很长很长。', 50);
      final queue = ParagraphSpeechQueue.build(<ParagraphItem>[item], 7);
      expect(queue.first.text, '第一句。');
      expect(queue.map((e) => e.text).join(), item.text);
      expect(queue.every((e) => e.text.length <= 7 && e.item.id == 'long'),
          isTrue);
      expect(
        queue.map((e) => e.chapterPosition),
        <int>[50, 54, 61],
      );
    });

    test('切块不拆 emoji 代理对', () {
      final item = text('emoji', '甲😀乙😀丙', 0);
      final queue = ParagraphSpeechQueue.build(<ParagraphItem>[item], 2);
      expect(queue.map((e) => e.text).join(), item.text);
      expect(queue.every((e) => e.text.length <= 2), isTrue);
      expect(
        queue.every(
          (e) =>
              !_isHighSurrogate(e.text.codeUnitAt(e.text.length - 1)) &&
              !_isLowSurrogate(e.text.codeUnitAt(0)),
        ),
        isTrue,
      );
    });

    test('空白/纯标点项与静音 chunk 不留尾巴', () {
      final tail = text('tail', '正文。。。。。。。。', 0);
      final queue = ParagraphSpeechQueue.build(
        <ParagraphItem>[
          text('blank', '  ', 0),
          text('symbols', '！！', 2),
          tail,
        ],
        4,
      );
      expect(queue.map((e) => e.item.id), <String>['tail']);
      expect(queue.single.text, '正文。。');
    });

    test('图片带说明文字也整体跳过', () {
      final queue = ParagraphSpeechQueue.build(
        <ParagraphItem>[image('image', 11, caption: '图片说明')],
        100,
      );
      expect(queue, isEmpty);
    });

    test('maxInputLength < 2 抛错（上游 require）', () {
      expect(
        () => ParagraphSpeechQueue.build(<ParagraphItem>[text('a', '正文', 0)], 1),
        throwsArgumentError,
      );
    });
  });

  group('ParagraphSpeechQueue.buildPrefetch', () {
    test('按可读显示项计数，保留标题与播放顺序', () {
      final title = ParagraphItem(
        id: 'title',
        text: '下一章标题',
        chapterPosition: 0,
        isTitle: true,
        positionRanges: const <ParagraphPositionRange>[
          ParagraphPositionRange(0, 5, 0),
        ],
      );
      final before = text('before', '图前文字', 7);
      final after = text('after', '图后文字', 29);
      final queue = ParagraphSpeechQueue.buildPrefetch(
        <ParagraphItem>[
          title,
          text('blank', '  ', 5),
          text('punctuation', '……！！！', 5),
          before,
          image('image', 11, caption: '图片说明'),
          after,
          text('excluded', '不在预下载范围内', 33),
        ],
        4,
        itemLimit: 3,
      );
      expect(
        queue.map((e) => e.item.id).toSet(),
        <String>{'title', 'before', 'after'},
      );
      expect(queue.last.text, '图后文字');
      expect(queue.last.chapterPosition, 29);
    });

    test('第 10 个显示项的所有 chunk 都保留，不下载第 11 项', () {
      final firstNine = List<ParagraphItem>.generate(
        9,
        (i) => text('item${i + 1}', '第${i + 1}段正文', (i + 1) * 10),
      );
      final tenth = text('long', '长段正文' * 15, 100);
      final eleventh = text('eleventh', '下一段正文', 200);
      final queue = ParagraphSpeechQueue.buildPrefetch(
        <ParagraphItem>[...firstNine, tenth, eleventh],
        4,
      );
      expect(queue.map((e) => e.item.id).toSet().length, 10);
      expect(queue.any((e) => e.item.id == 'eleventh'), isFalse);
      final longChunks = queue.where((e) => e.item.id == 'long').toList();
      expect(longChunks.length, greaterThan(10));
      expect(longChunks.map((e) => e.text).join(), tenth.text);
    });

    test('短章的预取结果与播放队列完全一致', () {
      final items = <ParagraphItem>[
        ParagraphItem(
          id: 'title',
          text: '短章标题',
          chapterPosition: 0,
          isTitle: true,
          positionRanges: const <ParagraphPositionRange>[
            ParagraphPositionRange(0, 4, 0),
          ],
        ),
        text('body', '第一句。甲😀乙😀丙。第二句正文。', 10),
        text('silent', '。。。', 30),
        image('image', 33),
      ];
      expect(
        ParagraphSpeechQueue.buildPrefetch(items, 7),
        ParagraphSpeechQueue.build(items, 7),
      );
    });

    test('零上限与全静音章节返回空', () {
      expect(
        ParagraphSpeechQueue.buildPrefetch(
          <ParagraphItem>[text('body', '正文', 0)],
          4,
          itemLimit: 0,
        ),
        isEmpty,
      );
      expect(
        ParagraphSpeechQueue.buildPrefetch(
          <ParagraphItem>[text('symbols', '。。。', 0), image('image', 4)],
          4,
        ),
        isEmpty,
      );
    });
  });

  group('ParagraphSpeechQueue.adjacentItemStart', () {
    test('跳过同段其它 chunk，回到完整显示项的第一个 chunk', () {
      final items = <ParagraphItem>[
        text('first', '甲段正文' * 4, 0),
        image('image', 20),
        text('second', '乙段正文' * 4, 30),
        text('third', '丙段正文', 60),
      ];
      final queue = ParagraphSpeechQueue.build(items, 4);
      final middleOfSecond =
          queue.indexWhere((e) => e.item.id == 'second') + 2;
      final previous = ParagraphSpeechQueue.adjacentItemStart(
        queue,
        middleOfSecond,
        false,
      );
      final next = ParagraphSpeechQueue.adjacentItemStart(
        queue,
        middleOfSecond,
        true,
      );
      expect(previous, 0);
      expect(queue[previous!].item.id, 'first');
      expect(queue[previous].textStart, 0);
      expect(queue[next!].item.id, 'third');
      expect(queue[next].textStart, 0);
      expect(
        ParagraphSpeechQueue.adjacentItemStart(queue, 0, false),
        isNull,
      );
      expect(
        ParagraphSpeechQueue.adjacentItemStart(queue, queue.length - 1, true),
        isNull,
      );
      expect(
        ParagraphSpeechQueue.adjacentItemStart(<ParagraphSpeechItem>[], 0, true),
        isNull,
      );
    });
  });

  group('ParagraphItem.canonicalPositionAt', () {
    test('无区间时返回段起点（上游兼容路径）', () {
      const item = ParagraphItem(id: 'a', text: '正文', chapterPosition: 30);
      expect(item.canonicalPositionAt(0), 30);
      expect(item.canonicalPositionAt(1), 30);
    });

    test('跨页断层按区间还原章内坐标', () {
      const item = ParagraphItem(
        id: 'a',
        text: '甲段乙段',
        chapterPosition: 10,
        positionRanges: <ParagraphPositionRange>[
          ParagraphPositionRange(0, 2, 10),
          ParagraphPositionRange(2, 4, 100),
        ],
      );
      expect(item.canonicalPositionAt(0), 10);
      expect(item.canonicalPositionAt(1), 11);
      expect(item.canonicalPositionAt(2), 100);
      expect(item.canonicalPositionAt(3), 101);
      // 上游无命中且越过末区间时选末区间，偏移按区间长度 clamp，
      // 因此得到 chapterStart + length = 102（不是 101）。
      expect(item.canonicalPositionAt(4), 102);
    });
  });

  group('ParagraphAloudHighlight.textStart', () {
    const book = 'book://1';
    const chapter = 'chapter://1';

    test('章节不匹配时不参与高亮', () {
      const highlight = ParagraphAloudHighlight(
        bookUrl: book,
        chapterUrl: chapter,
        itemId: 'a',
        chapterPosition: 12,
      );
      expect(highlight.matchesChapter(book, chapter), isTrue);
      expect(highlight.matchesChapter(book, 'chapter://2'), isFalse);
    });

    test('无区间时用「游标 - 段起点」换算段内偏移', () {
      const item = ParagraphItem(id: 'a', text: '甲乙丙丁', chapterPosition: 10);
      const highlight = ParagraphAloudHighlight(
        bookUrl: book,
        chapterUrl: chapter,
        itemId: 'a',
        chapterPosition: 12,
      );
      expect(highlight.textStart(item), 2);
    });

    test('有区间时按 range.chapterStart 换算', () {
      const item = ParagraphItem(
        id: 'a',
        text: '甲段乙段',
        chapterPosition: 10,
        positionRanges: <ParagraphPositionRange>[
          ParagraphPositionRange(0, 2, 10),
          ParagraphPositionRange(2, 4, 100),
        ],
      );
      const highlight = ParagraphAloudHighlight(
        bookUrl: book,
        chapterUrl: chapter,
        itemId: 'a',
        chapterPosition: 101,
      );
      expect(highlight.textStart(item), 3);
    });

    test('越界 / 负位置 / 图片 / 非当前项返回 null', () {
      const item = ParagraphItem(id: 'a', text: '甲乙', chapterPosition: 10);
      const pic = ParagraphItem(
        id: 'a',
        text: '',
        imageSrc: 'x.png',
        chapterPosition: 10,
      );
      ParagraphAloudHighlight at(int position, [String id = 'a']) =>
          ParagraphAloudHighlight(
            bookUrl: book,
            chapterUrl: chapter,
            itemId: id,
            chapterPosition: position,
          );
      expect(at(-1).textStart(item), isNull);
      expect(at(9).textStart(item), isNull);
      expect(at(12).textStart(item), isNull);
      expect(at(10).textStart(pic), isNull);
      expect(at(10, 'other').textStart(item), isNull);
    });

    test('落在 emoji 低代理项时回退一位，保持字形完整', () {
      const item = ParagraphItem(
        id: 'a',
        text: '甲😀乙',
        chapterPosition: 0,
        positionRanges: <ParagraphPositionRange>[
          ParagraphPositionRange(0, 4, 0),
        ],
      );
      // '甲😀乙' 的 UTF-16: 甲(0) 高代理(1) 低代理(2) 乙(3)
      final highlight = ParagraphAloudHighlight(
        bookUrl: book,
        chapterUrl: chapter,
        itemId: 'a',
        chapterPosition: 2,
      );
      expect(highlight.textStart(item), 1);
    });
  });
}

bool _isHighSurrogate(int codeUnit) => codeUnit >= 0xD800 && codeUnit <= 0xDBFF;
bool _isLowSurrogate(int codeUnit) => codeUnit >= 0xDC00 && codeUnit <= 0xDFFF;
