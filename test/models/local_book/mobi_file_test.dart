// MobiFile 解析回归测试（真实 MOBI 样本夹具）
//
// 夹具来源于 Project Gutenberg 的合法 MOBI（Alice in Wonderland, id 11），
// 存放于 test/fixtures/sample.mobi（需先下载，见测试内存在断言）。
//
// 锁定 MobiFile 对真实 MOBI6(KF6) 的解析：
//   1. 书籍信息（书名/作者）从 EXTH 解析
//   2. 章节列表从 TOC 解析
//   3. 章节正文提取并经 HtmlFormatter 清洗（不含 XML/DOCTYPE 声明）
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/constants/constants.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/helpers/rule_big_data_help.dart';
import 'package:legava_flutter/models/local_book/mobi_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixture = 'test/fixtures/sample.mobi';

  Book book0() => Book(
        bookUrl: fixture,
        originName: 'sample.mobi',
        type: BookType.text | BookType.local,
      );

  // 测试环境无 path_provider 平台实现，mock 其 method channel 返回临时目录，
  // 否则 RuleBigDataHelp.initDirs() 会抛 MissingPluginException。
  void mockPathProvider() {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async {
        switch (call.method) {
          case 'getApplicationSupportDirectory':
          case 'getApplicationDocumentsDirectory':
          case 'getExternalStorageDirectory':
            return Directory.systemTemp.createTempSync().path;
          default:
            return null;
        }
      },
    );
  }

  group('MobiFile 解析回归（真实样本）', () {
    setUp(() async {
      mockPathProvider();
      // 模拟应用启动：BookChapter.getVariable 缺失时会回退到 RuleBigDataHelp
      await RuleBigDataHelp.initDirs();
      MobiFile.clear();
    });
    tearDown(() => MobiFile.clear());

    test('真实 MOBI：书籍信息 / 章节列表 / 正文', () async {
      final file = File(fixture);
      expect(file.existsSync(), isTrue,
          reason: '缺少 MOBI 夹具：请先下载样本到 $fixture');

      final book = book0();
      final mobi = MobiFile(book);

      // 1. 书籍信息
      await mobi.upBookInfo(book);
      expect(book.name, isNotEmpty, reason: '书名应解析自 EXTH');
      expect(book.author, isNotEmpty, reason: '作者应解析自 EXTH');

      // 2. 章节列表
      final chapters = await mobi.getChapterList(book);
      expect(chapters, isNotEmpty, reason: 'TOC 应解析出章节');
      expect(chapters.first.title, isNotEmpty, reason: '首章标题非空');

      // 3. 章节正文
      final content = await mobi.getContent(book, chapters.first);
      expect(content, isNotNull);
      expect(content, isNotEmpty, reason: '首章正文不应为空');
      expect(content, isNot(contains('<?xml')), reason: '_format 应剥离 XML 声明');
      expect(content, isNot(contains('<!DOCTYPE')), reason: '_format 应剥离 DOCTYPE');
    });
  });
}
