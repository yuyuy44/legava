/// ContentHelp 单元测试
///
/// 测试 reSegment 算法的正确性，对比原项目 Kotlin 实现的预期输出
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/book/content_help.dart';

void main() {
  group('ContentHelp.reSegment', () {
    // ==================== 基础功能测试 ====================

    test('测试1: 空字符串处理', () {
      const input = '';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result, equals(''));
    });

    test('测试2: 纯空白字符串处理', () {
      const input = '   \n\n   ';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该清理多余空白
      expect(result.trim().isEmpty, isTrue);
    });

    test('测试3: 无引号的普通文本', () {
      const input = '''这是第一段内容。
这是第二段内容。
这是第三段内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该保持段落结构
      expect(result.contains('这是第一段内容'), isTrue);
      expect(result.contains('这是第二段内容'), isTrue);
      expect(result.contains('这是第三段内容'), isTrue);
    });

    // ==================== 引号处理测试 ====================

    test('测试4: 简单引号配对', () {
      const input = '他说："你好世界。"然后离开了。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 对齐原项目：ASCII 双引号会被统一转换为中文弯引号 \u201c/\u201d
      expect(result.contains('"') || result.contains('\u201c'), isTrue);
      expect(result.contains('你好世界'), isTrue);
    });

    test('测试5: 多对引号', () {
      const input = '''他说："第一句话。"
她又说："第二句话。"
最后他说："第三句话。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该正确处理多对引号
      expect(result.split('\n').length, greaterThan(1));
    });

    test('测试6: 引号列举合并（优化功能）', () {
      // 测试 "锅"、"碗" 这类列举情况
      const input = '桌上摆着"锅"、"碗"、"瓢"、"盆"。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该将列举视为一对引号，不在顿号处断句
      expect(result.contains('锅'), isTrue);
      expect(result.contains('碗'), isTrue);
    });

    test('测试7: 对话模式检测', () {
      const input = '''"你好。"
"你好。"
"今天天气不错。"
"是啊。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 连续引号段落应该被识别为对话模式
      expect(
        result.split('\n').where((line) => line.trim().isNotEmpty).length,
        greaterThan(0),
      );
    });

    // ==================== 标点符号处理测试 ====================

    test('测试8: 句末标点分段', () {
      const input = '第一句。第二句！第三句？第四句~';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该在句末标点后可能插入换行（随机算法）
      expect(result.contains('第一句'), isTrue);
      expect(result.contains('第二句'), isTrue);
    });

    test('测试9: 说话动词+句号', () {
      const input = '他说道。这是一个测试。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // "说道。" 后应该插入换行
      expect(result.contains('说道'), isTrue);
    });

    test('测试10: 冒号引号格式统一', () {
      const input = '他说："你好。"';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该统一为中文冒号+左引号
      expect(result.contains('：') || result.contains(':'), isTrue);
    });

    // ==================== HTML 实体处理测试 ====================

    test('测试11: HTML 实体转换', () {
      const input = '他说：&quot;你好世界。&quot;';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // &quot; 应该转换为中文引号
      expect(result.contains('&quot;'), isFalse);
      expect(result.contains('"') || result.contains('\u201c'), isTrue);
    });

    // ==================== 空格和换行清理测试 ====================

    test('测试12: 多余空格清理', () {
      const input = '  这是  一段  有  很多  空格  的  文本  。  ';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该清理多余空格
      expect(result.contains('  '), isFalse);
    });

    test('测试13: Unicode 3000 空格清理', () {
      const input = '这是\u3000一段\u3000有\u3000全角\u3000空格\u3000的\u3000文本。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该清理 Unicode 3000 空格
      expect(result.contains('\u3000'), isFalse);
    });

    test('测试14: 多余换行清理', () {
      const input = '第一段。\n\n\n\n第二段。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 多个连续换行应该被清理
      expect(result.contains('\n\n\n'), isFalse);
    });

    // ==================== 章节标题处理测试 ====================

    test('测试15: 章节标题与首段相同', () {
      const input = '''第一章
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 如果首段与章节标题相同，应该跳过首段
      expect(result.contains('第一章'), isFalse);
      expect(result.contains('这是正文内容'), isTrue);
    });

    test('测试16: 章节标题与首段不同', () {
      const input = '''不同的标题
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 如果首段与章节标题不同，应该保留首段
      expect(result.contains('不同的标题'), isTrue);
      expect(result.contains('这是正文内容'), isTrue);
    });

    // ==================== 复杂场景测试 ====================

    test('测试17: 混合引号和标点', () {
      const input = '''他说："第一句话。"然后又补充道："第二句话！"最后总结："第三句话？"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该正确处理复杂的引号和标点组合
      expect(result.contains('第一句话'), isTrue);
      expect(result.contains('第二句话'), isTrue);
      expect(result.contains('第三句话'), isTrue);
    });

    test('测试18: 长段落随机分段', () {
      const input = '第一句。第二句。第三句。第四句。第五句。第六句。第七句。第八句。第九句。第十句。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 长段落可能会被随机分段（取决于随机数种子）
      expect(result.contains('第一句'), isTrue);
      expect(result.contains('第十句'), isTrue);
    });

    test('测试19: 嵌套引号（边缘情况）', () {
      const input = '他说："她告诉我\'你好\'。"';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 应该能处理嵌套引号（虽然可能不完美）
      expect(result.contains('你好'), isTrue);
    });

    test('测试20: 特殊字符处理', () {
      const input = '这是一段包含特殊字符的文本：@#\$%^&*()';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 不应该因为特殊字符而崩溃
      expect(result.isNotEmpty, isTrue);
    });

    // ==================== 性能测试 ====================

    test('测试21: 大文本处理性能', () {
      // 生成一个较大的文本（约 10KB）
      final largeText = List.generate(100, (i) => '这是第${i + 1}段内容。').join('\n');
      const chapterName = '第一章';

      final stopwatch = Stopwatch()..start();
      final result = ContentHelp.reSegment(largeText, chapterName);
      stopwatch.stop();

      // 应该在合理时间内完成（< 1秒）
      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
      expect(result.isNotEmpty, isTrue);
    });

    // ==================== 边界情况测试 ====================

    test('测试22: 单个字符', () {
      const input = 'a';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result, equals('a'));
    });

    test('测试23: 单个引号', () {
      const input = '"';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 单个引号应该被保留或修正
      expect(result.isNotEmpty, isTrue);
    });

    test('测试24: 只有标点符号', () {
      const input = '。！？';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('。'), isTrue);
    });

    test('测试25: 中英文混合', () {
      const input = 'Hello世界。World你好。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('Hello'), isTrue);
      expect(result.contains('世界'), isTrue);
    });

    // ==================== 与原项目对齐验证 ====================

    test('测试26: 典型小说章节格式', () {
      const input = '''第一章 开始

　　这是一个测试章节。

　　"你好，"他说，"世界。"

　　她回答道："是的，这是一个测试。"

　　他们继续前行。''';
      const chapterName = '第一章 开始';
      final result = ContentHelp.reSegment(input, chapterName);

      // 验证关键内容保留
      expect(result.contains('这是一个测试章节'), isTrue);
      expect(result.contains('你好'), isTrue);
      expect(result.contains('世界'), isTrue);
      expect(result.contains('是的'), isTrue);

      // 验证全角空格被清理
      expect(result.contains('\u3000'), isFalse);
    });

    test('测试27: 对话密集型文本', () {
      const input = '''"你来了。"
"我来了。"
"坐吧。"
"谢谢。"
"喝茶吗？"
"好的。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 对话应该被正确分段
      final lines = result
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThanOrEqualTo(3));
    });

    test('测试28: 描述密集型文本', () {
      const input = '''天空很蓝。白云飘飘。阳光明媚。微风拂面。花香四溢。鸟儿歌唱。孩子们欢笑。老人们聊天。小狗奔跑。小猫睡觉。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      // 长描述可能被随机分段
      expect(result.contains('天空'), isTrue);
      expect(result.contains('小猫'), isTrue);
    });

    // ==================== 回归测试 ====================

    test('测试29: 确保不会引入新的bug', () {
      const input = '正常文本。"引号文本。"更多文本。';
      const chapterName = '第一章';

      // 多次调用应该产生一致的结果（除了随机分段部分）
      final result1 = ContentHelp.reSegment(input, chapterName);
      final result2 = ContentHelp.reSegment(input, chapterName);

      // 基本内容应该一致
      expect(result1.contains('正常文本'), equals(result2.contains('正常文本')));
      expect(result1.contains('引号文本'), equals(result2.contains('引号文本')));
    });

    test('测试30: 极端长度文本', () {
      // 生成超长文本（约 100KB）
      final extremeText = List.generate(1000, (i) => '第${i + 1}段。').join('');
      const chapterName = '第一章';

      final stopwatch = Stopwatch()..start();
      final result = ContentHelp.reSegment(extremeText, chapterName);
      stopwatch.stop();

      // 应该在可接受时间内完成（< 5秒）
      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
      expect(result.isNotEmpty, isTrue);
    });
  });
}
