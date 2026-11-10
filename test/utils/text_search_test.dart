import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/text_search.dart';

/// 文本内查找纯函数（对应上游 HelpTextSearch.kt），供 TextDialog 页内查找
/// 与目录搜索高亮共用。
void main() {
  test('忽略大小写，返回所有命中区间', () {
    final ranges = findTextRanges('Hello hello HELLO', 'hello');
    expect(ranges.length, 3);
    expect(ranges[0], (start: 0, end: 5));
    expect(ranges[1], (start: 6, end: 11));
    expect(ranges[2], (start: 12, end: 17));
  });

  test('不重叠匹配', () {
    final ranges = findTextRanges('aaa', 'aa');
    expect(ranges.length, 1);
    expect(ranges.single, (start: 0, end: 2));
  });

  test('空文本 / 空关键词返回空', () {
    expect(findTextRanges('', 'a'), isEmpty);
    expect(findTextRanges('abc', ''), isEmpty);
  });

  test('没有命中返回空', () {
    expect(findTextRanges('abc', 'z'), isEmpty);
  });

  test('循环切换匹配下标', () {
    expect(cycleTextMatchIndex(0, -1, 3), 2);
    expect(cycleTextMatchIndex(2, 1, 3), 0);
    expect(cycleTextMatchIndex(1, 1, 3), 2);
    expect(cycleTextMatchIndex(0, 1, 0), -1);
  });
}
