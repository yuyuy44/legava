import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/highlight_rule.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/ui/highlight/edit/highlight_rule_edit_dialog.dart';
import 'package:legava/utils/app_i18n.dart';

/// 验证编辑对话框的样式收集
///
/// 测试**直接调用对话框在用的那个函数**（buildHighlightStyleFromForm），
/// 而不是另写一套等价逻辑——之前就是这么漏掉 bug 的：fillShape 一直读
/// base.fillShape（用户选的没生效），而测试用自己的代码，照样全绿。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const uuid = '00000000-0000-4000-8000-000000000001';

  /// 走完整链路：表单 → 样式 → 规则 → 序列化 → 反序列化
  HighlightStyle roundTrip({
    int fill = 0xFFFFFF00,
    HighlightFillShape? fillShape,
    bool box = false,
    bool emphasis = false,
    double pillPaddingScale = 1,
    HighlightUnderlineKind? underlineKind,
    double underlineWidth = HighlightUnderline.defaultWidth,
    double underlineDistance = HighlightUnderline.defaultDistance,
    HighlightStyle base = const HighlightStyle(),
  }) {
    final rule = HighlightRule(id: 0, uuid: uuid, name: 'n', pattern: 'p');
    rule.applyStyle(
      buildHighlightStyleFromForm(
        fill: fill,
        fillShape: fillShape,
        textColor: 0,
        bold: false,
        italic: false,
        underlineKind: underlineKind,
        underlineWidth: underlineWidth,
        underlineDistance: underlineDistance,
        strike: false,
        box: box,
        emphasis: emphasis,
        pillPaddingScale: pillPaddingScale,
        base: base,
      ),
    );
    // 重新解析，确保值真的落到了样式 JSON 里
    final restored = HighlightRule(
      id: 0,
      uuid: uuid,
      name: 'n',
      pattern: 'p',
      style: rule.style,
    );
    return restored.styleObj();
  }

  test('六种填充形状都能保存并还原', () {
    for (final shape in HighlightFillShape.values) {
      expect(roundTrip(fillShape: shape).resolvedFillShape, shape,
          reason: '$shape 必须能从样式 JSON 还原');
      expect(roundTrip(fillShape: shape).fillShape, shape,
          reason: '$shape 必须显式写入，而不是依赖默认值');
    }
  });

  test('未设置填充形状时不写入（等同矩形）', () {
    final style = roundTrip();
    expect(style.fillShape, isNull);
    expect(style.resolvedFillShape, HighlightFillShape.rectangle);
  });

  test('方框与着重号按勾选写入/不写入', () {
    expect(roundTrip(box: true).box, isNotNull);
    expect(roundTrip(emphasis: true).emphasis, isNotNull);
    expect(roundTrip().box, isNull);
    expect(roundTrip().emphasis, isNull);
  });

  test('胶囊边距能保存并还原', () {
    final style = roundTrip(
      fillShape: HighlightFillShape.pill,
      pillPaddingScale: 0.5,
    );
    expect(style.resolvedPillPaddingScale, 0.5);
  });

  test('下划线的粗细与距离能保存并还原', () {
    // 宽度与距离此前只有数据字段、没有 UI 入口，这里锁住「UI 的值真的写进样式」。
    // 若哪天又漏接（像 fillShape 那样读 base），width/distance 会退回默认值。
    final style = roundTrip(
      underlineKind: HighlightUnderlineKind.wavy,
      underlineWidth: 3,
      underlineDistance: 8,
    );
    expect(style.underline, isNotNull);
    expect(style.underline!.kind, HighlightUnderlineKind.wavy);
    expect(style.underline!.width, 3, reason: '粗细必须写入，不能退回默认 1');
    expect(style.underline!.distance, 8, reason: '距离必须写入，不能退回默认 0');
  });

  test('未选线型时不写入下划线', () {
    final style = roundTrip();
    expect(style.underline, isNull);
  });

  test('未暴露的样式位保持原样', () {
    const base = HighlightStyle(
      shadow: HighlightShadow(color: 0xFF123456),
      fontSize: 20,
      letterSpacing: 1.5,
    );
    final style = roundTrip(base: base);
    expect(style.shadow, base.shadow);
    expect(style.fontSize, base.fontSize);
    expect(style.letterSpacing, base.letterSpacing);
  });

  test('胶囊边距文案的 %% 会被转义成单个百分号', () {
    // 上游是 Java String.format 模板「边距 %1$d%%」
    expect(AppI18n.format('边距 %1\$d%%', [100]), '边距 100%');
  });
}
