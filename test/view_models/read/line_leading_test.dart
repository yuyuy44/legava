// 行距 leading 均分：额外行距不能全堆在行盒下方，
// 否则自定义字体的顶部字形（引号等）会贴到上一行。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/font_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('halfLeading 把行盒扩到完整行距并下移 baseline', () {
    final metrics = FontMetrics(ascent: 15, descent: 5);
    final line = TextLine();

    // 字号 20，行距 1.2 → 每行推进 24，halfLeading = 2
    line.upTopBottom(0, 20, metrics, halfLeading: 2);

    expect(line.lineTop, 0);
    expect(line.lineBottom, 24, reason: '行盒应覆盖完整行距 20+2*2');
    expect(line.lineBase, 17, reason: 'baseline 下移半份 leading: 24-5-2');

    // 下一行紧接上一行行盒，不留空隙
    final next = TextLine();
    next.upTopBottom(24, 20, metrics, halfLeading: 2);
    expect(next.lineTop, line.lineBottom);
  });

  test('行距为 1.0 时行为与上游一致', () {
    final metrics = FontMetrics(ascent: 15, descent: 5);
    final line = TextLine();
    line.upTopBottom(0, 20, metrics, halfLeading: 0);
    expect(line.lineTop, 0);
    expect(line.lineBottom, 20);
    expect(line.lineBase, 15);
  });
}
