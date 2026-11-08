/// 默认封面书名/作者的文字样式配置
///
/// 对应原项目 `pref_config_cover_font.xml` + `CoverImageView.drawNameAuthor`：
/// 自定义字号（4 个百分比）、标题字号自适应、横排、自定义字体文件。
///
/// **默认外观保持不变**：本端绘制器沿用上游旧版基准（书名 width/6、
/// 换列 width/10、作者 width/10），`coverCustomFontSize` 与 `coverHorizontal`
/// 默认关闭，此时所有计算都退化成原来的常量，升级不会造成封面视觉突变。
/// 100% 等于「标准大字号」，与上游 `fontSizePercent / 100` 语义一致。
library;

import 'package:flutter/foundation.dart';
import 'package:legava/helpers/config/app_config.dart';

class CoverTextStyle {
  /// 配置变更通知：所有在树里的 CoverImageView 通过它重建 painter
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyChanged() => revision.value++;

  final bool horizontal;
  final bool titleAdaptive;
  final bool customFontSize;
  final int titleLarge;
  final int titleSmall;
  final int authorLarge;
  final int authorSmall;

  const CoverTextStyle({
    required this.horizontal,
    required this.titleAdaptive,
    required this.customFontSize,
    required this.titleLarge,
    required this.titleSmall,
    required this.authorLarge,
    required this.authorSmall,
  });

  factory CoverTextStyle.current() {
    final config = AppConfig.instance;
    return CoverTextStyle(
      horizontal: config.coverHorizontal,
      titleAdaptive: config.coverTitleAdaptive,
      customFontSize: config.coverCustomFontSize,
      titleLarge: config.coverTitleLargeSize,
      titleSmall: config.coverTitleSmallSize,
      authorLarge: config.coverAuthorLargeSize,
      authorSmall: config.coverAuthorSmallSize,
    );
  }

  /// 字号百分比范围（上游 NumberPickerDialog 的取值范围）
  static const int minPercent = 20;
  static const int maxPercent = 200;

  double _ratio(int percent) =>
      percent.clamp(minPercent, maxPercent) / 100.0;

  double titleLargeSize(double width) =>
      width / 6 * (customFontSize ? _ratio(titleLarge) : 1.0);

  double titleSmallSize(double width) =>
      width / 10 * (customFontSize ? _ratio(titleSmall) : 1.0);

  double authorLargeSize(double width) =>
      width / 10 * (customFontSize ? _ratio(authorLarge) : 1.0);

  double authorSmallSize(double width) =>
      width / 10 * (customFontSize ? _ratio(authorSmall) : 1.0);

  /// 标题字号自适应：书名较长时按比例缩小，避免换列过多。
  /// 这是上游 coverTitleAdaptive 的等价实现（上游按剩余可用空间迭代缩放，
  /// 本端用字符数估算，效果相近且不会破坏逐列居中的既有逻辑）。
  double adaptiveFactor(int charCount) {
    if (!titleAdaptive) return 1.0;
    final extra = charCount - 8;
    if (extra <= 0) return 1.0;
    return 1.0 - (extra * 0.03).clamp(0.0, 0.35);
  }

  @override
  bool operator ==(Object other) =>
      other is CoverTextStyle &&
      other.horizontal == horizontal &&
      other.titleAdaptive == titleAdaptive &&
      other.customFontSize == customFontSize &&
      other.titleLarge == titleLarge &&
      other.titleSmall == titleSmall &&
      other.authorLarge == authorLarge &&
      other.authorSmall == authorSmall;

  @override
  int get hashCode => Object.hash(
        horizontal,
        titleAdaptive,
        customFontSize,
        titleLarge,
        titleSmall,
        authorLarge,
        authorSmall,
      );
}
