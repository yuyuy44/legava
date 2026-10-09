import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
  });

  const fill = HighlightStyle(fill: 0x80FFF176);

  TextLine line({
    String text = '正文',
    List<LineHighlightRange> ranges = const [],
    bool onlyTextColumn = true,
    bool isImage = false,
    bool exceed = false,
  }) =>
      TextLine(
        text: text,
        onlyTextColumn: onlyTextColumn,
        isImage: isImage,
        exceed: exceed,
        highlightRanges: ranges,
      );

  final ranges = [const LineHighlightRange(start: 0, end: 2, style: fill)];

  group('shouldUseWholeLineDraw', () {
    test('有高亮时必须走整行绘制（不受 optimizeRender 影响）', () {
      // 这条锁住一个实测出来的 bug：optimizeRender 默认 false，
      // 若沿用 checkFastDraw() 判断，高亮代码永远不会执行。
      expect(line(ranges: ranges).shouldUseWholeLineDraw(), isTrue);
    });

    test('无高亮时不改变原有判定', () {
      // optimizeRender 默认关闭 → 原本走逐列，此处结果应与 checkFastDraw 一致
      final l = line();
      expect(l.shouldUseWholeLineDraw(), l.checkFastDraw());
    });

    test('有图片列时仍逐列', () {
      expect(line(ranges: ranges, isImage: true).shouldUseWholeLineDraw(),
          isFalse);
    });

    test('含非文本列时仍逐列', () {
      expect(
        line(ranges: ranges, onlyTextColumn: false).shouldUseWholeLineDraw(),
        isFalse,
      );
    });

    test('行超出时仍逐列', () {
      expect(line(ranges: ranges, exceed: true).shouldUseWholeLineDraw(),
          isFalse);
    });
  });
}
