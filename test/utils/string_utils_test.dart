import 'package:test/test.dart';
import 'package:legava/utils/string_utils.dart';

void main() {
  group('StringUtils', () {
    group('toFirstCapital', () {
      test('capitalizes first letter', () {
        expect(StringUtils.toFirstCapital('hello'), 'Hello');
      });

      test('empty string returns empty', () {
        expect(StringUtils.toFirstCapital(''), '');
      });

      test('already capitalized', () {
        expect(StringUtils.toFirstCapital('Hello'), 'Hello');
      });

      test('single character', () {
        expect(StringUtils.toFirstCapital('a'), 'A');
      });
    });

    group('halfToFull', () {
      test('converts ASCII space to full-width', () {
        final result = StringUtils.halfToFull(' ');
        expect(result, '\u3000');
      });

      test('converts ASCII letters to full-width', () {
        final result = StringUtils.halfToFull('A');
        expect(result.codeUnitAt(0), 65313); // full-width A
      });

      test('converts digits to full-width', () {
        final result = StringUtils.halfToFull('1');
        expect(result.codeUnitAt(0), 65297); // full-width 1
      });

      test('leaves non-ASCII unchanged', () {
        final result = StringUtils.halfToFull('中文');
        expect(result, '中文');
      });
    });

    group('fullToHalf', () {
      test('converts full-width space to ASCII', () {
        final result = StringUtils.fullToHalf('\u3000');
        expect(result, ' ');
      });

      test('converts full-width letters to ASCII', () {
        final result = StringUtils.fullToHalf('Ａ');
        expect(result, 'A');
      });

      test('round-trip half to full to half', () {
        const original = 'Hello 123';
        final full = StringUtils.halfToFull(original);
        final half = StringUtils.fullToHalf(full);
        expect(half, original);
      });
    });

    group('isContainNumber', () {
      test('string with number returns true', () {
        expect(StringUtils.isContainNumber('abc123'), true);
      });

      test('string without number returns false', () {
        expect(StringUtils.isContainNumber('abcdef'), false);
      });

      test('empty string returns false', () {
        expect(StringUtils.isContainNumber(''), false);
      });
    });

    group('isNumeric', () {
      test('numeric string returns true', () {
        expect(StringUtils.isNumeric('123'), true);
      });

      test('negative number returns true', () {
        expect(StringUtils.isNumeric('-456'), true);
      });

      test('float string returns false', () {
        expect(StringUtils.isNumeric('12.3'), false);
      });

      test('non-numeric returns false', () {
        expect(StringUtils.isNumeric('abc'), false);
      });
    });

    group('wordCountFormat', () {
      test('formats small count', () {
        expect(StringUtils.wordCountFormat(5000), '5000字');
      });

      test('formats large count with 万', () {
        // 原项目是 DecimalFormat("#.#")：不输出多余的 .0
        expect(StringUtils.wordCountFormat(150000), '15万字');
        expect(StringUtils.wordCountFormat(123456), '12.3万字');
      });

      test('zero returns empty', () {
        expect(StringUtils.wordCountFormat(0), '');
      });

      test('negative returns empty', () {
        expect(StringUtils.wordCountFormat(-1), '');
      });

      test('exactly 10000 uses 万', () {
        // wordCountFormat uses > 10000, so 10000 returns '10000字'
        expect(StringUtils.wordCountFormat(10000), '10000字');
      });

      test('10001 uses 万', () {
        expect(StringUtils.wordCountFormat(10001), '1万字');
      });

      test('平局按 HALF_EVEN 取舍（对齐 Java DecimalFormat）', () {
        // 1.25 / 2.25 的 double 是精确值，构成真正的平局 -> 取偶数
        expect(StringUtils.wordCountFormat(12500), '1.2万字');
        expect(StringUtils.wordCountFormat(22500), '2.2万字');
        // 1.05 / 1.45 的 double 精确值略偏离中点，不构成平局 -> 按最近值
        expect(StringUtils.wordCountFormat(10500), '1.1万字');
        expect(StringUtils.wordCountFormat(14500), '1.4万字');
      });

      test('大字数按单精度运算（对齐原项目 words * 1.0f）', () {
        // 39850499 转单精度后为 39850500，/10000 = 3985.05（精确值略大于中点）
        expect(StringUtils.wordCountFormat(39850499), '3985.1万字');
        expect(StringUtils.wordCountFormat(123456789), '12345.7万字');
      });
    });

    group('wordCountFormatFromString', () {
      test('numeric string', () {
        expect(StringUtils.wordCountFormatFromString('5000'), '5000字');
      });

      test('non-numeric string returns as-is', () {
        expect(StringUtils.wordCountFormatFromString('约10万字'), '约10万字');
      });

      test('null returns empty', () {
        expect(StringUtils.wordCountFormatFromString(null), '');
      });

      test('empty returns empty', () {
        expect(StringUtils.wordCountFormatFromString(''), '');
      });
    });

    group('trim', () {
      test('trims leading and trailing spaces', () {
        expect(StringUtils.trim('  hello  '), 'hello');
      });

      test('empty string returns empty', () {
        expect(StringUtils.trim(''), '');
      });

      test('no trimming needed', () {
        expect(StringUtils.trim('hello'), 'hello');
      });
    });

    group('md5Encode', () {
      test('encodes string to MD5', () {
        final result = StringUtils.md5Encode('hello');
        expect(result, isNotEmpty);
        expect(result.length, 32);
      });

      test('consistent results', () {
        final r1 = StringUtils.md5Encode('test');
        final r2 = StringUtils.md5Encode('test');
        expect(r1, r2);
      });

      test('different inputs produce different hashes', () {
        final r1 = StringUtils.md5Encode('test1');
        final r2 = StringUtils.md5Encode('test2');
        expect(r1, isNot(equals(r2)));
      });
    });

    group('base64Encode / base64Decode', () {
      test('encode and decode round-trip', () {
        const original = 'Hello, 世界!';
        final encoded = StringUtils.base64Encode(original);
        final decoded = StringUtils.base64Decode(encoded);
        expect(decoded, original);
      });

      test('encode produces different output', () {
        const original = 'test';
        final encoded = StringUtils.base64Encode(original);
        expect(encoded, isNot(equals(original)));
      });
    });

    group('isEmpty / isNotEmpty', () {
      test('isEmpty with null', () {
        expect(StringUtils.isEmpty(null), true);
      });

      test('isEmpty with empty string', () {
        expect(StringUtils.isEmpty(''), true);
      });

      test('isEmpty with whitespace', () {
        expect(StringUtils.isEmpty('   '), true);
      });

      test('isEmpty with content', () {
        expect(StringUtils.isEmpty('hello'), false);
      });

      test('isNotEmpty with content', () {
        expect(StringUtils.isNotEmpty('hello'), true);
      });
    });

    group('truncate', () {
      test('short string not truncated', () {
        expect(StringUtils.truncate('hello', 10), 'hello');
      });

      test('long string truncated with suffix', () {
        expect(StringUtils.truncate('hello world', 5), 'hello...');
      });

      test('custom suffix', () {
        expect(StringUtils.truncate('hello world', 5, suffix: '…'), 'hello…');
      });
    });

    group('camelToSnake', () {
      test('converts camelCase', () {
        expect(StringUtils.camelToSnake('bookUrl'), 'book_url');
      });

      test('converts multiple capitals', () {
        expect(StringUtils.camelToSnake('bookSourceUrl'), 'book_source_url');
      });

      test('already snake_case', () {
        expect(StringUtils.camelToSnake('book_url'), 'book_url');
      });
    });

    group('snakeToCamel', () {
      test('converts snake_case', () {
        expect(StringUtils.snakeToCamel('book_url'), 'bookUrl');
      });

      test('converts multiple underscores', () {
        expect(StringUtils.snakeToCamel('book_source_url'), 'bookSourceUrl');
      });

      test('already camelCase', () {
        expect(StringUtils.snakeToCamel('bookUrl'), 'bookUrl');
      });
    });

    group('escapeRegex', () {
      test('escapes special characters', () {
        final result = StringUtils.escapeRegex(r'test\.pattern');
        expect(result, contains(r'\\'));
      });

      test('no special characters', () {
        expect(StringUtils.escapeRegex('hello'), 'hello');
      });
    });

    group('stringToInt', () {
      test('parses Arabic numerals', () {
        expect(StringUtils.stringToInt('42'), 42);
      });

      test('parses Chinese number 一', () {
        expect(StringUtils.stringToInt('一'), 1);
      });

      test('parses Chinese number 十', () {
        expect(StringUtils.stringToInt('十'), 10);
      });

      test('parses Chinese number 二十', () {
        // 算法从左到右处理: 二=2(tmp), 十=10 → result+=10*2=20
        // 与原项目 chineseNumToInt 一致
        expect(StringUtils.stringToInt('二十'), 20);
      });

      test('parses Chinese number 三十五', () {
        // 三=3(tmp), 十=10 → result+=10*3=30; 五=5(tmp) → result+tmp=35
        expect(StringUtils.stringToInt('三十五'), 35);
      });

      test('empty string returns 0', () {
        // 空字符串: int.tryParse 失败, chineseNumToInt 返回 0+0+0=0
        // 与原项目一致
        expect(StringUtils.stringToInt(''), 0);
      });

      test('non-numeric returns -1', () {
        expect(StringUtils.stringToInt('abc'), -1);
      });
    });

    group('replaceWithRegex', () {
      test('replaces matching pattern', () {
        final result = StringUtils.replaceWithRegex('hello123world', r'\d+', 'X');
        expect(result, 'helloXworld');
      });

      test('no match returns original', () {
        final result = StringUtils.replaceWithRegex('hello', r'\d+', 'X');
        expect(result, 'hello');
      });

      test('invalid regex returns original', () {
        final result = StringUtils.replaceWithRegex('hello', '[invalid', 'X');
        expect(result, 'hello');
      });
    });

    group('gzipCompress / gzipUncompress', () {
      test('compress and uncompress round-trip', () {
        const original = 'Hello, World! 这是一个测试字符串。';
        final compressed = StringUtils.gzipCompress(original);
        expect(compressed, isNotNull);
        final decompressed = StringUtils.gzipUncompress(compressed!);
        expect(decompressed, original);
      });

      test('empty string returns empty', () {
        final result = StringUtils.gzipCompress('');
        expect(result, '');
      });
    });

    group('randomString', () {
      test('generates string of specified length', () {
        final result = StringUtils.randomString(10);
        expect(result.length, 10);
      });

      test('generates different strings', () {
        final r1 = StringUtils.randomString(20);
        final r2 = StringUtils.randomString(20);
        expect(r1, isNot(equals(r2)));
      });

      test('zero length returns empty', () {
        final result = StringUtils.randomString(0);
        expect(result, '');
      });
    });

    group('safeGet', () {
      test('returns value when not null', () {
        expect(StringUtils.safeGet('hello'), 'hello');
      });

      test('returns default when null', () {
        expect(StringUtils.safeGet(null), '');
      });

      test('returns custom default', () {
        expect(StringUtils.safeGet(null, defaultValue: 'default'), 'default');
      });
    });

    group('repeat', () {
      test('repeats string', () {
        expect(StringUtils.repeat('ab', 3), 'ababab');
      });

      test('zero times returns empty', () {
        expect(StringUtils.repeat('ab', 0), '');
      });

      test('negative times returns empty', () {
        expect(StringUtils.repeat('ab', -1), '');
      });
    });
  });
}
