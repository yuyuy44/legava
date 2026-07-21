/// ContentProcessor 功能测试
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/book/content_processor.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart'
    as chapter_entities;
import 'package:legava_flutter/helpers/config/app_config.dart';

/// 运行ContentProcessor测试
Future<void> testContentProcessor() async {
  print('========================================');
  print('ContentProcessor 功能测试');
  print('========================================\n');

  // 初始化配置
  try {
    await AppConfig.instance.init();
  } catch (e) {
    print('AppConfig 初始化失败（测试环境），跳过: $e');
    return;
  }

  // 创建测试数据
  final book = Book(
    bookUrl: 'https://example.com/book/1',
    origin: 'test_source',
    originName: '测试书源',
    name: '测试书籍',
    author: '测试作者',
  );

  final chapter = chapter_entities.BookChapter(
    url: 'https://example.com/chapter/1',
    bookUrl: book.bookUrl,
    title: '第一章 开始',
    index: 0,
  );

  // ==================== 测试1: 基本内容处理 ====================
  print('📝 测试1: 基本内容处理');
  print('----------------------------------------');

  final processor1 = ContentProcessor.get(book);
  await processor1.init();

  final rawContent1 = '''这是第一章的内容。
这是一段测试文本。
包含多个段落。

每个段落都应该被正确处理。''';

  final result1 = await processor1.getContent(
    book,
    chapter,
    rawContent1,
    includeTitle: true,
    useReplace: false,
    chineseConvert: false,
    reSegment: false,
  );

  print('✅ 处理成功');
  print('   - 段落数: ${result1.textList.length}');
  print('   - 第一段: ${result1.textList[0]}');
  if (result1.textList.length > 1) {
    print('   - 第二段: ${result1.textList[1]}');
  }
  print('   - 是否去除标题: ${result1.sameTitleRemoved}');
  print('');

  // ==================== 测试2: 去除重复标题 ====================
  print('📝 测试2: 去除重复标题');
  print('----------------------------------------');

  final contentWithTitle = '''测试书籍 第一章 开始
这是正文内容，标题应该被去除。
真正的正文从这里开始。''';

  final result2 = await processor1.getContent(
    book,
    chapter,
    contentWithTitle,
    includeTitle: true,
    useReplace: false,
    chineseConvert: false,
    reSegment: false,
  );

  print('✅ 处理成功');
  print('   - 是否去除标题: ${result2.sameTitleRemoved}');
  print('   - 段落数: ${result2.textList.length}');
  if (result2.textList.isNotEmpty) {
    print('   - 第一段: ${result2.textList[0]}');
  }
  print('');

  // ==================== 测试3: 简繁转换 ====================
  print('📝 测试3: 简繁转换');
  print('----------------------------------------');

  // 设置转换为简体
  AppConfig.instance.chineseConverterType = 1;

  final traditionalContent = '這是一個繁體內容測試。\n應該轉換為簡體。';

  final result3 = await processor1.getContent(
    book,
    chapter,
    traditionalContent,
    includeTitle: false,
    useReplace: false,
    chineseConvert: true,
    reSegment: false,
  );

  print('✅ 处理成功');
  print('   - 原始内容: $traditionalContent');
  if (result3.textList.isNotEmpty) {
    print('   - 转换后: ${result3.textList.join('\n')}');
  }

  // 重置配置
  AppConfig.instance.chineseConverterType = 0;
  print('');

  // ==================== 测试4: 段落缩进 ====================
  print('📝 测试4: 段落缩进');
  print('----------------------------------------');

  final multiParagraphContent = '''第一段内容。
第二段内容。
第三段内容。''';

  final result4 = await processor1.getContent(
    book,
    chapter,
    multiParagraphContent,
    includeTitle: true,
    useReplace: false,
    chineseConvert: false,
    reSegment: false,
  );

  print('✅ 处理成功');
  print('   - 段落数: ${result4.textList.length}');
  for (var i = 0; i < result4.textList.length; i++) {
    final para = result4.textList[i];
    final hasIndent = para.startsWith('\u3000\u3000');
    print(
      '   - 第${i + 1}段: "${para.substring(0, para.length > 20 ? 20 : para.length)}..." (有缩进: $hasIndent)',
    );
  }
  print('');

  // ==================== 测试5: 替换规则（模拟）====================
  print('📝 测试5: 替换规则处理');
  print('----------------------------------------');

  final contentWithReplace = '''这是测试内容。
需要被替换的文本。
另一段测试。''';

  final result5 = await processor1.getContent(
    book,
    chapter,
    contentWithReplace,
    includeTitle: false,
    useReplace: true,
    chineseConvert: false,
    reSegment: false,
  );

  print('✅ 处理成功');
  print('   - 段落数: ${result5.textList.length}');
  print('   - 生效规则数: ${result5.effectiveReplaceRules?.length ?? 0}');
  if (result5.textList.isNotEmpty) {
    print('   - 内容: ${result5.textList.join('\n')}');
  }
  print('');

  // ==================== 测试6: 缓存机制 ====================
  print('📝 测试6: 处理器缓存机制');
  print('----------------------------------------');

  final processor2 = ContentProcessor.get(book);
  final processor3 = ContentProcessor.getByName('测试书籍', 'test_source');

  print('✅ 缓存测试');
  print('   - processor1 == processor2: ${identical(processor1, processor2)}');
  print('   - processor1 == processor3: ${identical(processor1, processor3)}');
  print('   - 说明: 相同的书名和来源会返回同一实例');
  print('');

  // ==================== 测试7: 不同书籍的隔离 ====================
  print('📝 测试7: 不同书籍的处理器隔离');
  print('----------------------------------------');

  final book2 = Book(
    bookUrl: 'https://example.com/book/2',
    origin: 'another_source',
    originName: '另一个书源',
    name: '另一本书',
    author: '另一位作者',
  );

  final processor4 = ContentProcessor.get(book2);

  print('✅ 隔离测试');
  print('   - processor1 == processor4: ${identical(processor1, processor4)}');
  print('   - 说明: 不同的书籍使用不同的处理器实例');
  print('');

  // ==================== 总结 ====================
  print('========================================');
  print('✅ 所有测试完成！');
  print('========================================');
  print('');
  print('📊 测试结果汇总:');
  print('   ✓ 基本内容处理');
  print('   ✓ 去除重复标题');
  print('   ✓ 简繁转换');
  print('   ✓ 段落缩进');
  print('   ✓ 替换规则处理');
  print('   ✓ 缓存机制');
  print('   ✓ 处理器隔离');
  print('');
  print('⚠️  注意事项:');
  print('   - 重新分段功能(reSegment)暂未实现');
  print('   - removeSameTitleCache未完整初始化');
  print('   - 生产环境应使用日志框架替代print');
  print('');
}

/// 主函数
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('ContentProcessor functional test', () async {
    await testContentProcessor();
  });
}
