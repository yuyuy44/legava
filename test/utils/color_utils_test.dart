import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava/utils/color_utils.dart';

void main() {
  group('ColorUtils 文本配色', () {
    test('浅色背景使用 87% 黑作为主文字色', () {
      expect(ColorUtils.getPrimaryTextColor(true), const Color(0xDE000000));
    });

    test('深色背景使用纯白作为主文字色', () {
      expect(ColorUtils.getPrimaryTextColor(false), const Color(0xFFFFFFFF));
    });

    test('浅色背景次要文字色为 54% 黑', () {
      expect(ColorUtils.getSecondaryTextColor(true), const Color(0x8A000000));
    });

    test('深色背景次要文字色为纯白（对齐原项目而非 B3FFFFFF）', () {
      // 原项目在深色背景返回 md_dark_primary_text(#FFFFFFFF)，不是 md_dark_secondary
      expect(ColorUtils.getSecondaryTextColor(false), const Color(0xFFFFFFFF));
    });

    test('禁用态次要文字色按明暗取值', () {
      expect(
        ColorUtils.getSecondaryDisabledTextColor(true),
        const Color(0x42000000),
      );
      expect(
        ColorUtils.getSecondaryDisabledTextColor(false),
        const Color(0x42FFFFFF),
      );
    });
  });

  group('ColorUtils 明暗判断', () {
    test('白色为浅色、黑色非浅色', () {
      expect(ColorUtils.isColorLight(Colors.white), isTrue);
      expect(ColorUtils.isColorLight(Colors.black), isFalse);
    });

    test('黑色为深色、白色非深色', () {
      expect(ColorUtils.isDarkColor(Colors.black), isTrue);
      expect(ColorUtils.isDarkColor(Colors.white), isFalse);
    });

    test('对比色：深底配白字、浅底配黑字', () {
      expect(ColorUtils.getContrastColor(Colors.black), Colors.white);
      expect(ColorUtils.getContrastColor(Colors.white), Colors.black);
    });
  });

  group('ColorUtils 颜色变换', () {
    test('lighten 提高亮度', () {
      final original = HSLColor.fromColor(const Color(0xFF808080));
      final lightened = HSLColor.fromColor(
        ColorUtils.lighten(const Color(0xFF808080), 0.2),
      );
      expect(lightened.lightness, greaterThan(original.lightness));
    });

    test('darken 降低亮度且被 clamp 在 0 以下不越界', () {
      final darkened = HSLColor.fromColor(ColorUtils.darken(Colors.white, 0.5));
      expect(darkened.lightness, lessThan(1.0));
      expect(darkened.lightness, greaterThanOrEqualTo(0.0));
    });

    test('darkenColor 将 HSV 的 V 分量乘以 0.9', () {
      // 使用纯红（V=1.0）。不能用 Colors.red：它是 #F44336，V≈0.957。
      const pureRed = Color(0xFFFF0000);
      final result = HSVColor.fromColor(ColorUtils.darkenColor(pureRed));
      // Color 以 8 位整数存储，V=0.9 经 255 量化后约为 229/255≈0.898，
      // 故容差取 0.01 而非更小值。
      expect(result.value, closeTo(0.9, 0.01));
    });

    test('withAlpha 将透明度钳制在 0~1', () {
      expect(ColorUtils.withAlpha(Colors.red, 2.0).a, 1.0);
      expect(ColorUtils.withAlpha(Colors.red, -1.0).a, 0.0);
      expect(ColorUtils.withAlpha(Colors.red, 0.5).a, 0.5);
    });

    test('lerpColors 将插值系数钳制在 0~1', () {
      // t 越界时不应抛异常，且等价于端点
      expect(
        ColorUtils.lerpColors(Colors.black, Colors.white, -1.0),
        ColorUtils.lerpColors(Colors.black, Colors.white, 0.0),
      );
      expect(
        ColorUtils.lerpColors(Colors.black, Colors.white, 2.0),
        ColorUtils.lerpColors(Colors.black, Colors.white, 1.0),
      );
    });
  });

  group('ColorUtils 字符串与颜色互转', () {
    test('hexToColor 支持 #RRGGBB', () {
      // 注意：不能用 Colors.red——它是 Material 调色板的 #F44336，
      // 而 #FF0000 解析出的是纯红。
      expect(ColorUtils.hexToColor('#FF0000'), const Color(0xFFFF0000));
    });

    test('hexToColor 支持带透明度的 8 位十六进制', () {
      expect(ColorUtils.hexToColor('FFFF0000'), const Color(0xFFFF0000));
    });

    test('hexToColor 对非法输入返回 null', () {
      expect(ColorUtils.hexToColor('invalid'), isNull);
      expect(ColorUtils.hexToColor(''), isNull);
      expect(ColorUtils.hexToColor('#FFF'), isNull); // 长度既非 6 也非 8
    });

    test('stringToColor 对同一字符串结果稳定', () {
      final a = ColorUtils.stringToColor('legado');
      final b = ColorUtils.stringToColor('legado');
      expect(a, b, reason: '同一输入应映射到同一颜色');
    });

    test('stringToColor 对空字符串回退为灰色', () {
      expect(ColorUtils.stringToColor(''), Colors.grey);
    });

    test('stringToColor 对不同字符串通常产生不同颜色', () {
      expect(
        ColorUtils.stringToColor('aaa'),
        isNot(ColorUtils.stringToColor('bbb')),
      );
    });
  });
}
