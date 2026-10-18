import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../constants/app_log.dart';

/// 字符的墨迹边界（相对绘制起点的左右偏移，逻辑像素）
typedef InkBounds = ({double left, double right});

/// 用离屏渲染 + 像素扫描取得字符的墨迹边界
///
/// Flutter 没有 Android `Paint.getTextBounds` 的对应 API：`TextPainter` 只给
/// 行盒与选区盒，`BoxWidthStyle.tight` 实测也只返回 advance（连 `+` 与 `一`
/// 都和全角标点一样是整字宽）。而标点挤压依赖"墨迹比字框窄多少"，
/// 靠估计会把列压得比真实墨迹还窄，标点就伸出去压到相邻的字上。
///
/// 因此这里把字符绘制到离屏图像后按像素扫描出墨迹的左右边界。
/// 结果按字符缓存，测量只在字体变化后进行。
class InkBoundsMeasurer {
  InkBoundsMeasurer(this._style);

  final TextStyle _style;

  final Map<String, InkBounds> _cache = {};

  /// 本字体的标点是否已全部测量完成
  ///
  /// 排版据此判断能否直接使用缓存：未完成时应先等测量结束再排版，
  /// 否则会先用回退值排一遍、测完再重排，肉眼可见地闪一下。
  bool isComplete = false;

  /// 已缓存的边界，未测量时返回 null
  InkBounds? cached(String char) => _cache[char];

  /// 清空缓存（字体或字号变化后调用）
  void clear() => _cache.clear();

  /// 测量一个字符的墨迹边界
  ///
  /// 字形为空（如空格）或渲染失败时返回 null。
  Future<InkBounds?> measure(String char) async {
    final cached = _cache[char];
    if (cached != null) return cached;

    final fontSize = _style.fontSize ?? 14.0;
    // 留出一整个字号的边距：字形可能略微超出 advance 范围
    final pad = fontSize.ceilToDouble();
    final w = (fontSize * 3 + pad * 2).ceil();
    final h = (fontSize * 3).ceil();
    if (w <= 0 || h <= 0) return null;

    final painter = TextPainter(
      text: TextSpan(text: char, style: _style),
      textDirection: TextDirection.ltr,
    )..layout();

    ui.Image? image;
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, Offset(pad, pad));
      image = await recorder.endRecording().toImage(w, h);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return null;

      final bytes = data.buffer.asUint8List();
      var minX = -1;
      var maxX = -1;
      for (var y = 0; y < h; y++) {
        final rowStart = y * w * 4;
        for (var x = 0; x < w; x++) {
          // 只看 alpha 通道，兼容任意文字颜色
          if (bytes[rowStart + x * 4 + 3] > _alphaThreshold) {
            if (minX < 0 || x < minX) minX = x;
            if (x > maxX) maxX = x;
          }
        }
      }
      if (minX < 0) return null; // 空字形（空格等）

      final bounds = (
        left: minX.toDouble() - pad,
        right: (maxX + 1).toDouble() - pad,
      );
      _cache[char] = bounds;
      return bounds;
    } catch (e, st) {
      // 渲染失败不该中断排版（调用方会回退），但必须留下线索，
      // 否则只会表现为"挤压没变化"，无从排查。
      AppLog().put('墨迹测量失败：$e\n$st');
      return null;
    } finally {
      image?.dispose();
    }
  }

  /// 视为墨迹的最低不透明度（0-255）
  ///
  /// 取小值以保留抗锯齿的浅色边缘，但足以忽略全透明的空白。
  static const int _alphaThreshold = 8;
}
