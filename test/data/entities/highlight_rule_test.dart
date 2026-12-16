import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/highlight_rule.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  group('HighlightStyle 收敛', () {
    test('下划线宽度与距离超出区间会被收敛', () {
      final u = const HighlightUnderline(
        width: 999,
        distance: -50,
      ).normalized();
      expect(u.width, HighlightUnderline.maxWidth);
      expect(u.distance, HighlightUnderline.minDistance);
    });

    test('NaN / Infinity 回退默认值', () {
      final u = const HighlightUnderline(
        width: double.nan,
        distance: double.infinity,
      ).normalized();
      expect(u.width, HighlightUnderline.defaultWidth);
      expect(u.distance, HighlightUnderline.defaultDistance);
    });

    test('已在区间内时返回同一实例', () {
      const u = HighlightUnderline(width: 2, distance: 3);
      expect(identical(u.normalized(), u), isTrue);
    });

    test('阴影分量被收敛到 [-10,10] / [0,10]', () {
      final s = const HighlightShadow(radius: 50, dx: -99, dy: 99).normalized();
      expect(s.radius, 10);
      expect(s.dx, -10);
      expect(s.dy, 10);
    });

    test('字号与字距越界会被收敛', () {
      const s = HighlightStyle(fontSize: 500, letterSpacing: -20);
      expect(s.resolvedFontSize, 100);
      expect(s.resolvedLetterSpacing, -0.5);
    });

    test('非有限字号视为未设置', () {
      const s = HighlightStyle(fontSize: double.nan);
      expect(s.resolvedFontSize, isNull);
      expect(s.changesTextMetrics, isFalse);
    });
  });

  group('HighlightStyle 派生属性', () {
    test('默认样式为空', () {
      expect(const HighlightStyle().isEmpty, isTrue);
    });

    test('任意通道开启即非空', () {
      expect(const HighlightStyle(bold: true).isEmpty, isFalse);
      expect(const HighlightStyle(fill: 1).isEmpty, isFalse);
    });

    test('仅背景填充不需要逐列绘制', () {
      expect(const HighlightStyle(fill: 1).needsPerColumnDraw, isFalse);
    });

    test('改文字度量需要逐列绘制', () {
      expect(const HighlightStyle(fontSize: 20).needsPerColumnDraw, isTrue);
    });

    test('未指定填充形状时回退矩形', () {
      expect(
        const HighlightStyle().resolvedFillShape,
        HighlightFillShape.rectangle,
      );
    });
  });

  group('HighlightStyle.merge', () {
    test('已开启的通道覆盖基样式', () {
      final merged = HighlightStyle.merge(
        const HighlightStyle(textColor: 0xFF111111, fill: 0x22FFFFFF),
        const HighlightStyle(textColor: 0xFF222222),
      );
      expect(merged.textColor, 0xFF222222);
      // other 未设置 fill，保留 base
      expect(merged.fill, 0x22FFFFFF);
    });

    test('布尔位取或，无法关闭', () {
      final merged = HighlightStyle.merge(
        const HighlightStyle(bold: true),
        const HighlightStyle(),
      );
      expect(merged.bold, isTrue);
    });

    test('基样式为空时以 other 为准', () {
      final merged = HighlightStyle.merge(
        null,
        const HighlightStyle(textColor: 1, italic: true),
      );
      expect(merged.textColor, 1);
      expect(merged.italic, isTrue);
    });
  });

  group('标注预设样式', () {
    test('全部预设都可见且能 JSON 往返', () {
      // 手动划线靠预设兜底：若某个预设 isEmpty，划完就什么都看不见
      for (final preset in HighlightStyles.presets) {
        expect(preset.isEmpty, isFalse, reason: '预设样式必须可见');
        expect(
          HighlightStyle.fromJson(preset.toJson()),
          preset,
          reason: '预设必须能 JSON 往返',
        );
      }
    });

    test('visible 对空样式与 null 都兜底成第一个预设', () {
      expect(HighlightStyles.visible(null), HighlightStyles.presets.first);
      expect(
        HighlightStyles.visible(const HighlightStyle()),
        HighlightStyles.presets.first,
      );
      // 非空样式原样返回
      const custom = HighlightStyle(fill: 0x80FFF176);
      expect(HighlightStyles.visible(custom), custom);
    });
  });

  group('HighlightStyle JSON', () {
    test('往返一致', () {
      const s = HighlightStyle(
        fill: 0x80FFF176,
        fillShape: HighlightFillShape.pill,
        textColor: 0xFFD32F2F,
        bold: true,
        underline: HighlightUnderline(
          kind: HighlightUnderlineKind.wavy,
          color: 5,
          width: 2,
          distance: 1,
        ),
        strike: HighlightDeco(color: 9),
        shadow: HighlightShadow(radius: 4, dx: 1, dy: 2),
        fontPath: 'a.ttf',
        fontSize: 18,
        letterSpacing: 0.5,
        horizontalPadding: 12,
      );
      final restored = HighlightStyle.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
      );
      expect(restored, s);
    });

    test('未知枚举值回退默认', () {
      final s = HighlightStyle.fromJson({
        'fillShape': 'nope',
        'underline': {'kind': 'nope'},
      });
      expect(s.resolvedFillShape, HighlightFillShape.rectangle);
      expect(s.underline!.kind, HighlightUnderlineKind.solid);
    });
  });

  group('高亮独立左右边距', () {
    test('clamp 到 0–64dp 并参与 JSON 往返', () {
      const style = HighlightStyle(horizontalPadding: 120);
      expect(style.resolvedHorizontalPadding, 64);
      expect(
        HighlightStyle.fromJson(
          jsonDecode(jsonEncode(style.toJson())) as Map<String, dynamic>,
        ),
        style,
      );
      expect(
        const HighlightStyle(horizontalPadding: -4).resolvedHorizontalPadding,
        0,
      );
      expect(const HighlightStyle().resolvedHorizontalPadding, isNull);
    });

    test('显式边距让样式不再为空且需要逐列绘制', () {
      const style = HighlightStyle(horizontalPadding: 8);
      expect(style.isEmpty, isFalse);
      expect(style.needsPerColumnDraw, isTrue);
    });
  });

  group('HighlightRule 校验', () {
    test('空 pattern 无效', () {
      expect(HighlightRule(pattern: '').isValid(), isFalse);
    });

    test('字面量规则有效', () {
      expect(HighlightRule(pattern: 'abc').isValid(), isTrue);
    });

    test('合法正则有效', () {
      expect(HighlightRule(pattern: r'\d+', isRegex: true).isValid(), isTrue);
    });

    test('非法正则无效', () {
      expect(HighlightRule(pattern: '(', isRegex: true).isValid(), isFalse);
    });

    test('无名字时展示名退回 pattern', () {
      expect(HighlightRule(pattern: 'abc').displayName, 'abc');
      expect(HighlightRule(name: '名字', pattern: 'abc').displayName, '名字');
    });
  });

  group('HighlightRule 样式', () {
    test('applyStyle 写入并可读回', () {
      final rule = HighlightRule(pattern: 'a');
      rule.applyStyle(const HighlightStyle(bold: true));
      expect(rule.styleObj().bold, isTrue);
    });

    test('style 为空时返回默认样式', () {
      expect(HighlightRule().styleObj(), const HighlightStyle());
    });

    test('坏 JSON 不抛异常，退回默认样式', () {
      expect(HighlightRule(style: '{oops').styleObj(), const HighlightStyle());
    });

    test('样式解析结果被缓存', () {
      final rule = HighlightRule(pattern: 'a');
      rule.applyStyle(const HighlightStyle(bold: true));
      final first = rule.styleObj();
      expect(identical(first, rule.styleObj()), isTrue);
    });

    test('style 变更后缓存失效', () {
      final rule = HighlightRule(pattern: 'a');
      rule.applyStyle(const HighlightStyle(bold: true));
      final first = rule.styleObj();
      rule.applyStyle(const HighlightStyle(italic: true));
      final second = rule.styleObj();
      expect(identical(first, second), isFalse);
      expect(second.italic, isTrue);
      expect(second.bold, isFalse);
    });
  });

  group('HighlightRule 恢复兜底', () {
    test('空样式会被补上默认样式', () {
      final rule = HighlightRule(pattern: 'a', style: '');
      rule.normalizeForRestore();
      expect(rule.style, isNotEmpty);
    });

    test('非法 uuid 会被重生成', () {
      final rule = HighlightRule(pattern: 'a')..uuid = 'not-a-uuid';
      rule.normalizeForRestore();
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[0-9a-f]{4}-[0-9a-f]{12}$',
        ).hasMatch(rule.uuid),
        isTrue,
      );
    });

    test('非正超时会被重置', () {
      final rule = HighlightRule(pattern: 'a')..timeoutMillisecond = 0;
      rule.normalizeForRestore();
      expect(rule.timeoutMillisecond, HighlightRule.defaultTimeoutMilliseconds);
    });

    test('空白分组被置空', () {
      final rule = HighlightRule(pattern: 'a', group: '   ');
      rule.normalizeForRestore();
      expect(rule.group, isNull);
    });
  });

  group('HighlightRule JSON', () {
    test('往返一致', () {
      final rule = HighlightRule(
        id: 3,
        name: 'n',
        pattern: 'p',
        isRegex: true,
        scope: 's',
        isEnabled: false,
        style: '{}',
        order: 5,
        timeoutMillisecond: 123,
        group: 'g',
        applyToTitle: true,
        applyToBody: false,
      );
      final restored = HighlightRule.fromJson(
        jsonDecode(jsonEncode(rule.toJson())) as Map<String, dynamic>,
      );
      expect(restored.toJson(), rule.toJson());
    });

    test('缺失字段有默认值', () {
      final rule = HighlightRule.fromJson({});
      expect(rule.order, HighlightRule.defaultOrder);
      expect(rule.timeoutMillisecond, HighlightRule.defaultTimeoutMilliseconds);
      expect(rule.applyToBody, isTrue);
    });
  });

  group('toMatchRule', () {
    test('超时至少为 1 毫秒', () {
      final m = (HighlightRule(
        pattern: 'a',
      )..timeoutMillisecond = 0).toMatchRule();
      expect(m.timeoutMs, 1);
    });

    test('样式传给匹配器', () {
      final rule = HighlightRule(pattern: 'a');
      rule.applyStyle(const HighlightStyle(fill: 7));
      expect(rule.toMatchRule().style.fill, 7);
    });
  });

  group('HighlightRuleFile', () {
    test('往返一致', () {
      final file = HighlightRuleFile(
        rules: [
          HighlightRule(pattern: 'a'),
          null,
        ],
      );
      final restored = HighlightRuleFile.fromJson(
        jsonDecode(jsonEncode(file.toJson())) as Map<String, dynamic>,
      );
      expect(restored.type, HighlightRuleFile.typeValue);
      expect(restored.rules!.length, 2);
      expect(restored.rules!.last, isNull);
    });
  });
}
