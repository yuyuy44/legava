/// 书架阅读进度条 - 对应原项目 BookshelfReadProgress.kt
///
/// 三档显示（对应上游 BookshelfReadProgressMode）：
/// 0=隐藏 1=标准(2dp) 2=增强(4dp，列表布局附加百分比文本）
library;

import 'package:flutter/material.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';

/// 书架阅读进度条
class BookshelfReadProgress extends StatelessWidget {
  /// 当前章节序号
  final int durChapterIndex;

  /// 总章节数
  final int totalChapterNum;

  /// 是否显示百分比文本（增强档列表布局）
  final bool showPercent;

  const BookshelfReadProgress({
    super.key,
    required this.durChapterIndex,
    required this.totalChapterNum,
    this.showPercent = false,
  });

  /// 阅读进度分数（对应原项目 Book.readProgress）
  ///
  /// 未开始阅读返回 null（不显示进度条）。
  static double? progressFraction(int durChapterIndex, int totalChapterNum) {
    if (durChapterIndex <= 0) return null;
    if (totalChapterNum <= 1) return 1.0;
    final lastChapterIndex = totalChapterNum - 1;
    return (durChapterIndex / lastChapterIndex).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final mode = AppConfig.instance.bookshelfReadProgressMode;
    if (mode == 0) return const SizedBox.shrink();
    final fraction = progressFraction(durChapterIndex, totalChapterNum);
    if (fraction == null) return const SizedBox.shrink();
    final percent = (fraction * 100).round();
    final accent = Color(ThemeConfig.getAccentColor());
    final bar = LinearProgressIndicator(
      value: fraction,
      minHeight: mode == 2 ? 4.0 : 2.0,
      backgroundColor: accent.withValues(alpha: 0.2),
      valueColor: AlwaysStoppedAnimation<Color>(accent),
    );
    if (!showPercent) return bar;
    return Row(
      children: [
        Expanded(child: bar),
        const SizedBox(width: 6),
        Text(
          '$percent%',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
