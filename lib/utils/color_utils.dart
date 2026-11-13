import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// 颜色工具类 - 对应原 Android 项目的 ColorUtils.kt
class ColorUtils {
  /// 随机颜色生成器
  static final Random _random = Random();

  /// 生成随机颜色
  static Color randomColor() {
    return Color.fromARGB(
      255,
      _random.nextInt(256),
      _random.nextInt(256),
      _random.nextInt(256),
    );
  }

  /// 生成柔和的随机颜色（避免过于鲜艳）
  static Color randomSoftColor() {
    final hue = _random.nextDouble() * 360;
    final saturation = 0.3 + _random.nextDouble() * 0.4; // 30-70%
    final lightness = 0.5 + _random.nextDouble() * 0.3; // 50-80%

    return HSLColor.fromAHSL(1.0, hue, saturation, lightness).toColor();
  }

  /// 根据字符串生成固定颜色（用于头像等）
  static Color stringToColor(String str) {
    if (str.isEmpty) return Colors.grey;

    int hash = 0;
    for (int i = 0; i < str.length; i++) {
      hash = str.codeUnitAt(i) + ((hash << 5) - hash);
    }

    final hue = (hash % 360).toDouble();
    return HSLColor.fromAHSL(1.0, hue, 0.5, 0.6).toColor();
  }

  /// 颜色变亮
  static Color lighten(Color color, [double amount = 0.1]) {
    final hsl = HSLColor.fromColor(color);
    final lightness = (hsl.lightness + amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }

  /// 颜色变暗
  static Color darken(Color color, [double amount = 0.1]) {
    final hsl = HSLColor.fromColor(color);
    final lightness = (hsl.lightness - amount).clamp(0.0, 1.0);
    return hsl.withLightness(lightness).toColor();
  }

  /// 调整透明度
  static Color withAlpha(Color color, double alpha) {
    final normalizedAlpha = alpha.clamp(0.0, 1.0);
    return color.withValues(alpha: normalizedAlpha);
  }

  /// 计算两个颜色的渐变中间色
  static Color lerpColors(Color a, Color b, double t) {
    final tClamped = t.clamp(0.0, 1.0);
    return Color.lerp(a, b, tClamped)!;
  }

  /// 判断颜色是否适合白色文字
  static bool isDarkColor(Color color) {
    // 计算亮度（使用新的 .r, .g, .b API）
    final luminance =
        (0.299 * (color.r * 255.0).round() +
            0.587 * (color.g * 255.0).round() +
            0.114 * (color.b * 255.0).round()) /
        255;
    return luminance < 0.5;
  }

  /// 判断颜色是否为浅色（对齐原项目 ColorUtils.isColorLight）
  /// 原项目使用 `ColorUtils.calculateLuminance(color) >= 0.5`
  static bool isColorLight(Color color) {
    return color.computeLuminance() >= 0.5;
  }

  /// 颜色变暗（对齐原项目 ColorUtils.darkenColor）
  /// 原项目通过 shiftColor(color, 0.9f) 将 HSV 的 V 分量乘以 0.9
  /// 注意：与 [darken] 不同，darken 操作 HSL 的 L 分量；此方法操作 HSV 的 V 分量
  static Color darkenColor(Color color) {
    final hsv = HSVColor.fromColor(color);
    return hsv.withValue((hsv.value * 0.9).clamp(0.0, 1.0)).toColor();
  }

  /// 获取对比色（用于文字）
  static Color getContrastColor(Color backgroundColor) {
    return isDarkColor(backgroundColor) ? Colors.white : Colors.black;
  }

  /// 获取主文字色（对应原项目 getPrimaryTextColor）
  /// 浅色背景返回 md_light_primary_text (#DE000000, 87%黑)，
  /// 深色背景返回 md_dark_primary_text (#FFFFFFFF, 纯白)
  /// 注意：与 [getContrastColor] 不同，浅色背景使用 87% 黑而非纯黑，
  /// 视觉上更柔和，与原项目一致
  static Color getPrimaryTextColor(bool isBackgroundLight) {
    return isBackgroundLight
        ? const Color(0xDE000000)
        : const Color(0xFFFFFFFF);
  }

  /// 弹出菜单前景色（图标/勾选标记）
  ///
  /// 弹出菜单的背景是 `popupMenuTheme.color`（本项目 = 主题 backgroundColor），
  /// 和页面主体可能不同；写死颜色或依赖继承的 IconTheme 都会在某些主题下
  /// 变成「深色图标 + 深色菜单」，看起来像没渲染。统一按菜单实际背景算对比色。
  static Color popupMenuForeground(ThemeData theme) {
    // 优先直接复用菜单**文字**的颜色：菜单文字一定是可读的（主题里显式给了
    // labelTextStyle/textStyle），图标跟它保持一致就不会出现「文字看得清、
    // 图标看不清」这种割裂。只有主题没给文字色时才回落到按背景算对比色。
    final textStyle =
        theme.popupMenuTheme.labelTextStyle?.resolve(<WidgetState>{}) ??
        theme.popupMenuTheme.textStyle;
    final textColor = textStyle?.color;
    if (textColor != null) return textColor;
    final bg = theme.popupMenuTheme.color ?? theme.colorScheme.surface;
    return getPrimaryTextColor(isColorLight(bg));
  }

  /// 获取次要文字色（对应原项目 getSecondaryTextColor）
  /// 注意：原项目在 dark=false（深色背景）时返回 md_dark_primary_text(#FFFFFFFF)
  /// 而非 md_dark_secondary(#B3FFFFFF)，此处严格对齐该行为
  /// 浅色背景返回 md_light_secondary (#8A000000, 54%黑)
  /// 深色背景返回 md_dark_primary_text (#FFFFFFFF, 纯白)
  static Color getSecondaryTextColor(bool isBackgroundLight) {
    return isBackgroundLight
        ? const Color(0x8A000000) // md_light_secondary
        : const Color(
            0xFFFFFFFF,
          ); // md_dark_primary_text (注意: 非 md_dark_secondary)
  }

  /// 获取次要文字禁用色（对应原项目 getSecondaryDisabledTextColor）
  /// 原项目使用 AppCompat 的 secondary_text_disabled_material_light/dark
  /// 这些值在 AOSP 中约为 26% 透明（黑/白），此处使用近似值
  static Color getSecondaryDisabledTextColor(bool isBackgroundLight) {
    return isBackgroundLight
        ? const Color(0x42000000) // secondary_text_disabled_material_light 近似
        : const Color(0x42FFFFFF); // secondary_text_disabled_material_dark 近似
  }

  /// 十六进制字符串转颜色
  static Color? hexToColor(String hexString) {
    try {
      String hex = hexString.replaceAll('#', '');

      if (hex.length == 6) {
        hex = 'FF$hex';
      } else if (hex.length != 8) {
        return null;
      }

      return Color(int.parse(hex, radix: 16));
    } catch (e) {
      return null;
    }
  }

  /// 颜色转十六进制字符串
  static String colorToHex(Color color, {bool includeAlpha = false}) {
    if (includeAlpha) {
      // 使用 toARGB32() 替代 .value
      return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
    } else {
      // 只取 RGB 部分
      final argb = color.toARGB32();
      return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    }
  }

  /// RGB 转颜色
  static Color rgb(int r, int g, int b) {
    return Color.fromARGB(
      255,
      r.clamp(0, 255),
      g.clamp(0, 255),
      b.clamp(0, 255),
    );
  }

  /// ARGB 转颜色
  static Color argb(int a, int r, int g, int b) {
    return Color.fromARGB(
      a.clamp(0, 255),
      r.clamp(0, 255),
      g.clamp(0, 255),
      b.clamp(0, 255),
    );
  }

  /// 获取 Material Design 色调
  static Color getMaterialShade(Color baseColor, int shade) {
    // shade: 50, 100, 200, ..., 900
    final factor = (shade / 500.0).clamp(0.1, 1.8);

    if (factor < 1.0) {
      return lighten(baseColor, (1.0 - factor) * 0.5);
    } else {
      return darken(baseColor, (factor - 1.0) * 0.5);
    }
  }

  /// 生成配色方案
  static Map<String, Color> generatePalette(Color baseColor) {
    return {
      '50': getMaterialShade(baseColor, 50),
      '100': getMaterialShade(baseColor, 100),
      '200': getMaterialShade(baseColor, 200),
      '300': getMaterialShade(baseColor, 300),
      '400': getMaterialShade(baseColor, 400),
      '500': baseColor,
      '600': getMaterialShade(baseColor, 600),
      '700': getMaterialShade(baseColor, 700),
      '800': getMaterialShade(baseColor, 800),
      '900': getMaterialShade(baseColor, 900),
    };
  }

  /// 计算颜色距离（用于颜色相似度比较）
  static double colorDistance(Color c1, Color c2) {
    // 使用新的 .r, .g, .b API（返回 0.0-1.0，需要转换为 0-255）
    final r1 = (c1.r * 255.0).round();
    final g1 = (c1.g * 255.0).round();
    final b1 = (c1.b * 255.0).round();
    final r2 = (c2.r * 255.0).round();
    final g2 = (c2.g * 255.0).round();
    final b2 = (c2.b * 255.0).round();

    final dr = r1 - r2;
    final dg = g1 - g2;
    final db = b1 - b2;
    return sqrt(dr * dr + dg * dg + db * db);
  }

  /// 判断两个颜色是否相似
  static bool areColorsSimilar(Color c1, Color c2, [double threshold = 30.0]) {
    return colorDistance(c1, c2) <= threshold;
  }
}
