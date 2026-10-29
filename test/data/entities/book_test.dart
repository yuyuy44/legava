import 'dart:convert';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/rule_big_data_help.dart';
import 'package:legava/utils/big5_codec.dart';

void main() {
  // 初始化 Flutter binding（用于 path_provider 等平台插件）
  TestWidgetsFlutterBinding.ensureInitialized();

  // 启用内存存储模式（避免文件系统依赖）
  RuleBigDataHelp.enableMemoryStorage();

  group('Book Entity Tests', () {
    test('Book constructor with default values', () {
      final book = Book();

      expect(book.bookUrl, equals(''));
      expect(book.tocUrl, equals(''));
      expect(book.origin, equals('loc_book')); // BookType.localTag
      expect(book.originName, equals(''));
      expect(book.name, equals(''));
      expect(book.author, equals(''));
      expect(book.type, equals(0));
      expect(book.group, equals(0));
      expect(book.canUpdate, isTrue);
    });

    test('Book constructor with custom values', () {
      final book = Book(
        bookUrl: 'https://example.com/book/1',
        name: '测试书籍',
        author: '测试作者',
        origin: 'test_source',
        type: 1,
      );

      expect(book.bookUrl, equals('https://example.com/book/1'));
      expect(book.name, equals('测试书籍'));
      expect(book.author, equals('测试作者'));
      expect(book.origin, equals('test_source'));
      expect(book.type, equals(1));
    });

    test('Book getDisplayCover returns custom cover if available', () {
      final book = Book(
        coverUrl: 'https://example.com/cover.jpg',
        customCoverUrl: 'https://example.com/custom_cover.jpg',
      );

      expect(
        book.getDisplayCover(),
        equals('https://example.com/custom_cover.jpg'),
      );
    });

    test('Book getDisplayCover returns original cover if custom is null', () {
      final book = Book(coverUrl: 'https://example.com/cover.jpg');

      expect(book.getDisplayCover(), equals('https://example.com/cover.jpg'));
    });

    test('Book getDisplayIntro returns custom intro if available', () {
      final book = Book(intro: '原始简介', customIntro: '自定义简介');

      expect(book.getDisplayIntro(), equals('自定义简介'));
    });

    test('Book getUnreadChapterNum calculates correctly', () {
      final book = Book(totalChapterNum: 100, durChapterIndex: 10);

      expect(book.getUnreadChapterNum(), equals(89)); // 100 - 10 - 1
    });

    test('Book getUnreadChapterNum returns 0 when at last chapter', () {
      final book = Book(totalChapterNum: 100, durChapterIndex: 99);

      expect(book.getUnreadChapterNum(), equals(0));
    });

    test('Book putVariable and getVariable for small values', () async {
      final book = Book(bookUrl: 'test://book/1');

      // 存储小变量（< 10000 字符）
      book.putVariable('lastChapter', '第10章');
      book.putVariable('readTime', '2024-01-01');

      // 读取变量
      expect(book.getVariable('lastChapter'), equals('第10章'));
      expect(book.getVariable('readTime'), equals('2024-01-01'));
    });

    test('Book putVariable removes variable when value is empty', () async {
      final book = Book(bookUrl: 'test://book/2');

      // 存储变量
      book.putVariable('temp', 'value');
      expect(book.getVariable('temp'), equals('value'));

      // 删除变量（空字符串）
      book.putVariable('temp', '');
      expect(book.getVariable('temp'), equals(''));
    });

    test('Book putVariable handles large values (>= 10000 chars)', () async {
      final book = Book(bookUrl: 'test://book/3');

      // 创建大变量（15000 字符）
      final largeValue = 'A' * 15000;
      book.putVariable('largeContent', largeValue);

      // 读取大变量
      final result = book.getVariable('largeContent');
      expect(result, equals(largeValue));
      expect(result.length, equals(15000));
    });

    test('Book variableMap is lazy loaded', () {
      final book = Book(
        bookUrl: 'test://book/4',
        variable: '{"key1":"value1","key2":"value2"}',
      );

      // 访问 variableMap 应该解析 JSON
      expect(book.variableMap['key1'], equals('value1'));
      expect(book.variableMap['key2'], equals('value2'));
    });

    test('Book variableMap handles invalid JSON gracefully', () {
      final book = Book(bookUrl: 'test://book/5', variable: 'invalid json');

      // 应该返回空 Map 而不是抛出异常
      expect(book.variableMap, isEmpty);
    });

    test('Book setType uses bitwise OR', () {
      final book = Book();

      book.setType([1, 2, 4]);
      expect(book.type, equals(7)); // 1 | 2 | 4 = 7
    });

    test('Book addType uses bitwise OR', () {
      final book = Book(type: 1);

      book.addType([2, 4]);
      expect(book.type, equals(7)); // 1 | 2 | 4 = 7
    });

    test('Book removeType uses bitwise AND NOT', () {
      final book = Book(type: 7); // 1 | 2 | 4

      book.removeType([2]);
      expect(book.type, equals(5)); // 7 & ~2 = 5
    });

    test('Book isType checks bit flag', () {
      final book = Book(type: 7); // 1 | 2 | 4

      expect(book.isType(1), isTrue);
      expect(book.isType(2), isTrue);
      expect(book.isType(4), isTrue);
      expect(book.isType(8), isFalse);
    });

    test('Book toJson and fromJson preserves data', () {
      final original = Book(
        bookUrl: 'https://example.com/book/6',
        name: '测试书籍',
        author: '测试作者',
        type: 1,
        totalChapterNum: 100,
        durChapterIndex: 10,
      );

      final json = original.toJson();
      final restored = Book.fromJson(json);

      expect(restored.bookUrl, equals(original.bookUrl));
      expect(restored.name, equals(original.name));
      expect(restored.author, equals(original.author));
      expect(restored.type, equals(original.type));
      expect(restored.totalChapterNum, equals(original.totalChapterNum));
      expect(restored.durChapterIndex, equals(original.durChapterIndex));
    });

    test('Book equality based on bookUrl', () {
      final book1 = Book(bookUrl: 'test://book/7', name: 'Book 1');
      final book2 = Book(bookUrl: 'test://book/7', name: 'Book 2');
      final book3 = Book(bookUrl: 'test://book/8', name: 'Book 1');

      expect(book1 == book2, isTrue); // 相同 bookUrl
      expect(book1 == book3, isFalse); // 不同 bookUrl
    });

    test('Book copyWith creates modified copy', () {
      final original = Book(
        bookUrl: 'test://book/9',
        name: '原始名称',
        author: '原始作者',
      );

      final copied = original.copyWith(name: '新名称', totalChapterNum: 100);

      expect(copied.bookUrl, equals(original.bookUrl)); // 未修改
      expect(copied.name, equals('新名称')); // 已修改
      expect(copied.author, equals(original.author)); // 未修改
      expect(copied.totalChapterNum, equals(100)); // 已修改
    });
  });

  group('fileCharset', () {
    // 原项目是 `charset(charset ?: "UTF-8")`，即 JVM 的 Charset.forName，
    // **任意合法编码名都能解析**。
    //
    // 这里曾经用 `Encoding.getByName`，它只认 Dart 内置那几个
    // （utf-8 / latin1 / ascii / system）：GBK 返回 null → 静默降级 UTF-8。
    // 后果是本地 GBK 编码的 txt（中文小说最常见的来源）检测出 charset='GBK'
    // 后仍被按 UTF-8 解码 → 整本乱码；TextFile 里 `charset == gbk` 的分支
    // 也永远走不到，连章节字节长度都会算错。
    // 这组用例就是防它回归。

    test('未设置 charset 时默认 UTF-8', () {
      expect(Book().fileCharset(), utf8);
    });

    test('GBK 家族都解析为 gbk（最容易退化的一条）', () {
      expect(Book(charset: 'GBK').fileCharset(), gbk);
      expect(Book(charset: 'gbk').fileCharset(), gbk);
      expect(Book(charset: 'gb2312').fileCharset(), gbk);
      expect(Book(charset: 'gb18030').fileCharset(), gbk);
    });

    test('UTF-8 的各种写法都解析为 utf-8', () {
      expect(Book(charset: 'UTF-8').fileCharset(), utf8);
      // 注意：'utf8'（无连字符）Charset.getByName 识别不了，靠默认参数兜住
      expect(Book(charset: 'utf8').fileCharset(), utf8);
    });

    test('多字节编码不能退化成 UTF-8', () {
      // 这几类在旧实现里全部会静默变成 utf8
      expect(Book(charset: 'utf-16').fileCharset(), isNot(utf8));
      expect(Book(charset: 'utf-32').fileCharset(), isNot(utf8));
      expect(Book(charset: 'shift_jis').fileCharset(), isNot(utf8));
      expect(Book(charset: 'euc-jp').fileCharset(), isNot(utf8));
    });

    test('未知编码名回退 UTF-8', () {
      expect(Book(charset: 'not-a-charset').fileCharset(), utf8);
    });

    test('big5 解析为 Big5Codec（自带 JDK 导出的码表）', () {
      // charset 包没有实现 big5，legava 自带一张从 JDK 25 导出的码表
      // （见 lib/utils/big5_table.dart），所以这里不再是「回退 UTF-8」。
      // 原项目 Book.kt:175-176 是 Charset.forName("big5")，行为一致。
      expect(Book(charset: 'big5').fileCharset(), isA<Big5Codec>());
      expect(Book(charset: 'BIG5').fileCharset(), isA<Big5Codec>());
    });

    test('big5-hkscs 由 Rust 的 encoding_rs 解码（不再是回退 UTF-8）', () {
      // 以前 charset 包不认识 big5-hkscs，只能静默退化成 UTF-8（整篇乱码）。
      // 现在 encoding_rs 提供 Big5-HKSCS 解码器，比「当 UTF-8 读」正确。
      // 注意：JDK 里 Big5 与 Big5-HKSCS 是两张表，encoding_rs 的 Big5
      // 本身就是 HKSCS 超集，所以这里能覆盖到香港增补字。
      final codec = Book(charset: 'big5-hkscs').fileCharset();
      expect(codec, isNot(utf8));
      // 香港增补字「嘅」（Big5-HKSCS 0x87 0x40 区间）能正确解出
      expect(codec.decode([0x87, 0x40]), isNotEmpty);
    });

    test('Big5 编解码round-trip', () {
      final codec = Book(charset: 'big5').fileCharset();
      const text = '繁體中文測試';
      expect(codec.decode(codec.encode(text)), text);
    });
  });
}
