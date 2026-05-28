import 'package:flutter/painting.dart'; // TextPainter, TextSpan
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 文本测量工具 - 对应原 Android 项目的 TextMeasure.kt
///
/// 用于缓存字符宽度以提高排版性能
class TextMeasure {
  final TextPainter _painter;

  double _chineseCommonWidth = 0.0;
  final Map<int, double> _asciiWidths = {};
  final Map<int, double> _codePointWidths = {};

  TextMeasure(TextStyle textStyle)
    : _painter = TextPainter(textDirection: TextDirection.ltr) {
    final letterSpacing = ReadBookConfig.shareConfig?.letterSpacing ?? 0.1;
    final styleWithSpacing = textStyle.copyWith(letterSpacing: letterSpacing);
    _painter.text = TextSpan(text: '', style: styleWithSpacing);
    _chineseCommonWidth = _measureSingleChar('一');
  }

  /// 测量单个字符的宽度
  double _measureSingleChar(String char) {
    _painter.text = TextSpan(text: char);
    _painter.layout();
    return _painter.width;
  }

  /// 测量 Unicode code point 的宽度
  double _measureCodePoint(int codePoint) {
    if (codePoint < 128) {
      return _asciiWidths[codePoint] ?? -1.0;
    }
    // 中文 Unicode 范围 U+4E00 - U+9FA5 (19968 - 40869)
    if (codePoint >= 19968 && codePoint <= 40869) {
      return _chineseCommonWidth;
    }
    return _codePointWidths[codePoint] ?? -1.0;
  }

  /// 批量测量 code points
  void _measureCodePoints(List<int> codePoints) {
    final text = String.fromCharCodes(codePoints);
    _painter.text = TextSpan(text: text);
    _painter.layout();

    final widths = <double>[];
    for (int i = 0; i < codePoints.length; i++) {
      // Flutter 不支持直接获取每个字符的宽度，需要逐个测量
      final char = String.fromCharCode(codePoints[i]);
      final width = _measureSingleChar(char).ceilToDouble();
      widths.add(width);

      // 处理不可见字符
      if (width == 0.0 && widths.length > 1) {
        final lastIndex = widths.length - 1;
        final prevChar = String.fromCharCode(codePoints[lastIndex - 1]);
        widths[lastIndex - 1] = _measureSingleChar(prevChar);
        final currChar = String.fromCharCode(codePoints[lastIndex]);
        widths[lastIndex] = _measureSingleChar(currChar);
      }
    }

    for (int i = 0; i < codePoints.length; i++) {
      final codePoint = codePoints[i];
      final width = widths[i];
      if (codePoint < 128) {
        _asciiWidths[codePoint] = width;
      } else {
        _codePointWidths[codePoint] = width;
      }
    }
  }

  /// 将字符串转换为 code points 列表
  List<int> _toCodePoints(String text) {
    final codePoints = <int>[];
    final runes = text.runes;
    for (final rune in runes) {
      codePoints.add(rune);
    }
    return codePoints;
  }

  /// 测量文本并返回分割后的字符列表和宽度列表（对应原项目 Line 56-85）
  Pair<List<String>, List<double>> measureTextSplit(String text) {
    final needMeasureCodePoints = <int>{};
    final codePoints = _toCodePoints(text);
    final widths = <double>[];
    final stringList = <String>[];

    for (int i = 0; i < codePoints.length; i++) {
      final codePoint = codePoints[i];
      final width = _measureCodePoint(codePoint);
      widths.add(width);
      if (width == -1.0) {
        needMeasureCodePoints.add(codePoint);
      }
      stringList.add(String.fromCharCode(codePoint));
    }

    if (needMeasureCodePoints.isNotEmpty) {
      _measureCodePoints(needMeasureCodePoints.toList());
      for (int i = 0; i < codePoints.length; i++) {
        if (widths[i] == -1.0) {
          widths[i] = _measureCodePoint(codePoints[i]);
        }
      }
    }

    return Pair(stringList, widths);
  }

  /// 测量文本总宽度（对应原项目 Line 87-110）
  double measureText(String text) {
    var textWidth = 0.0;
    final needMeasureCodePoints = <int>[];
    final codePoints = _toCodePoints(text);

    for (int i = 0; i < codePoints.length; i++) {
      final codePoint = codePoints[i];
      final width = _measureCodePoint(codePoint);
      if (width == -1.0) {
        needMeasureCodePoints.add(codePoint);
        continue;
      }
      textWidth += width;
    }

    if (needMeasureCodePoints.isNotEmpty) {
      _measureCodePoints(needMeasureCodePoints.toSet().toList());
      for (int i = 0; i < needMeasureCodePoints.length; i++) {
        textWidth += _measureCodePoint(needMeasureCodePoints[i]);
      }
    }

    return textWidth;
  }

  /// 设置新的 TextStyle（对应原项目 Line 132-135）
  void setPaint(TextStyle textStyle) {
    _painter.text = TextSpan(text: '', style: textStyle);
    _invalidate();
  }

  /// 清除缓存（对应原项目 Line 137-141）
  void _invalidate() {
    _chineseCommonWidth = _measureSingleChar('一');
    _codePointWidths.clear();
    _asciiWidths.clear();
  }
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}
