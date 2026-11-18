import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/word_boundary.dart';

/// 长按选词边界：对齐上游 BreakIterator.getWordInstance
/// 关键是索引坐标系必须与调用方 charData.length（UTF-16 code unit）一致。
void main() {
  String slice(String text, (int, int) range) =>
      text.substring(range.$1, range.$2);

  test('英文单词取整词，不含两侧空格', () {
    const text = 'hello world';
    expect(slice(text, findWordBoundary(text, 2)), 'hello');
    expect(slice(text, findWordBoundary(text, 8)), 'world');
  });

  test('中文取单字（对齐上游中文分词口径）', () {
    const text = '中文测试';
    expect(slice(text, findWordBoundary(text, 0)), '中');
    expect(slice(text, findWordBoundary(text, 2)), '测');
  });

  test('数字与下划线属于单词字符', () {
    const text = 'abc_123 end';
    expect(slice(text, findWordBoundary(text, 5)), 'abc_123');
  });

  test('emoji 代理对不被切开：返回 UTF-16 长度而非 rune 长度', () {
    const text = 'A😀B'; // 😀 占 2 个 UTF-16 code unit
    expect(text.length, 4);
    final range = findWordBoundary(text, 1); // 点在 emoji 上
    expect(range.$1, 1);
    expect(range.$2, 3, reason: 'emoji 必须整体选中，不能只选半个代理对');
    expect(slice(text, range), '😀');
  });

  test('ZWJ 组合 emoji（家庭）作为一个字形簇整体选中', () {
    final family = String.fromCharCodes([
      0x1F468, 0x200D, 0x1F469, 0x200D, 0x1F467,
    ]);
    final text = 'x${family}y';
    final range = findWordBoundary(text, 1);
    expect(slice(text, range), family);
    expect(range.$2 - range.$1, family.length);
  });

  test('中英混排边界不跨界', () {
    const text = '阅读hello世界';
    expect(slice(text, findWordBoundary(text, 0)), '阅');
    expect(slice(text, findWordBoundary(text, 2)), 'hello');
    expect(slice(text, findWordBoundary(text, 7)), '世');
  });

  test('越界位置返回空区间，不抛异常', () {
    expect(findWordBoundary('', 0), (0, 0));
    expect(findWordBoundary('abc', -1), (0, 0));
    expect(findWordBoundary('abc', 99), (3, 3));
  });
}
