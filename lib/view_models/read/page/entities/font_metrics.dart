/// FontMetrics - 对应 Android 的 android.graphics.Paint.FontMetrics
///
/// 用于存储字体度量信息
class FontMetrics {
  final double ascent;
  final double descent;
  final double top;
  final double bottom;
  final double leading;

  FontMetrics({
    this.ascent = 0.0,
    this.descent = 0.0,
    this.top = 0.0,
    this.bottom = 0.0,
    this.leading = 0.0,
  });
}
