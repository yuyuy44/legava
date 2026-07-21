import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/helpers/rule_big_data_help.dart';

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
      final book = Book(type: 0);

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
}
