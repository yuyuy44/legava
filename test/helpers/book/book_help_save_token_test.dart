import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/book/book_help.dart';

/// 正文缓存版本令牌（对应上游 ContentSaveToken / writeIfCurrent）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('save_token_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      if (call.method == 'getApplicationDocumentsDirectory') {
        return tempDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Book book(String url) => Book(
        bookUrl: url,
        name: '测试书',
        author: '作者',
        origin: 'https://a.com',
        originName: '测试源',
      );

  BookChapter chapter(String bookUrl, int index) => BookChapter(
        bookUrl: bookUrl,
        url: 'https://a.com/c/$index',
        title: '第$index章',
        index: index,
      );

  BookSource source() => BookSource(
        bookSourceUrl: 'https://a.com',
        bookSourceName: '测试源',
      );

  test('新章节的令牌版本为 0 且为最新', () {
    final b = book('https://a.com/book/1');
    final c = chapter(b.bookUrl, 1);
    final token = BookHelp.contentSaveToken(b, c);

    expect(token.version, 0);
    expect(BookHelp.isContentSaveCurrent(token), isTrue);
  });

  test('保存成功后版本推进，旧令牌失效', () async {
    final b = book('https://a.com/book/2');
    final c = chapter(b.bookUrl, 1);
    final token = BookHelp.contentSaveToken(b, c);

    final saved = await BookHelp.saveContent(
      source(),
      b,
      c,
      '第一次正文',
      token: token,
    );
    expect(saved, isTrue);

    // 旧令牌现在是过期的
    expect(BookHelp.isContentSaveCurrent(token), isFalse);

    // 新令牌是最新的
    final fresh = BookHelp.contentSaveToken(b, c);
    expect(fresh.version, greaterThan(token.version));
    expect(BookHelp.isContentSaveCurrent(fresh), isTrue);
  });

  test('过期令牌写入被拒绝（不覆盖新正文）', () async {
    final b = book('https://a.com/book/3');
    final c = chapter(b.bookUrl, 1);
    final stale = BookHelp.contentSaveToken(b, c);

    await BookHelp.saveContent(source(), b, c, '新正文', token: stale);

    final overwritten = await BookHelp.saveContent(
      source(),
      b,
      c,
      '旧任务迟到的正文',
      token: stale,
    );
    expect(overwritten, isFalse, reason: '版本已变，旧任务不应再写入');
  });

  test('不同章节的令牌互不影响', () async {
    final b = book('https://a.com/book/4');
    final c1 = chapter(b.bookUrl, 1);
    final c2 = chapter(b.bookUrl, 2);
    final t1 = BookHelp.contentSaveToken(b, c1);
    final t2 = BookHelp.contentSaveToken(b, c2);

    await BookHelp.saveContent(source(), b, c1, '第一章正文', token: t1);

    expect(BookHelp.isContentSaveCurrent(t1), isFalse);
    expect(BookHelp.isContentSaveCurrent(t2), isTrue);
  });
}
