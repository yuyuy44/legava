// UTF-16LE 长文本无目录规则分章：字节偏移必须落在字符边界
//
// _analyzeNoRule 按字节找换行(0x0A)切章，UTF-16 的换行是 0x0A 0x00；
// 起始 bufferStart 若为奇数会把双字节流整体错位，表现为少量乱码/空行。
import 'dart:io';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/constants.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/models/local_book/text_file.dart';

import '../../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await setUpTestEnv();
    TextFile.clear();
  });
  tearDown(() async {
    TextFile.clear();
    await tearDownTestEnv();
  });

  test('UTF-16LE 超长无规则文本分章后内容不乱码', () async {
    // 每章正文约 11KB（超过 _maxLengthWithNoToc=10KB）强制走分章分支
    final chapter = '第X章正文内容，这是一段用于验证编码边界的中文文本。' * 400;
    final text = '第一章\n$chapter\n第二章\n$chapter\n';
    final bytes = (utf16.encoder as Utf16Encoder).encodeUtf16Le(text, true);

    final dir = await Directory.systemTemp.createTemp('legado_utf16long_');
    final file = File('${dir.path}/book.txt');
    await file.writeAsBytes(bytes);
    final book = Book(
      bookUrl: file.path,
      originName: 'book.txt',
      type: BookType.text | BookType.local,
      charset: 'UTF-16LE',
      tocUrl: '', // 走无目录规则分支
      latestChapterTime: 4102444800000,
    );

    final chapters = await TextFile.parseChapterList(book);
    expect(chapters.length, greaterThan(1), reason: '长文本应切成多章');

    // 每章内容解码后不应含 U+FFFD（乱码替换符）或孤立控制字符
    for (final ch in chapters) {
      final content = await TextFile.parseContent(book, ch);
      expect(content, isNotNull);
      expect(
        content!.contains('\uFFFD'),
        isFalse,
        reason: '章节「${ch.title}」内容出现乱码替换符',
      );
      // 错位解码 UTF-16 会产出「姘翠」之类错误汉字而非替换符，
      // 必须验证解出的确实是原文内容。
      expect(
        content.contains('正文内容'),
        isTrue,
        reason: '章节「${ch.title}」解码结果不是原文（字节边界错位）: '
            '${content.substring(0, content.length.clamp(0, 40))}',
      );
      // UTF-16 换行是 0A 00 两字节；若只按字节找 0A 切章，
      // 后面的 00 会残留到下一章开头，解码成多余的空行/乱码。
      expect(
        content.startsWith('\n'),
        isFalse,
        reason: '章节「${ch.title}」开头有多余换行（0x00 残留错位）',
      );
    }
  });

  test('UTF-16BE 超长无规则文本分章后内容不乱码', () async {
    // BE 的换行是 00 0A，0x0A 落在奇数字节；若按字节找换行切章，
    // end/chapterOffset 会落在奇数位，导致 UTF-16 双字节流整体错位。
    final chapter = '第X章正文内容，这是一段用于验证编码边界的中文文本。' * 400;
    final text = '第一章\n$chapter\n第二章\n$chapter\n';
    final bytes = (utf16.encoder as Utf16Encoder).encodeUtf16Be(text, true);

    final dir = await Directory.systemTemp.createTemp('legado_utf16be_long_');
    final file = File('${dir.path}/book.txt');
    await file.writeAsBytes(bytes);
    final book = Book(
      bookUrl: file.path,
      originName: 'book.txt',
      type: BookType.text | BookType.local,
      charset: 'UTF-16BE',
      tocUrl: '',
      latestChapterTime: 4102444800000,
    );

    final chapters = await TextFile.parseChapterList(book);
    expect(chapters.length, greaterThan(1), reason: '长文本应切成多章');

    for (final ch in chapters) {
      final content = await TextFile.parseContent(book, ch);
      expect(content, isNotNull);
      expect(
        content!.contains('正文内容'),
        isTrue,
        reason: 'BE 章节「${ch.title}」解码错位: '
            '${content.substring(0, content.length.clamp(0, 40))}',
      );
    }
  });
}
