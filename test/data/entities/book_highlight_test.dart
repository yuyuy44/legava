import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  BookHighlight mark({
    int chapterPos = 0,
    int chapterPosEnd = 0,
    int layoutTitleLength = BookHighlight.unknownTitleLength,
  }) =>
      BookHighlight(
        time: 1,
        chapterPos: chapterPos,
        chapterPosEnd: chapterPosEnd,
        layoutTitleLength: layoutTitleLength,
      );

  group('位置换算', () {
    test('未知标题长度时用当前长度', () {
      final m = mark(chapterPos: 10, chapterPosEnd: 20);
      expect(m.bodyStart(4), 6);
      expect(m.bodyEnd(4), 16);
    });

    test('已钉住标题长度时忽略当前长度', () {
      // 钉住 5 之后，即使当前标题长度变成 4，换算仍用 5
      final m = mark(chapterPos: 10, chapterPosEnd: 20, layoutTitleLength: 5);
      expect(m.bodyStart(4), 5);
      expect(m.bodyEnd(4), 15);
    });

    test('结果为负时收敛到 0', () {
      final m = mark(chapterPos: 3, chapterPosEnd: 3);
      expect(m.bodyStart(10), 0);
      expect(m.bodyEnd(10), 0);
    });

    test('当前长度为负时按 0 处理', () {
      final m = mark(chapterPos: 7, chapterPosEnd: 9);
      expect(m.bodyStart(-1), 7);
      expect(m.bodyEnd(-1), 9);
    });
  });

  group('pinLayoutTitleLength', () {
    test('首次记录返回 true', () {
      final m = mark();
      expect(m.pinLayoutTitleLength(12), isTrue);
      expect(m.layoutTitleLength, 12);
    });

    test('已记录则不再改写，返回 false', () {
      final m = mark(layoutTitleLength: 12);
      expect(m.pinLayoutTitleLength(30), isFalse);
      expect(m.layoutTitleLength, 12, reason: '标题长度是创建时的事实，不能改');
    });

    test('当前长度为负时不记录', () {
      final m = mark();
      expect(m.pinLayoutTitleLength(-1), isFalse);
      expect(m.layoutTitleLength, BookHighlight.unknownTitleLength);
    });
  });

  group('bindLegacyOwner', () {
    test('仅补齐空白字段', () {
      final m = BookHighlight(time: 1, chapterUrl: '已有章节');
      m.bindLegacyOwner('书A', '章B');
      expect(m.bookUrl, '书A');
      expect(m.chapterUrl, '已有章节', reason: '已有值不能被覆盖');
    });
  });

  group('样式', () {
    test('applyStyle 写入并可读回', () {
      final m = BookHighlight(time: 1);
      m.applyStyle(const HighlightStyle(bold: true));
      expect(m.styleObj().bold, isTrue);
    });

    test('空样式返回默认', () {
      expect(BookHighlight(time: 1).styleObj(), const HighlightStyle());
    });

    test('坏 JSON 不抛异常', () {
      expect(
        (BookHighlight(time: 1)..style = '{oops').styleObj(),
        const HighlightStyle(),
      );
    });

    test('解析结果被缓存', () {
      final m = BookHighlight(time: 1);
      m.applyStyle(const HighlightStyle(bold: true));
      expect(identical(m.styleObj(), m.styleObj()), isTrue);
    });
  });

  group('JSON', () {
    test('往返一致', () {
      final m = BookHighlight(
        time: 42,
        bookUrl: 'u',
        chapterUrl: 'c',
        bookName: 'n',
        bookAuthor: 'a',
        chapterIndex: 3,
        chapterPos: 10,
        chapterPosEnd: 20,
        layoutTitleLength: 5,
        chapterName: 'ch',
        bookText: 'text',
        note: 'note',
      );
      final restored = BookHighlight.fromJson(
        jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>,
      );
      expect(restored.toJson(), m.toJson());
    });

    test('缺失字段有默认值', () {
      final m = BookHighlight.fromJson({});
      expect(m.layoutTitleLength, BookHighlight.unknownTitleLength);
      expect(m.bookUrl, '');
    });
  });

  group('相等性', () {
    test('按 time 判定', () {
      expect(BookHighlight(time: 1), BookHighlight(time: 1));
      expect(BookHighlight(time: 1) == BookHighlight(time: 2), isFalse);
    });
  });
}
