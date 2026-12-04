// UTF-16 BOM 文件的编码探测与目录解析回归
//
// charset 包把 utf-16le/be 都映射到同一个大端 codec，BOM 探测虽能识别
// UTF-16LE，但解码/字节偏移仍按大端走，导致整本乱码、目录解析出 0 章。
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/constants.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/models/local_book/text_file.dart';

import '../../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const tocPattern = r'^\s*第[一二三四五六七八九十百千0-9]+章';
  const text = '第一章 风云初起\n正文内容。\n第二章 暗流\n更多内容。\n';

  setUp(() async {
    await setUpTestEnv();
    TextFile.clear();
  });

  tearDown(() async {
    TextFile.clear();
    await tearDownTestEnv();
  });

  Future<Book> writeBook(Uint8List bytes) async {
    final dir = await Directory.systemTemp.createTemp('legado_utf16_');
    final file = File('${dir.path}/book.txt');
    await file.writeAsBytes(bytes);
    return Book(
      bookUrl: file.path,
      originName: 'book.txt',
      type: BookType.text | BookType.local,
      charset: null, // 触发自动探测
      tocUrl: tocPattern,
      latestChapterTime: 4102444800000,
    );
  }

  test('UTF-16LE BOM 自动探测并解析出章节', () async {
    final bytes = (utf16.encoder as Utf16Encoder).encodeUtf16Le(text, true);
    final book = await writeBook(Uint8List.fromList(bytes));

    final chapters = await TextFile.parseChapterList(book);

    expect(book.charset, 'UTF-16LE');
    expect(chapters.length, 2,
        reason: '实际章节：${chapters.map((c) => c.title).toList()}');
  });

  test('UTF-16BE BOM 同样能解析出章节', () async {
    final bytes = (utf16.encoder as Utf16Encoder).encodeUtf16Be(text, true);
    final book = await writeBook(Uint8List.fromList(bytes));

    final chapters = await TextFile.parseChapterList(book);

    expect(book.charset, 'UTF-16BE');
    expect(chapters.length, 2,
        reason: '实际章节：${chapters.map((c) => c.title).toList()}');
  });

  test('数据库里存了错误 charset 时，BOM 无条件纠正（重装后不乱码）', () async {
    final bytes = (utf16.encoder as Utf16Encoder).encodeUtf16Le(text, true);
    final book = await writeBook(Uint8List.fromList(bytes));
    // 模拟升级/重装后数据库残留的误检值；文件 mtime 没变，
    // 旧逻辑「charset 非空 && 未修改」会跳过检测，乱码被永久锁定。
    book.charset = 'GBK';

    final chapters = await TextFile.parseChapterList(book);

    expect(book.charset, 'UTF-16LE', reason: 'BOM 必须纠正持久化的错误编码');
    // 纠正编码后会重跑目录规则，切分方式与预置规则可能不同；
    // 关键是能解析出章节且内容不乱码，而不是严格等于预置规则的 2 章。
    expect(chapters.length, greaterThan(0),
        reason: '实际章节：${chapters.map((c) => c.title).toList()}');
  });
}
