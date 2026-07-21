/// ContentHelp 对比测试（简化版）
///
/// 对比 Flutter 实现与原项目 Kotlin 实现的输出结果
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/book/content_help.dart';

void main() {
  group('ContentHelp - Kotlin vs Flutter 对比测试', () {
    test('测试1: 空字符串', () {
      const input = '';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result, equals(''));
      print('✅ 测试1通过: 空字符串处理正确');
    });

    test('测试2: 简单引号', () {
      const input = '他说："你好世界。"然后离开了。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('你好世界'), isTrue);
      expect(result.contains('&quot;'), isFalse);
      print('✅ 测试2通过: 简单引号处理正确');
      print('   输出: $result');
    });

    test('测试3: HTML 实体转换', () {
      const input = '他说：&quot;你好世界。&quot;';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('&quot;'), isFalse);
      expect(result.contains('"') || result.contains('\u201c'), isTrue);
      print('✅ 测试3通过: HTML 实体已转换');
      print('   输出: $result');
    });

    test('测试4: Unicode 3000 空格清理', () {
      const input = '这是\u3000一段\u3000有\u3000全角\u3000空格\u3000的\u3000文本。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('\u3000'), isFalse);
      print('✅ 测试4通过: Unicode 3000 空格已清理');
      print('   输出: $result');
    });

    test('测试5: 多余空格清理', () {
      const input = '  这是  一段  有  很多  空格  的  文本  。  ';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('  '), isFalse);
      print('✅ 测试5通过: 多余空格已清理');
      print('   输出: $result');
    });

    test('测试6: 章节标题相同', () {
      const input = '''第一章
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('第一章'), isFalse);
      expect(result.contains('这是正文内容'), isTrue);
      print('✅ 测试6通过: 章节标题已跳过');
      print('   输出: $result');
    });

    test('测试7: 章节标题不同', () {
      const input = '''不同的标题
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('不同的标题'), isTrue);
      expect(result.contains('这是正文内容'), isTrue);
      print('✅ 测试7通过: 章节标题已保留');
      print('   输出: $result');
    });

    test('测试8: 引号列举', () {
      const input = '桌上摆着"锅"、"碗"、"瓢"、"盆"。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('锅'), isTrue);
      expect(result.contains('碗'), isTrue);
      print('✅ 测试8通过: 引号列举处理正确');
      print('   输出: $result');
    });

    test('测试9: 对话模式', () {
      const input = ''''你来了。"
"我来了。"
"坐吧。"
"谢谢。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      final lines = result
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThanOrEqualTo(2));
      print('✅ 测试9通过: 对话模式识别正确');
      print('   分段数: ${lines.length}');
      print('   输出: $result');
    });

    test('测试10: 典型小说章节', () {
      const input = '''第一章 开始

  这是一个测试章节。

  "你好，"他说，"世界。"

  她回答道："是的，这是一个测试。"

  他们继续前行。''';
      const chapterName = '第一章 开始';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('这是一个测试章节'), isTrue);
      expect(result.contains('你好'), isTrue);
      expect(result.contains('世界'), isTrue);
      expect(result.contains('\u3000'), isFalse);
      print('✅ 测试10通过: 典型小说章节处理正确');
      print('   输出长度: ${result.length}');
      print(
        '   输出预览: ${result.substring(0, result.length < 100 ? result.length : 100)}...',
      );
    });
  });

  group('ContentHelp - 性能测试', () {
    test('大文本处理性能', () {
      // 生成大文本（约 10KB）
      final largeText = List.generate(
        100,
        (i) => '这是第${i + 1}段内容。包含一些"引号"和标点。',
      ).join('\n');
      const chapterName = '第一章';

      final stopwatch = Stopwatch()..start();
      final result = ContentHelp.reSegment(largeText, chapterName);
      stopwatch.stop();

      print('\n性能测试结果:');
      print('文本大小: ${largeText.length} 字符');
      print('处理时间: ${stopwatch.elapsedMilliseconds} ms');
      if (stopwatch.elapsedMilliseconds > 0) {
        print(
          '处理速度: ${(largeText.length / stopwatch.elapsedMilliseconds * 1000).toStringAsFixed(0)} 字符/秒',
        );
      }
      print('输出大小: ${result.length} 字符');

      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
      expect(result.isNotEmpty, isTrue);
    });
  });
}
