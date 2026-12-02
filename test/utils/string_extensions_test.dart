import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/string_extensions.dart';

void main() {
  group('String Extensions - Null Safety', () {
    test('safeTrim - normal string', () {
      expect('  hello  '.safeTrim(), equals('hello'));
    });

    test('safeTrim - null returns null', () {
      expect((null as String?).safeTrim(), isNull);
    });

    test('safeTrim - empty returns null', () {
      expect(''.safeTrim(), isNull);
    });

    test('safeTrim - whitespace only returns null', () {
      expect('   '.safeTrim(), isNull);
    });
  });

  group('String Extensions - URL/URI Detection', () {
    test('isAbsUrl - valid HTTP URL', () {
      expect('http://example.com'.isAbsUrl(), isTrue);
    });

    test('isAbsUrl - valid HTTPS URL', () {
      expect('https://example.com/path?query=1'.isAbsUrl(), isTrue);
    });

    test('isAbsUrl - relative URL returns false', () {
      expect('/path/to/resource'.isAbsUrl(), isFalse);
    });

    test('isAbsUrl - empty string', () {
      expect(''.isAbsUrl(), isFalse);
    });

    test('isUri - file:// protocol', () {
      expect('file:///path/to/file'.isUri(), isTrue);
    });

    test('isUri - content:// protocol', () {
      expect('content://media/external/images/1'.isUri(), isTrue);
    });

    test('isUri - regular URL returns false', () {
      expect('https://example.com'.isUri(), isFalse);
    });

    test('isContentScheme - content:// returns true', () {
      expect('content://test'.isContentScheme(), isTrue);
    });

    test('isContentScheme - other returns false', () {
      expect('file://test'.isContentScheme(), isFalse);
    });

    test('isDataUrl - valid data URL', () {
      expect('data:image/png;base64,iVBORw0KGgo'.isDataUrl(), isTrue);
    });

    test('isDataUrl - invalid returns false', () {
      expect('https://example.com/image.png'.isDataUrl(), isFalse);
    });
  });

  group('String Extensions - JSON Detection', () {
    test('isJson - valid JSON object', () {
      expect('{"name": "test"}'.isJson(), isTrue);
    });

    test('isJson - valid JSON array', () {
      expect('[1, 2, 3]'.isJson(), isTrue);
    });

    test('isJson - invalid format', () {
      // Note: isJson only checks format (starts/ends with {} or [])
      // It doesn't validate actual JSON syntax
      expect(
        '{invalid}'.isJson(),
        isTrue,
      ); // Format matches, but not valid JSON
      expect('not json'.isJson(), isFalse);
    });

    test('isJson - empty string', () {
      expect(''.isJson(), isFalse);
    });

    test('isJsonObject - valid object', () {
      expect('{"key": "value"}'.isJsonObject(), isTrue);
    });

    test('isJsonObject - array returns false', () {
      expect('[1, 2, 3]'.isJsonObject(), isFalse);
    });

    test('isJsonArray - valid array', () {
      expect('[1, 2, 3]'.isJsonArray(), isTrue);
    });

    test('isJsonArray - object returns false', () {
      expect('{"key": "value"}'.isJsonArray(), isFalse);
    });
  });

  group('String Extensions - XML Detection', () {
    test('isXml - valid XML', () {
      expect('<root><child>text</child></root>'.isXml(), isTrue);
    });

    test('isXml - simple tag', () {
      expect('<div>'.isXml(), isTrue);
    });

    test('isXml - plain text returns false', () {
      expect('Just plain text'.isXml(), isFalse);
    });

    test('isXml - empty string', () {
      expect(''.isXml(), isFalse);
    });
  });

  group('String Extensions - Boolean Check', () {
    test('isTrue - true value', () {
      expect('true'.isTrue(), isTrue);
    });

    test('isTrue - yes value', () {
      expect('yes'.isTrue(), isTrue);
    });

    test('isTrue - false value', () {
      expect('false'.isTrue(), isFalse);
    });

    test('isTrue - no value', () {
      expect('no'.isTrue(), isFalse);
    });

    test('isTrue - zero returns false', () {
      expect('0'.isTrue(), isFalse);
    });

    test('isTrue - non-zero number returns true', () {
      expect('1'.isTrue(), isTrue);
    });

    test('isTrue - empty string with nullIsTrue', () {
      expect(''.isTrue(nullIsTrue: true), isTrue);
    });

    test('isTrue - null with nullIsTrue', () {
      expect((null as String?).isTrue(nullIsTrue: true), isTrue);
    });
  });

  group('String Extensions - Hex Check', () {
    test('isHex - valid hex', () {
      expect('48656c6c6f'.isHex(), isTrue);
    });

    test('isHex - uppercase hex', () {
      expect('ABCDEF'.isHex(), isTrue);
    });

    test('isHex - lowercase hex', () {
      expect('abcdef'.isHex(), isTrue);
    });

    test('isHex - invalid hex', () {
      expect('XYZ123'.isHex(), isFalse);
    });

    test('isHex - empty string', () {
      expect(''.isHex(), isFalse);
    });
  });

  group('String Extensions - Split Operations', () {
    test('splitNotBlank - normal split', () {
      final result = 'a, b, c'.splitNotBlank(',');
      expect(result, equals(['a', 'b', 'c']));
    });

    test('splitNotBlank - filters empty strings', () {
      final result = 'a,,b,,c'.splitNotBlank(',');
      expect(result, equals(['a', 'b', 'c']));
    });

    test('splitNotBlank - trims whitespace', () {
      final result = ' a , b , c '.splitNotBlank(',');
      expect(result, equals(['a', 'b', 'c']));
    });

    test('splitNotBlank - null returns empty list', () {
      final result = (null as String?).splitNotBlank(',');
      expect(result, equals([]));
    });

    test('splitNotBlankRegex - regex split', () {
      final result = 'a,b;c|d'.splitNotBlankRegex(r'[,;|]');
      expect(result, equals(['a', 'b', 'c', 'd']));
    });

    // 原项目 splitNotBlank 是 .map { it.trim() }.filterNot { it.isBlank() }
    // ——**先 trim 再过滤**。写成 .where((s) => s.trim().isNotEmpty) 只拿 trim
    // 判空、留下未 trim 的原串，是 legava 里反复出现的一类错误
    // （getKindList、书源/RSS 分组方法都中过）。
    test('splitNotBlankRegex - 先 trim 再过滤', () {
      expect(' a , b '.splitNotBlankRegex(','), equals(['a', 'b']));
      expect('玄幻, 奇幻'.splitNotBlankRegex(','), equals(['玄幻', '奇幻']));
    });

    test('splitNotBlankByRegex - 与 splitNotBlankRegex 同语义，吃 RegExp', () {
      final re = RegExp(r'[,;，；]');
      expect(' a , b '.splitNotBlankByRegex(re), equals(['a', 'b']));
      expect('玄幻, 奇幻'.splitNotBlankByRegex(re), equals(['玄幻', '奇幻']));
      expect(
        'a,b;c；d，e'.splitNotBlankByRegex(re),
        equals(['a', 'b', 'c', 'd', 'e']),
      );
    });
  });

  // 期望值全部来自本机 JDK 25 的 String.split(regex, limit) 实测（24 组全一致）
  group('splitWithLimit —— 对齐 Kotlin/Java 的 split(limit)', () {
    test('limit > 0：最多切 limit-1 次，最后一段保留剩余原文', () {
      expect(splitWithLimit('a=b=c', '=', 2), equals(['a', 'b=c']));
      expect(splitWithLimit('a=b=c', '=', 1), equals(['a=b=c']));
      expect(splitWithLimit('a,b,,', ',', 3), equals(['a', 'b', ',']));
      expect(splitWithLimit('a b  c', ' ', 3), equals(['a', 'b', ' c']));
    });

    test('limit == 0：丢弃尾部空串（Dart 原生 split 没这个行为）', () {
      expect(splitWithLimit('a,b,,', ',', 0), equals(['a', 'b']));
      expect(splitWithLimit('=a=', '=', 0), equals(['', 'a']));
      // 切出来全是空串时 Java 返回长度 0 的数组
      expect(splitWithLimit(',', ',', 0), equals([]));
    });

    test('limit < 0：保留全部空串（等价于 Dart 原生 split）', () {
      expect(splitWithLimit('a,b,,', ',', -1), equals(['a', 'b', '', '']));
      expect(splitWithLimit('=a=', '=', -1), equals(['', 'a', '']));
      expect(splitWithLimit(',', ',', -1), equals(['', '']));
    });

    test('无匹配时返回原串（Java fastpath）', () {
      expect(splitWithLimit('abc', ',', 0), equals(['abc']));
      expect(splitWithLimit('', ',', 0), equals(['']));
      expect(splitWithLimit('', ',', -1), equals(['']));
    });

    test('limit 足够大时等价于全切', () {
      expect(splitWithLimit('a=b=c', '=', 5), equals(['a', 'b', 'c']));
      expect(splitWithLimit('a,b,,', ',', 4), equals(['a', 'b', '', '']));
    });
  });

  group('String Extensions - Chinese Support', () {
    test('cnCompare - basic comparison', () {
      expect('abc'.cnCompare('def'), lessThan(0));
    });

    test('cnCompare - equal strings', () {
      expect('abc'.cnCompare('abc'), equals(0));
    });

    test('isChinese - contains Chinese', () {
      expect('Hello 世界'.isChinese(), isTrue);
    });

    test('isChinese - no Chinese', () {
      expect('Hello World'.isChinese(), isFalse);
    });

    test('isChinese - only Chinese', () {
      expect('你好世界'.isChinese(), isTrue);
    });
  });

  group('String Extensions - Utility Methods', () {
    test('escapeRegex - escapes special characters', () {
      final escaped = 'hello.world'.escapeRegex();
      expect(escaped, equals('hello\\.world'));
    });

    test('escapeRegex - multiple special chars', () {
      final escaped = 'test[1]+2'.escapeRegex();
      expect(escaped, contains('\\['));
      expect(escaped, contains('\\]'));
      expect(escaped, contains('\\+'));
    });

    test('encodeURI - URL encoding', () {
      final encoded = 'Hello World'.encodeURI();
      expect(encoded, equals('Hello%20World'));
    });

    test('encodeURI - Chinese characters', () {
      final encoded = '你好'.encodeURI();
      expect(encoded, contains('%'));
    });

    test('normalizeFileName - replaces illegal chars', () {
      final normalized = 'file<name>.txt'.normalizeFileName();
      expect(normalized, equals('file_name_.txt'));
    });

    test('normalizeFileName - multiple illegal chars', () {
      final normalized = 'a<b>c:d\\e'.normalizeFileName();
      expect(normalized, contains('_'));
      expect(normalized, isNot(contains('<')));
      expect(normalized, isNot(contains('>')));
    });

    test('memorySize - estimates memory usage', () {
      final size = 'hello'.memorySize();
      // Base 40 + 2 * length
      expect(size, equals(40 + 2 * 5));
    });

    test('memorySize - empty string', () {
      final size = ''.memorySize();
      expect(size, equals(40));
    });

    test('toEditable - returns string or empty', () {
      expect('test'.toEditable(), equals('test'));
    });

    test('toEditable - null returns empty', () {
      expect((null as String?).toEditable(), equals(''));
    });
  });

  group('String Extensions - Edge Cases', () {
    test('Null safety for all methods', () {
      const nullStr = null as String?;

      expect(nullStr.safeTrim(), isNull);
      expect(nullStr.isAbsUrl(), isFalse);
      expect(nullStr.isJson(), isFalse);
      expect(nullStr.splitNotBlank(','), equals([]));
    });

    test('Very long string isJson', () {
      final longJson = '{"data": "${"x" * 1000}"}';
      expect(longJson.isJson(), isTrue);
    });

    test('Whitespace handling in splitNotBlank', () {
      final result = '  a  ,  b  ,  c  '.splitNotBlank(',');
      expect(result, equals(['a', 'b', 'c']));
    });

    test('Unicode in escapeRegex', () {
      final escaped = '你好.世界'.escapeRegex();
      expect(escaped, contains('你好'));
      expect(escaped, contains('\\.'));
    });

    test('Emoji in normalizeFileName', () {
      final normalized = '😀test.txt'.normalizeFileName();
      expect(normalized, equals('😀test.txt')); // Emoji is valid
    });

    test('renameGroupExact matches full members only', () {
      const regex = r'[,;，；]';
      final split = RegExp(regex);
      expect(renameGroupExact('科幻,奇幻', '科幻', '玄幻', split), '奇幻,玄幻');
      expect(renameGroupExact('科幻小说,奇幻', '科幻', '玄幻', split), isNull);
      expect(renameGroupExact('科幻;奇幻，悬疑', '奇幻', '玄幻,仙侠', split), '科幻,悬疑,玄幻,仙侠');
      expect(renameGroupExact('科幻,奇幻', '科幻', null, split), '奇幻');
    });
  });
}
