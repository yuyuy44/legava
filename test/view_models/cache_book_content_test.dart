/// 缓存章节正文回归测试。
///
/// 背景：`CacheBookNotifier._downloadInternal()` 命中 `BookHelp.hasImageContent()`
/// 时曾直接 `return ''`。该判断对“纯文本、无图片”的章节同样为 true，
/// 于是所有已缓存章节都被当成空正文，阅读页显示“[内容为空]”。
///
/// 这里用真实临时目录 + 真实 `BookHelp.saveText()` 写入缓存，再走
/// `downloadByTask()`，确保缓存命中时返回正文本身。
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_paths.dart';
import 'package:legava/view_models/cache_book.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cache_book_content');
    // 把 book_cache 等目录重定向到临时目录，避免读写真实应用数据。
    AppPaths.setRootForTest(tempDir.path);

    // saveText() 对在线文本会读取 tocCountWords；关闭后避免访问数据库。
    SharedPreferences.setMockInitialValues({PreferKey.tocCountWords: false});
    await AppConfig.instance.init();
  });

  tearDown(() async {
    AppPaths.setRootForTest(null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Book makeBook() => Book(
    bookUrl: 'https://example.com/book/1',
    origin: 'https://example.com',
    originName: 'example.com',
    name: '缓存测试书籍',
    author: '测试作者',
    type: BookType.text,
  );

  BookChapter makeChapter() => BookChapter(
    bookUrl: 'https://example.com/book/1',
    url: 'https://example.com/book/1/chapter/0',
    title: '第一章',
    index: 0,
  );

  CacheTask makeTask(Book book) => CacheTask(
    bookSource: BookSource(
      bookSourceUrl: 'https://example.com/source',
      bookSourceName: '测试书源',
    ),
    book: book,
  );

  group('缓存正文读取', () {
    test('纯文本章节命中缓存时返回正文，而不是空字符串', () async {
      final book = makeBook();
      final chapter = makeChapter();
      const content = '这是已经缓存好的第一章正文。\n第二段内容。';

      await BookHelp.saveText(book, chapter, content);

      // 缓存文件存在且非空。
      expect(await BookHelp.hasContent(book, chapter), isTrue);
      expect(await BookHelp.hasImageContent(book, chapter), isTrue);

      final container = ProviderContainer();
      addTearDown(container.dispose);
      final notifier = container.read(cacheBookProvider.notifier);
      final task = makeTask(book);

      final result = await notifier.downloadByTask(task, chapter);

      expect(result, content);
      expect(result, isNotEmpty);
      expect(task.onDownloadSet, isNot(contains(chapter.index)));
    });

    test('0 字节缓存文件不算已缓存，也不能判定图片完整', () async {
      final book = makeBook();
      final chapter = makeChapter();

      // 模拟中断写入/旧版本遗留的空文件。
      final cacheFile = File(
        path.join(
          await AppPaths.bookCacheDir,
          book.getFolderName(),
          chapter.getFileName(),
        ),
      );
      await cacheFile.parent.create(recursive: true);
      await cacheFile.writeAsString('');

      expect(await cacheFile.exists(), isTrue);
      expect(await cacheFile.length(), 0);
      expect(await BookHelp.hasContent(book, chapter), isFalse);
      expect(await BookHelp.hasImageContent(book, chapter), isFalse);
      expect(await BookHelp.getContent(book, chapter), isNull);
    });
  });
}
