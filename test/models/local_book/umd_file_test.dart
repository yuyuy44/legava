// UmdFile 解析回归测试（合成最小 UMD 夹具）
//
// 夹具 test/fixtures/sample.umd 由脚本按仓库 libs/umd 解析器的精确约定生成：
//   - magic 0xde9a9b89
//   - # 段：umdType / 标题 / 作者 / 类型 / 总内容长度 / 内容长度数组 / 章节标题+正文
//   - $ 附加段：章节标题(UCS2) 与 zlib 压缩正文
// 由于 UMD 是二进制专有格式，无法像 EPUB 那样用 archive 直接合成，
// 故用与解析器对齐的字节布局生成，确保该解析器能正确读取（锁定行为）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/constants/constants.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/models/local_book/umd_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixture = 'test/fixtures/sample.umd';

  Book book0() => Book(
        bookUrl: fixture,
        originName: 'sample.umd',
        type: BookType.text | BookType.local,
      );

  group('UmdFile 解析回归（合成夹具）', () {
    test('最小 UMD：书籍信息 / 章节列表 / 正文', () async {
      final file = File(fixture);
      expect(file.existsSync(), isTrue, reason: '缺少 UMD 夹具：请先生成 $fixture');

      final book = book0();
      final umd = UmdFile(book);

      // 1. 书籍信息
      await umd.upBookInfo(book);
      expect(book.name, '测试书');
      expect(book.author, '测试作者');
      expect(book.kind, '小说');

      // 2. 章节列表
      final chapters = await umd.getChapterList(book);
      expect(chapters.length, 2);
      final titles = chapters.map((c) => c.title).toList();
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);

      // 3. 章节正文
      final content = await umd.getContent(book, chapters.first);
      expect(content, isNotNull);
      expect(content, contains('第一章正文内容'));
    });
  });
}
