import 'dart:math' as math;

import '../../constants/app_pattern.dart';

/// 正文编辑投影
///
/// 纯文本编辑模式下把图片标记从编辑器文本中隐藏，同时提供显示坐标与
/// 原始坐标之间的映射；保存时用 [replace] 把标记放回，避免误删。
class ContentEditProjection {
  ContentEditProjection(this.raw) {
    final spans = <_Span>[];
    for (final match in AppPattern.imgPattern.allMatches(raw)) {
      spans.add(_Span(match.start, match.end - 1));
    }
    _images = spans;

    final buffer = StringBuffer();
    var offset = 0;
    for (final image in spans) {
      buffer.write(raw.substring(offset, image.start));
      offset = image.end + 1;
    }
    buffer.write(raw.substring(offset));
    text = buffer.toString();
  }

  final String raw;
  late final List<_Span> _images;
  late final String text;

  /// 原始坐标 → 显示坐标
  int displayOffset(int rawOffset) {
    var offset = rawOffset.clamp(0, raw.length);
    for (final image in _images) {
      final len = image.end + 1 - image.start;
      offset -= math.min(math.max(offset - image.start, 0), len);
    }
    return offset;
  }

  /// 显示坐标 → 原始坐标
  ///
  /// [afterImages] 为 false 时，恰好落在图片标记起点的位置不越过该标记。
  int rawOffset(int displayOffset, {bool afterImages = true}) {
    var offset = displayOffset.clamp(0, text.length);
    for (final image in _images) {
      if (image.start > offset || (!afterImages && image.start == offset)) {
        break;
      }
      offset += image.end + 1 - image.start;
    }
    return offset;
  }

  /// 用编辑后的显示文本替换整段可见内容，并放回区间内的图片标记
  String replace(int start, int end, String replacement) {
    if (start < 0 || start > end || end > text.length) {
      throw ArgumentError('Invalid range: $start..$end of ${text.length}');
    }
    final from = rawOffset(start);
    final to = math.max(rawOffset(end, afterImages: false), from);

    final buffer = StringBuffer()
      ..write(raw.substring(0, from))
      ..write(replacement);
    // 删除可见文字时不能连带删掉其中的图片标记
    for (final image in _images) {
      if (image.start >= from && image.end < to) {
        buffer.write(raw.substring(image.start, image.end + 1));
      }
    }
    buffer.write(raw.substring(to));
    return buffer.toString();
  }
}

class _Span {
  const _Span(this.start, this.end);

  final int start;
  final int end;
}
