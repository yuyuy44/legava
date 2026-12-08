import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/models/local_book/kindle_unpack_fallback.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixture = 'test/fixtures/sample.mobi';

  test('kindle_unpack 兜底可从真实 MOBI 解析目录、正文与图片', () async {
    final file = File(fixture);
    expect(file.existsSync(), isTrue, reason: '缺少 MOBI 夹具：$fixture');

    final book = Book(
      bookUrl: fixture,
      originName: 'sample.mobi',
      type: BookType.text | BookType.local,
    );
    final fallback = await KindleUnpackFallbackBook.tryLoad(book);

    expect(fallback, isNotNull);
    expect(fallback!.title, isNotEmpty);
    expect(fallback.chapters, isNotEmpty);
    expect(fallback.cover, isNotNull);

    final chapter = fallback.chapters.first;
    final content = fallback.content(chapter);
    expect(content, isNotNull);
    expect(content, isNotEmpty);
    expect(content, isNot(contains('<?xml')));
    expect(content, isNot(contains('<!DOCTYPE')));
  });
}
