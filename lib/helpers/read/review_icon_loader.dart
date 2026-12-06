/// 段评图标（SVG）解码缓存
///
/// 对应上游 `ChapterProvider.getReviewIconBitmap` + `reviewIconBitmapCache`：
/// 书源/用户可自定义一个 SVG 模板（占位符 `{{count}}` 换成评论数），
/// 渲染时优先画这个图标；没有配置或解析失败时回落到气泡 + 数字。
///
/// Flutter 的 SVG 解码是异步的，而排版层是 Canvas 同步绘制，所以先解码成
/// `ui.Image` 缓存起来，`ReviewColumn.draw` 里同步取用；解码完成由视图层
/// 触发重绘（见 ContentTextView._preloadReviewIcons）。
library;

import 'dart:ui' as ui;

import 'package:flutter_svg/flutter_svg.dart' show SvgStringLoader, vg;

import '../config/read_book_config.dart';

class ReviewIconLoader {
  ReviewIconLoader._();

  /// 上游 ChapterProvider.reviewIconPlaceholder
  static const String placeholder = '{{count}}';

  /// 上游 reviewIconMaxAspectRatio
  static const double maxAspectRatio = 4.0;

  /// 上游 reviewIconMaxPageWidthRatio
  static const double maxPageWidthRatio = 0.5;

  static final Map<String, ui.Image?> _decoded = {};
  static final Map<String, Future<ui.Image?>> _inFlight = {};
  static const int _maxDecoded = 60;

  /// 当前配置的 SVG 模板（空表示用气泡回落）
  static String get template => ReadBookConfig().reviewIconSvg.trim();

  /// 上游 getReviewCountText：超过 999 显示 999
  static String countText(int count) => count > 999 ? '999' : count.toString();

  /// 上游 getReviewIconAspectRatio：从 SVG 的 viewBox / width / height 推比例。
  /// 解析不出来按 1.0（正方形图标）。
  static double aspectRatio(String svg) {
    if (svg.isEmpty) return 1.0;
    final viewBox = RegExp(
      r'''viewBox\s*=\s*["']\s*[\d.\-]+\s+[\d.\-]+\s+([\d.]+)\s+([\d.]+)''',
      caseSensitive: false,
    ).firstMatch(svg);
    if (viewBox != null) {
      final w = double.tryParse(viewBox.group(1) ?? '');
      final h = double.tryParse(viewBox.group(2) ?? '');
      if (w != null && h != null && w > 0 && h > 0 && w / h <= maxAspectRatio) {
        return w / h;
      }
    }
    final width = RegExp(
      r'''\bwidth\s*=\s*["']([\d.]+)''',
      caseSensitive: false,
    ).firstMatch(svg);
    final height = RegExp(
      r'''\bheight\s*=\s*["']([\d.]+)''',
      caseSensitive: false,
    ).firstMatch(svg);
    final w = double.tryParse(width?.group(1) ?? '');
    final h = double.tryParse(height?.group(1) ?? '');
    if (w != null && h != null && w > 0 && h > 0 && w / h <= maxAspectRatio) {
      return w / h;
    }
    return 1.0;
  }

  /// 上游 getReviewHeight：字号 × 缩放(50..200)/100
  static double height(double textSize) =>
      textSize * ReadBookConfig().reviewIconScale.clamp(50, 200) / 100.0;

  /// 上游 getReviewWidth：高度 × 0.9 × icon 宽高比，且不超过页宽一半
  static double width(double textSize, int viewWidth) {
    final w = height(textSize) * 0.9 * aspectRatio(template);
    final max = viewWidth * maxPageWidthRatio;
    return max > 0 && w > max ? max : w;
  }

  static String _key(int count, int widthPx, int heightPx, String svg) =>
      '$svg|$count|$widthPx|$heightPx';

  /// 已解码的图标（未就绪返回 null，调用方回落画气泡）
  static ui.Image? cached(int count, int widthPx, int heightPx) =>
      _decoded[_key(count, widthPx, heightPx, template)];

  /// 异步解码；失败返回 null 并记住该模板，避免每帧重试
  static Future<ui.Image?> load(int count, int widthPx, int heightPx) {
    final svg = template;
    if (svg.isEmpty || widthPx <= 0 || heightPx <= 0) {
      return Future.value(null);
    }
    final key = _key(count, widthPx, heightPx, svg);
    final hit = _decoded[key];
    if (hit != null) return Future.value(hit);
    if (_decoded.containsKey(key)) return Future.value(null); // 已判定失败

    return _inFlight.putIfAbsent(key, () async {
      try {
        final source = svg.replaceAll(placeholder, countText(count));
        final info = await vg.loadPicture(SvgStringLoader(source), null);
        final image = await info.picture.toImage(widthPx, heightPx);
        _decoded[key] = image;
        _trim();
        return image;
      } catch (_) {
        _decoded[key] = null;
        return null;
      } finally {
        _inFlight.removeWhere((k, _) => k == key);
      }
    });
  }

  static void _trim() {
    if (_decoded.length <= _maxDecoded) return;
    final keys = _decoded.keys.take(_decoded.length - _maxDecoded).toList();
    for (final key in keys) {
      // 当前页可能仍在绘制这张图标：只移出缓存，等 GC 回收，不能 dispose。
      _decoded.remove(key);
    }
  }

  /// 配置变更时清空（模板/缩放变了，旧位图尺寸不再适用）
  static void clear() {
    for (final image in _decoded.values) {
      image?.dispose();
    }
    _decoded.clear();
    _inFlight.clear();
  }
}
