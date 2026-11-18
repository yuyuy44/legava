// TXT 本地书解析器回归测试
//
// 锁定最易回归的 TextFile 核心逻辑：
//   1. 按目录规则分章（序章 + 多章，字节偏移正确）
//   2. 无规则回退（正文整体作为单章）
//   3. 内容按字节偏移精确提取（剥离章标题前缀、不含下一章）
//
// 通过显式 tocUrl + 未来 latestChapterTime 跳过“文件已修改/编码自动探测”
// 分支，使用例确定且无 DB / 资源依赖；setUpTestEnv 仍初始化内存 appDb，
// 覆盖无规则分支对默认目录规则的读取。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/constants.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/models/local_book/text_file.dart';
import '../../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 显式目录规则，跳过自动探测，保证用例确定性
  const tocPattern = r'^\s*第[一二三四五六七八九十百千0-9]+章';

  Future<File> writeTempTxt(String content) async {
    final dir = await Directory.systemTemp.createTemp('legado_txt_');
    final file = File('${dir.path}/book.txt');
    await file.writeAsString(content);
    return file;
  }

  Book localBook(String path, {String tocUrl = tocPattern}) => Book(
        bookUrl: path,
        originName: 'book.txt',
        type: BookType.text | BookType.local,
        charset: 'UTF-8',
        tocUrl: tocUrl,
        // 未来时间戳：文件修改时间 < latestChapterTime，跳过重新探测
        latestChapterTime: 4102444800000,
      );

  group('TextFile TXT 解析回归', () {
    setUp(() async {
      await setUpTestEnv();
      TextFile.clear();
    });

    tearDown(() async {
      TextFile.clear();
      await tearDownTestEnv();
    });

    test('按规则分章：序章 + 三章，标题/字节偏移正确', () async {
      final file = await writeTempTxt(
        '这是序章正文，没有章节标题。\n\n'
        '第一章 风云初起\n清风徐来，水波不兴。\n'
        '第二章 暗流涌动\n明月几时有，把酒问青天。\n'
        '第三章 决战之巅\n剑气纵横三万里。\n',
      );
      final book = localBook(file.path);
      final chapters = await TextFile.parseChapterList(book);

      // 序章（前言）+ 三章
      expect(chapters.length, 4);

      final titles = chapters.map((c) => c.title).toList();
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);
      expect(titles.any((t) => t.contains('第三章')), isTrue);

      // 字节偏移严格递增且 start < end（无重叠）
      for (var i = 0; i < chapters.length; i++) {
        final c = chapters[i];
        expect(c.start, isNotNull);
        expect(c.end, isNotNull);
        expect(c.start, lessThan(c.end!));
        if (i > 0) {
          expect(c.start, greaterThan(chapters[i - 1].start!));
        }
      }

      // 第一章内容：仅本章正文，不含下一章标题
      final ch1 = chapters.firstWhere((c) => c.title.contains('第一章'));
      final content = await TextFile.parseContent(book, ch1);
      expect(content, isNotNull);
      final c1 = content!;
      expect(c1, contains('清风徐来'));
      expect(c1, isNot(contains('第二章')));
    });

    test('无规则回退：无章节标记时整体作为单章', () async {
      final file = await writeTempTxt(
        '这一段没有任何章节标题标记，应当整体作为一章处理。\n'
        '继续一些正文内容用于验证无规则分章的回退路径。\n',
      );
      // tocUrl 留空 → 触发默认目录规则读取（无匹配）→ 走 _analyzeNoRule
      final book = localBook(file.path, tocUrl: '');
      final chapters = await TextFile.parseChapterList(book);

      expect(chapters.length, 1);
      final content = await TextFile.parseContent(book, chapters.first);
      expect(content, isNotNull);
      final c = content!;
      expect(c, contains('没有任何章节标题标记'));
      expect(c, contains('无规则分章的回退路径'));
    });

    test('内容提取：按字节偏移精确截取，剥离章标题前缀', () async {
      final file = await writeTempTxt(
        '前言文字。\n\n'
        '第一章 开头\n夜色笼罩着山谷。\n'
        '第二章 发展\n晨曦照亮了原野。\n',
      );
      final book = localBook(file.path);
      final chapters = await TextFile.parseChapterList(book);
      final ch1 = chapters.firstWhere((c) => c.title.contains('第一章'));
      final content = await TextFile.parseContent(book, ch1);

      expect(content, isNotNull);
      final c = content!;
      expect(c, contains('夜色笼罩着山谷'));
      // 应已剥离“第一章 开头”标题行本身
      expect(c.trimLeft(), isNot(startsWith('第一章 开头')));
    });

    test('目录规则带净化脚本：标题按脚本清洗', () async {
      final file = await writeTempTxt(
        '第一章 风云初起\n清风徐来，水波不兴。\n'
        '第二章 暗流涌动\n明月几时有，把酒问青天。\n',
      );
      // 规则要匹配整行（含标题文字），脚本才有内容可清洗
      const fullLine = r'^\s*第[一二三四五六七八九十0-9]+章.*';
      // tocUrl 的格式是「规则 + 分隔符 + 脚本」，与上游一致
      final book = localBook(
        file.path,
        tocUrl:
            '$fullLine🫅🈳🏻'
            r"result.replace(/第[一二三四五六七八九十0-9]+章\s*/, '')",
      );
      final chapters = await TextFile.parseChapterList(book);
      final titles = chapters.map((c) => c.title).toList();

      expect(titles, contains('风云初起'));
      expect(titles, contains('暗流涌动'));
      expect(titles.any((t) => t.contains('第一章')), isFalse);
    });

    test('目录规则脚本返回空串：该匹配不算章节', () async {
      final file = await writeTempTxt(
        '第一章 风云初起\n清风徐来。\n'
        '第一卷 卷名\n'
        '第二章 暗流涌动\n明月几时有。\n',
      );
      const fullLine = r'^\s*第[一二三四五六七八九十0-9]+[章卷].*';
      // 含「卷」的匹配返回空串 → 跳过，不生成章节
      final book = localBook(
        file.path,
        tocUrl: '$fullLine🫅🈳🏻result.indexOf("卷") >= 0 ? "" : result',
      );
      final chapters = await TextFile.parseChapterList(book);
      final titles = chapters.map((c) => c.title).toList();

      expect(titles.any((t) => t.contains('卷名')), isFalse);
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);
    });

    test('同 bookUrl 文件内容更新后重建解析器（上游 #1407）', () async {
      final file = await writeTempTxt(
        '第一章 旧标题\n旧正文内容。\n',
      );
      // latestChapterTime=0 让 isLocalModified() 恒为 true，
      // 等价于「导入时重置时间以触发缓存失效」的上游写法。
      final book = localBook(file.path).copyWith(latestChapterTime: 0);
      expect(await book.isLocalModified(), isTrue);

      final before = await TextFile.parseChapterList(book);
      expect(before.length, 1);
      final beforeContent = await TextFile.parseContent(book, before.first);
      expect(beforeContent, contains('旧正文内容'));

      // 覆盖同一文件的内容与目录规则。每章正文要够长，否则自动探测
      // 会因「相邻标题间距太短」而判定规则不可用（上游同样的启发式）。
      final longBody = '新正文内容。' * 250;
      await file.writeAsString(
        '第一章 新标题\n$longBody\n'
        '第二章 新增章节\n$longBody\n'
        '第三章 再来一章\n$longBody\n',
      );
      final after = await TextFile.parseChapterList(book);
      expect(after.length, 3);
      final afterContent = await TextFile.parseContent(book, after.first);
      expect(afterContent, contains('新正文内容'));
    });
  });
}
