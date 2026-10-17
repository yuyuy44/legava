import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/read/ink_bounds.dart';

/// 墨迹边界测量（离屏渲染 + 像素扫描）
///
/// 这里只校验"能测出合理结果且与缓存一致"，不断言具体字体的墨迹宽度
/// —— 测试环境的回退字体未必有真实的中文标点字形。
void main() {
  testWidgets('能测出墨迹边界且落在字宽范围内', (tester) async {
    const style = TextStyle(fontSize: 20, color: Color(0xFF000000));
    final measurer = InkBoundsMeasurer(style);

    // 用拉丁字符：测试环境未必装有中文字体，中文标点可能被渲染成空白
    // （那会导致测不出墨迹）。这里验证的是测量机制本身。
    final bounds = await measurer.measure('W');
    expect(bounds, isNotNull);
    expect(bounds!.left, greaterThanOrEqualTo(0));
    expect(bounds.right, greaterThan(bounds.left));
    // 墨迹不应超出排布宽度太多（留了 pad 仍越界说明扫描有问题）
    expect(bounds.right, lessThan(40));
  });

  testWidgets('结果被缓存，重复测量返回同一对象', (tester) async {
    const style = TextStyle(fontSize: 20, color: Color(0xFF000000));
    final measurer = InkBoundsMeasurer(style);

    expect(measurer.cached('i'), isNull, reason: '测量前没有缓存');
    final first = await measurer.measure('i');
    expect(measurer.cached('i'), same(first));
    final second = await measurer.measure('i');
    expect(second, same(first));
  });

  testWidgets('清空缓存后需要重测', (tester) async {
    const style = TextStyle(fontSize: 20, color: Color(0xFF000000));
    final measurer = InkBoundsMeasurer(style);

    await measurer.measure('l');
    measurer.clear();
    expect(measurer.cached('l'), isNull);
  });
}
