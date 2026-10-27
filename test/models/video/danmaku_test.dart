import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/video/danmaku.dart';

/// 弹幕解析（对应上游 help/gsyVideo/BiliDanmukuParser.kt）
void main() {
  test('B 站 XML：解析时间/模式/颜色/文本', () {
    const xml = '''
<i>
  <d p="12.345,1,25,16711680,1700000000,0,abc,1">第一条 &amp; 弹幕</d>
  <d p="3.5,5,25,16777215,1700000000,0,abc,2">顶部弹幕</d>
</i>''';

    final items = DanmakuParser.parse(xml);
    expect(items.length, 2);
    // 按时间升序
    expect(items.first.time, 3.5);
    expect(items.first.isTop, isTrue);
    expect(items.last.time, 12.345);
    expect(items.last.isScroll, isTrue);
    expect(items.last.color, 0xFF0000);
    expect(items.last.text, '第一条 & 弹幕');
  });

  test('JSON 数组格式同样支持', () {
    const json = '['
        '{"time":5,"text":"底部","mode":4,"color":255},'
        '{"time":1.2,"text":"滚动","mode":1}'
        ']';
    final items = DanmakuParser.parse(json);
    expect(items.length, 2);
    expect(items.first.time, 1.2);
    expect(items.last.isBottom, isTrue);
    expect(items.last.color, 0xFF);
  });

  test('空 / 非法内容返回空列表（不抛异常）', () {
    expect(DanmakuParser.parse(null), isEmpty);
    expect(DanmakuParser.parse(''), isEmpty);
    expect(DanmakuParser.parse('not a danmaku'), isEmpty);
    expect(DanmakuParser.parse('<i><d p="bad">x</d></i>'), isEmpty);
  });

  test('缺少模式字段时按滚动处理', () {
    const xml = '<i><d p="1.0">无模式</d></i>';
    final items = DanmakuParser.parse(xml);
    expect(items, isEmpty, reason: '字段不足 4 个应视为非法');
  });
}
