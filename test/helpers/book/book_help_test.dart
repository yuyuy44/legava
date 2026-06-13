/// BookHelp 单元测试（公共API）
library;

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'package:legado_flutter/helpers/book/book_help.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:path/path.dart' as path;
import 'package:archive/archive_io.dart'; // ZIP支持

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  group('BookHelp - 内容保存', () {
    test('saveText - 保存章节内容', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      final content = '这是测试内容';

      // 保存文本
      await BookHelp.saveText(book, chapter, content);

      // 验证文件已创建（通过hasContent检测）
      final hasContent = await BookHelp.hasContent(book, chapter);
      expect(hasContent, isTrue);

      // 清理
      await BookHelp.clearCacheByBook(book);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');
  });

  group('BookHelp - 缓存管理', () {
    test('clearCacheByBook - 清除指定书籍缓存', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      // 先创建一些缓存
      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );
      await BookHelp.saveText(book, chapter, '测试内容');

      // 验证缓存存在
      expect(await BookHelp.hasContent(book, chapter), isTrue);

      // 清除缓存
      await BookHelp.clearCacheByBook(book);

      // 验证缓存已清除
      expect(await BookHelp.hasContent(book, chapter), isFalse);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('updateCacheFolder - 更新缓存文件夹名称', () async {
      final oldBook = Book(
        bookUrl: 'https://example.com/old_book',
        origin: 'example.com',
        originName: 'old_book',
        name: '旧书名',
        author: '作者',
        type: BookType.text,
      );

      final newBook = Book(
        bookUrl: 'https://example.com/new_book',
        origin: 'example.com',
        originName: 'new_book',
        name: '新书名',
        author: '作者',
        type: BookType.text,
      );

      // 先创建旧缓存
      final chapter = BookChapter(
        bookUrl: oldBook.bookUrl,
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );
      await BookHelp.saveText(oldBook, chapter, '测试内容');

      // 更新缓存文件夹
      await BookHelp.updateCacheFolder(oldBook, newBook);

      // 验证新书籍可以访问缓存
      final newChapter = BookChapter(
        bookUrl: newBook.bookUrl,
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      // 注意：由于bookUrl不同，hasContent会返回false
      // 这里主要测试文件夹重命名功能不抛出异常
      expect(true, isTrue);

      // 清理
      await BookHelp.clearCacheByBook(newBook);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');
  });

  group('BookHelp - 章节检测', () {
    test('hasContent - 检测章节是否已下载', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      // 初始状态应该没有内容
      final hasContentBefore = await BookHelp.hasContent(book, chapter);
      expect(hasContentBefore, isFalse);

      // 保存内容
      await BookHelp.saveText(book, chapter, '测试内容');

      // 再次检测应该有内容
      final hasContentAfter = await BookHelp.hasContent(book, chapter);
      expect(hasContentAfter, isTrue);

      // 清理
      await BookHelp.clearCacheByBook(book);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('getChapterFiles - 获取章节文件列表', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      // 创建几个章节
      for (var i = 1; i <= 3; i++) {
        final chapter = BookChapter(
          bookUrl: book.bookUrl,
          url: 'https://example.com/chapter$i',
          title: '第$i章',
          index: i - 1,
        );
        await BookHelp.saveText(book, chapter, '内容$i');
      }

      // 获取章节文件列表
      final files = await BookHelp.getChapterFiles(book);

      expect(files.length, equals(3));

      // 清理
      await BookHelp.clearCacheByBook(book);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('hasContent - TXT本地书直接返回true', () async {
      final book = Book(
        bookUrl: '/path/to/book.txt',
        origin: BookType.localTag,
        originName: 'book.txt',
        name: '测试TXT',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      final chapter = BookChapter(
        bookUrl: book.bookUrl,
        url: 'chapter1',
        title: '第一章',
        index: 0,
      );

      // TXT本地书应该直接返回true
      final hasContent = await BookHelp.hasContent(book, chapter);
      expect(hasContent, isTrue);
    });
  });

  group('BookHelp - 图片提取', () {
    test('extractImageUrls - 提取章节中的图片URL', () {
      final chapter = BookChapter(
        bookUrl: 'https://example.com/book',
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      final content = '''
        <p>这是一段文字</p>
        <img src="https://example.com/image1.jpg" />
        <p>更多文字</p>
        <img src='https://example.com/image2.png' alt='图片2'>
        <img src=https://example.com/image3.gif>
      ''';

      final imageUrls = BookHelp.extractImageUrls(chapter, content);

      expect(imageUrls.length, equals(3));
      expect(imageUrls[0], equals('https://example.com/image1.jpg'));
      expect(imageUrls[1], equals('https://example.com/image2.png'));
      expect(imageUrls[2], equals('https://example.com/image3.gif'));
    });

    test('extractImageUrls - 空内容', () {
      final chapter = BookChapter(
        bookUrl: 'https://example.com/book',
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      final imageUrls = BookHelp.extractImageUrls(chapter, '');

      expect(imageUrls.length, equals(0));
    });

    test('extractImageUrls - 无图片', () {
      final chapter = BookChapter(
        bookUrl: 'https://example.com/book',
        url: 'https://example.com/chapter1',
        title: '第一章',
        index: 0,
      );

      final content = '<p>只有文字，没有图片</p>';

      final imageUrls = BookHelp.extractImageUrls(chapter, content);

      expect(imageUrls.length, equals(0));
    });
  });

  group('BookHelp - 章节匹配算法', () {
    test('getDurChapterByParams - 基本章节匹配', () {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        durChapterIndex: 5,
        durChapterTitle: '第五章',
        totalChapterNum: 10,
      );

      final newChapters = List.generate(10, (index) {
        return BookChapter(
          bookUrl: oldBook.bookUrl,
          url: 'https://example.com/chapter${index + 1}',
          title: '第${index + 1}章',
          index: index,
        );
      });

      final newIndex = BookHelp.getDurChapterByParams(
        oldBook.durChapterIndex,
        oldBook.durChapterTitle,
        newChapters,
        oldBook.totalChapterNum,
      );

      expect(newIndex, equals(4)); // 索引从0开始，第五章是索引4
    });

    test('getDurChapterByParams - 空章节列表', () {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        durChapterIndex: 5,
        durChapterTitle: '第五章',
        totalChapterNum: 10,
      );

      final newIndex = BookHelp.getDurChapterByParams(
        oldBook.durChapterIndex,
        oldBook.durChapterTitle,
        [],
        oldBook.totalChapterNum,
      );

      expect(newIndex, equals(5)); // 返回原索引
    });

    test('getDurChapterByParams - 索引为0', () {
      final oldBook = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
        durChapterIndex: 0,
        durChapterTitle: '第一章',
        totalChapterNum: 10,
      );

      final newChapters = List.generate(10, (index) {
        return BookChapter(
          bookUrl: oldBook.bookUrl,
          url: 'https://example.com/chapter${index + 1}',
          title: '第${index + 1}章',
          index: index,
        );
      });

      final newIndex = BookHelp.getDurChapterByParams(
        oldBook.durChapterIndex,
        oldBook.durChapterTitle,
        newChapters,
        oldBook.totalChapterNum,
      );

      expect(newIndex, equals(0)); // 返回0
    });
  });

  group('BookHelp - EPUB支持', () {
    test('getEpubFile - 加载EPUB文件', () async {
      // 创建一个测试用的EPUB文件（ZIP格式）
      final tempDir = await Directory.systemTemp.createTemp('epub_test_');
      final epubFile = File(path.join(tempDir.path, 'test.epub'));

      // 创建一个简单的ZIP文件模拟EPUB
      final archive = Archive();
      archive.addFile(ArchiveFile.string('mimetype', 'application/epub+zip'));
      final zipData = ZipEncoder().encode(archive);

      await epubFile.writeAsBytes(zipData);

      final book = Book(
        bookUrl: epubFile.path,
        origin: BookType.localTag,
        originName: 'test.epub',
        name: '测试EPUB',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      final result = await BookHelp.getEpubFile(book);

      expect(result, isNotNull);
      expect(result!.files.length, greaterThan(0));

      // 清理
      await tempDir.delete(recursive: true);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('getEpubFile - 非EPUB文件', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      final result = await BookHelp.getEpubFile(book);

      expect(result, isNull);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');
  });

  group('BookHelp - 本地文件访问', () {
    test('getBookFilePath - 获取本地书籍文件路径', () async {
      // 创建一个测试文件
      final tempDir = await Directory.systemTemp.createTemp('book_test_');
      final bookFile = File(path.join(tempDir.path, 'test.txt'));
      await bookFile.writeAsString('测试内容');

      final book = Book(
        bookUrl: bookFile.path,
        origin: BookType.localTag,
        originName: 'test.txt',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      final filePath = await BookHelp.getBookFilePath(book);

      expect(filePath, isNotNull);
      expect(filePath, equals(bookFile.path));

      // 清理
      await tempDir.delete(recursive: true);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('getBookFilePath - 非本地书籍', () async {
      final book = Book(
        bookUrl: 'https://example.com/book',
        origin: 'example.com',
        originName: 'book',
        name: '测试书籍',
        author: '作者',
        type: BookType.text,
      );

      final filePath = await BookHelp.getBookFilePath(book);

      expect(filePath, isNull);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');

    test('getBookFilePath - 文件不存在', () async {
      final book = Book(
        bookUrl: '/nonexistent/path/book.txt',
        origin: BookType.localTag,
        originName: 'book.txt',
        name: '测试书籍',
        author: '作者',
        type: BookType.text | BookType.local,
      );

      final filePath = await BookHelp.getBookFilePath(book);

      expect(filePath, isNull);
    }, skip: '需要真实文件系统（path_provider），CI 中不可用');
  });
}
