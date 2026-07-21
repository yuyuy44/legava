/// BookExtensions 单元测试
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/helpers/book/book_extensions.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/constants/book_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  setUpAll(() async {
    await AppConfig.instance.init();
  });

  group('BookExtensions - 类型检查', () {
    test('isLocal - 本地书籍检测', () {
      final book = Book(
        bookUrl: '/path/to/book.txt',
        origin: BookType.localTag,
        originName: 'book.txt',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isLocal, isTrue);
    });

    test('isLocalTxt - TXT文件检测', () {
      final book = Book(
        bookUrl: '/path/to/book.txt',
        origin: BookType.localTag,
        originName: 'book.txt',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isLocalTxt, isTrue);
    });

    test('isEpub - EPUB文件检测', () {
      final book = Book(
        bookUrl: '/path/to/book.epub',
        origin: BookType.localTag,
        originName: 'book.epub',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isEpub, isTrue);
    });

    test('isPdf - PDF文件检测', () {
      final book = Book(
        bookUrl: '/path/to/book.pdf',
        origin: BookType.localTag,
        originName: 'book.pdf',
        name: '测试书籍',
        author: '作者',
        type: BookType.image | BookType.local,
      );

      expect(book.isPdf, isTrue);
    });

    test('isMobi - MOBI文件检测', () {
      final book = Book(
        bookUrl: '/path/to/book.mobi',
        origin: BookType.localTag,
        originName: 'book.mobi',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isMobi, isTrue);
    });

    test('isUmd - UMD文件检测', () {
      final book = Book(
        bookUrl: '/path/to/book.umd',
        origin: BookType.localTag,
        originName: 'book.umd',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isUmd, isTrue);
    });

    test('isImage - 图片类书籍检测', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.image,
      );

      expect(book.isImage, isTrue);
    });

    test('isAudio - 音频类书籍检测', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.audio,
      );

      expect(book.isAudio, isTrue);
    });

    test('isWebFile - Web文件类书籍检测', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.webFile,
      );

      expect(book.isWebFile, isTrue);
    });
  });

  group('BookExtensions - 作者处理', () {
    test('getRealAuthor - 移除"作者："前缀', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者：张三',
        type: BookType.text,
      );

      final result = book.getRealAuthor();
      expect(result.contains('作者'), isFalse);
      expect(result, equals('张三'));
    });

    test('getRealAuthor - 移除"作者 "前缀（空格）', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者 张三',
        type: BookType.text,
      );

      final result = book.getRealAuthor();
      expect(result.contains('作者'), isFalse);
      expect(result, equals('张三'));
    });

    test('getRealAuthor - 无前缀时保持不变', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '张三',
        type: BookType.text,
      );

      expect(book.getRealAuthor(), equals('张三'));
    });

    test('getRealAuthor - 移除末尾的"著"', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '张三 著',
        type: BookType.text,
      );

      final result = book.getRealAuthor();
      expect(result.endsWith('著'), isFalse);
      expect(result, equals('张三'));
    });
  });

  group('BookExtensions - 封面和简介', () {
    test('getDisplayCover - 有自定义封面', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        coverUrl: 'https://example.com/cover.jpg',
        customCoverUrl: 'https://example.com/custom_cover.jpg',
      );

      expect(
        book.getDisplayCover(),
        equals('https://example.com/custom_cover.jpg'),
      );
    });

    test('getDisplayCover - 无自定义封面', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        coverUrl: 'https://example.com/cover.jpg',
        customCoverUrl: null,
      );

      expect(book.getDisplayCover(), equals('https://example.com/cover.jpg'));
    });

    test('getDisplayIntro - 有自定义简介', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        intro: '默认简介',
        customIntro: '自定义简介',
      );

      expect(book.getDisplayIntro(), equals('自定义简介'));
    });

    test('getDisplayIntro - 无自定义简介', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        intro: '默认简介',
        customIntro: null,
      );

      expect(book.getDisplayIntro(), equals('默认简介'));
    });
  });

  group('BookExtensions - 导出文件名', () {
    test('getExportFileName - 基本格式', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者：张三',
        type: BookType.text,
      );

      final fileName = book.getExportFileName('txt');
      expect(fileName.contains('测试书籍'), isTrue);
      expect(fileName.contains('.txt'), isTrue);
    });

    test('getExportFileName - 带序号', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者：张三',
        type: BookType.text,
      );

      final fileName = book.getExportFileName('epub', 2);
      expect(fileName.contains('[2]'), isTrue);
      expect(fileName.contains('.epub'), isTrue);
    });

    test('getExportFileName - 后缀名处理', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      // 验证文件名包含正确的后缀
      final txtFile = book.getExportFileName('txt');
      expect(txtFile.endsWith('.txt'), isTrue);

      final epubFile = book.getExportFileName('epub');
      expect(epubFile.endsWith('.epub'), isTrue);
    });
  });

  group('BookExtensions - updateTo', () {
    test('updateTo - 保留阅读进度', () async {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '旧书名',
        author: '旧作者',
        type: BookType.text,
        durChapterIndex: 5,
        durChapterTitle: '第五章',
        durChapterPos: 100,
        durChapterTime: 1234567890,
      );

      final newBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '新书名',
        author: '新作者',
        type: BookType.text,
        durChapterIndex: 0,
        durChapterTitle: '第一章',
        durChapterPos: 0,
        durChapterTime: 0,
      );

      final updatedBook = await oldBook.updateTo(newBook);

      expect(updatedBook.durChapterIndex, equals(5));
      expect(updatedBook.durChapterTitle, equals('第五章'));
      expect(updatedBook.durChapterPos, equals(100));
      expect(updatedBook.durChapterTime, equals(1234567890));
    });

    test('updateTo - 保留分组和排序', () async {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '旧书名',
        author: '旧作者',
        type: BookType.text,
        group: 1,
        order: 10,
      );

      final newBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '新书名',
        author: '新作者',
        type: BookType.text,
        group: 0,
        order: 0,
      );

      final updatedBook = await oldBook.updateTo(newBook);

      expect(updatedBook.group, equals(1));
      expect(updatedBook.order, equals(10));
    });

    test('updateTo - 保留自定义信息', () async {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '旧书名',
        author: '旧作者',
        type: BookType.text,
        customCoverUrl: 'https://example.com/custom_cover.jpg',
        customIntro: '自定义简介',
        customTag: '自定义标签',
      );

      final newBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '新书名',
        author: '新作者',
        type: BookType.text,
      );

      final updatedBook = await oldBook.updateTo(newBook);

      expect(
        updatedBook.customCoverUrl,
        equals('https://example.com/custom_cover.jpg'),
      );
      expect(updatedBook.customIntro, equals('自定义简介'));
      expect(updatedBook.customTag, equals('自定义标签'));
    });
  });

  group('BookExtensions - isType', () {
    test('isType - 检测单一类型', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      expect(book.isType(BookType.text), isTrue);
      expect(book.isType(BookType.audio), isFalse);
    });

    test('isType - 检测复合类型', () {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      expect(book.isType(BookType.text), isTrue);
      expect(book.isType(BookType.local), isTrue);
      expect(book.isType(BookType.audio), isFalse);
    });
  });
}
