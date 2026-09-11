// LocalBookUtils 分发 + 后处理回归测试
//
// 锁定：
//   1. .txt 扩展名正确路由到 TextFile 解析并返回章节
//   2. 后处理：index 连续赋值、totalChapterNum / latestChapterTitle 设置
//   3. 未知扩展名回退到默认 TXT 解析（switch 的 default 分支）
//
// 通过显式 tocUrl + 未来 latestChapterTime 跳过 TXT 自动探测分支；
// setUpTestEnv 初始化内存 appDb，覆盖后处理对替换规则的读取。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/constants/constants.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/models/local_book/local_book.dart';
import 'package:legava_flutter/models/local_book/text_file.dart';
import '../../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const tocPattern = r'^\s*第[一二三四五六七八九十百千0-9]+章';

  Future<File> _writeTemp(String content, String ext) async {
    final dir = await Directory.systemTemp.createTemp('legado_disp_');
    final file = File('${dir.path}/book.$ext');
    await file.writeAsString(content);
    return file;
  }

  Book _book(String path, {String tocUrl = tocPattern}) => Book(
        bookUrl: path,
        originName: 'book.${path.split('.').last}',
        type: BookType.text | BookType.local,
        charset: 'UTF-8',
        tocUrl: tocUrl,
        latestChapterTime: 4102444800000,
      );

  group('LocalBookUtils 分发 + 后处理', () {
    setUp(() async {
      await setUpTestEnv();
      TextFile.clear();
    });

    tearDown(() async {
      TextFile.clear();
      await tearDownTestEnv();
    });

    test('.txt 路由到 TextFile 且后处理正确', () async {
      final file = await _writeTemp(
        '序章内容。\n\n'
        '第一章 风云初起\n清风徐来，水波不兴。\n'
        '第二章 暗流涌动\n明月几时有，把酒问青天。\n'
        '第三章 决战之巅\n剑气纵横三万里。\n',
        'txt',
      );
      final book = _book(file.path);

      final chapters = await LocalBookUtils.getChapterList(book);

      expect(chapters, isNotEmpty);
      final titles = chapters.map((c) => c.title).toList();
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);
      expect(titles.any((t) => t.contains('第三章')), isTrue);

      // 后处理：index 连续 0..n-1
      for (var i = 0; i < chapters.length; i++) {
        expect(chapters[i].index, i);
      }

      // 后处理：totalChapterNum 与 latestChapterTitle 已设置
      expect(book.totalChapterNum, chapters.length);
      expect(book.latestChapterTitle, isNotNull);
      expect(book.latestChapterTitle, isNotEmpty);
    });

    test('未知扩展名回退到默认 TXT 解析', () async {
      // .xyz 不在 switch 分支中，应走 default -> TextFile
      final file = await _writeTemp(
        '楔子。\n\n第一章 开端\n山雨欲来风满楼。\n第二章 转折\n风起云涌。\n',
        'xyz',
      );
      final book = _book(file.path);

      final chapters = await LocalBookUtils.getChapterList(book);

      expect(chapters, isNotEmpty);
      final titles = chapters.map((c) => c.title).toList();
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);
    });
  });
}
