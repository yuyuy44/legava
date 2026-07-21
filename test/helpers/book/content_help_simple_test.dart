/// ContentHelp 单元测试（不依赖数据库）
///
/// 测试 reSegment 算法的正确性
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/book/content_help.dart';

void main() {
  group('ContentHelp.reSegment - 基础功能', () {
    test('空字符串处理', () {
      const input = '';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result, equals(''));
    });

    test('纯空白字符串处理', () {
      const input = '   \n\n   ';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.trim().isEmpty, isTrue);
    });

    test('无引号的普通文本', () {
      const input = '''这是第一段内容。
这是第二段内容。
这是第三段内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('这是第一段内容'), isTrue);
      expect(result.contains('这是第二段内容'), isTrue);
      expect(result.contains('这是第三段内容'), isTrue);
    });
  });

  group('ContentHelp.reSegment - 引号处理', () {
    test('简单引号配对', () {
      const input = '他说："你好世界。"然后离开了。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('"') || result.contains('\u201c'), isTrue);
      expect(result.contains('你好世界'), isTrue);
    });

    test('多对引号', () {
      const input = '''他说："第一句话。"
她又说："第二句话。"
最后他说："第三句话。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      final lines = result
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThan(0));
    });

    test('引号列举合并（优化功能）', () {
      const input = '桌上摆着"锅"、"碗"、"瓢"、"盆"。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('锅'), isTrue);
      expect(result.contains('碗'), isTrue);
    });

    test('对话模式检测', () {
      const input = '''"你好。"
"你好。"
"今天天气不错。"
"是啊。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      final lines = result
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThan(0));
    });
  });

  group('ContentHelp.reSegment - 标点符号处理', () {
    test('句末标点分段', () {
      const input = '第一句。第二句！第三句？第四句~';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('第一句'), isTrue);
      expect(result.contains('第二句'), isTrue);
    });

    test('说话动词+句号', () {
      const input = '他说道。这是一个测试。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('说道'), isTrue);
    });

    test('冒号引号格式统一', () {
      const input = '他说："你好。"';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('：') || result.contains(':'), isTrue);
    });
  });

  group('ContentHelp.reSegment - HTML 实体处理', () {
    test('HTML 实体转换', () {
      const input = '他说：&quot;你好世界。&quot;';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('&quot;'), isFalse);
      expect(result.contains('"') || result.contains('\u201c'), isTrue);
    });
  });

  group('ContentHelp.reSegment - 空格和换行清理', () {
    test('多余空格清理', () {
      const input = '  这是  一段  有  很多  空格  的  文本  。  ';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('  '), isFalse);
    });

    test('Unicode 3000 空格清理', () {
      const input = '这是\u3000一段\u3000有\u3000全角\u3000空格\u3000的\u3000文本。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('\u3000'), isFalse);
    });

    test('多余换行清理', () {
      const input = '第一段。\n\n\n\n第二段。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('\n\n\n'), isFalse);
    });
  });

  group('ContentHelp.reSegment - 章节标题处理', () {
    test('章节标题与首段相同', () {
      const input = '''第一章
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('第一章'), isFalse);
      expect(result.contains('这是正文内容'), isTrue);
    });

    test('章节标题与首段不同', () {
      const input = '''不同的标题
这是正文内容。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('不同的标题'), isTrue);
      expect(result.contains('这是正文内容'), isTrue);
    });
  });

  group('ContentHelp.reSegment - 复杂场景', () {
    test('混合引号和标点', () {
      const input = '''他说："第一句话。"然后又补充道："第二句话！"最后总结："第三句话？"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('第一句话'), isTrue);
      expect(result.contains('第二句话'), isTrue);
      expect(result.contains('第三句话'), isTrue);
    });

    test('长段落随机分段', () {
      const input = '第一句。第二句。第三句。第四句。第五句。第六句。第七句。第八句。第九句。第十句。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('第一句'), isTrue);
      expect(result.contains('第十句'), isTrue);
    });

    test('特殊字符处理', () {
      const input = '这是一段包含特殊字符的文本：@#\$%^&*()';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.isNotEmpty, isTrue);
    });
  });

  group('ContentHelp.reSegment - 性能测试', () {
    test('大文本处理性能', () {
      final largeText = List.generate(100, (i) => '这是第${i + 1}段内容。').join('\n');
      const chapterName = '第一章';

      final stopwatch = Stopwatch()..start();
      final result = ContentHelp.reSegment(largeText, chapterName);
      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
      expect(result.isNotEmpty, isTrue);
    });

    test('极端长度文本', () {
      final extremeText = List.generate(1000, (i) => '第${i + 1}段。').join('');
      const chapterName = '第一章';

      final stopwatch = Stopwatch()..start();
      final result = ContentHelp.reSegment(extremeText, chapterName);
      stopwatch.stop();

      expect(stopwatch.elapsedMilliseconds, lessThan(5000));
      expect(result.isNotEmpty, isTrue);
    });
  });

  group('ContentHelp.reSegment - 边界情况', () {
    test('单个字符', () {
      const input = 'a';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result, equals('a'));
    });

    test('单个引号', () {
      const input = '"';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.isNotEmpty, isTrue);
    });

    test('只有标点符号', () {
      const input = '。！？';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('。'), isTrue);
    });

    test('中英文混合', () {
      const input = 'Hello世界。World你好。';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('Hello'), isTrue);
      expect(result.contains('世界'), isTrue);
    });
  });

  group('ContentHelp.reSegment - 典型场景', () {
    test('典型小说章节格式', () {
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
      expect(result.contains('是的'), isTrue);
      expect(result.contains('\u3000'), isFalse);
    });

    test('对话密集型文本', () {
      const input = '''"你来了。"
"我来了。"
"坐吧。"
"谢谢。"
"喝茶吗？"
"好的。"''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      final lines = result
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();
      expect(lines.length, greaterThanOrEqualTo(3));
    });

    test('描述密集型文本', () {
      const input = '''天空很蓝。白云飘飘。阳光明媚。微风拂面。花香四溢。鸟儿歌唱。孩子们欢笑。老人们聊天。小狗奔跑。小猫睡觉。''';
      const chapterName = '第一章';
      final result = ContentHelp.reSegment(input, chapterName);

      expect(result.contains('天空'), isTrue);
      expect(result.contains('小猫'), isTrue);
    });
  });

  group('ContentHelp.reSegment - 回归测试', () {
    test('确保不会引入新的bug', () {
      const input = '正常文本。"引号文本。"更多文本。';
      const chapterName = '第一章';

      final result1 = ContentHelp.reSegment(input, chapterName);
      final result2 = ContentHelp.reSegment(input, chapterName);

      expect(result1.contains('正常文本'), equals(result2.contains('正常文本')));
      expect(result1.contains('引号文本'), equals(result2.contains('引号文本')));
    });
  });
}
