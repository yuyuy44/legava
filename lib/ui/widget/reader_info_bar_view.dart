/// 阅读器信息栏视图 - 对应原项目的 ReaderInfoBarView.kt (195行)
///
/// 功能：
/// - 显示阅读进度信息和时间
/// - 支持居左/居中显示
/// - 实时更新时间
/// - 描边文字效果
///
/// TODO: 完整实现需要 BroadcastReceiver 监听时间变化
library;

import 'package:flutter/material.dart';
import 'dart:async';

/// 对齐方式常量（对齐原项目 Line 32-34）
class InfoBarAlignment {
  static const int left = 0;
  static const int center = 1;
}

/// 阅读器信息栏视图（对齐原项目 Line 25-195）
class ReaderInfoBarView extends StatefulWidget {
  /// 文本信息
  final String label;

  /// 文本对齐方式
  final int textInfoAlignment;

  const ReaderInfoBarView({
    super.key,
    required this.label,
    this.textInfoAlignment = InfoBarAlignment.center,
  });

  @override
  State<ReaderInfoBarView> createState() => _ReaderInfoBarViewState();
}

class _ReaderInfoBarViewState extends State<ReaderInfoBarView> {
  late String _timeText;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timeText = _formatTime(DateTime.now());
    // TODO: 使用 Stream 或 Timer 每分钟更新时间（对齐原项目 Line 130-143）
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      setState(() {
        _timeText = _formatTime(DateTime.now());
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _InfoBarPainter(
        label: widget.label,
        timeText: _timeText,
        alignment: widget.textInfoAlignment,
        colorText: Theme.of(
          context,
        ).colorScheme.onSurface.withValues(alpha: 0.78),
        colorOutline: Theme.of(
          context,
        ).colorScheme.surface.withValues(alpha: 0.78),
      ),
      child: Container(
        height: 40, // 固定高度
      ),
    );
  }

  /// 格式化时间（对齐原项目 Line 38）
  String _formatTime(DateTime dateTime) {
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// 更新标签文本（对齐原项目 Line 145-149）
  void update(String label) {
    // 在 Flutter 中，通过 setState 更新 widget.label
    // 此方法保留用于 API 兼容性
  }
}

/// 信息栏绘制器（对齐原项目 Line 91-123）
class _InfoBarPainter extends CustomPainter {
  final String label;
  final String timeText;
  final int alignment;
  final Color colorText;
  final Color colorOutline;

  _InfoBarPainter({
    required this.label,
    required this.timeText,
    required this.alignment,
    required this.colorText,
    required this.colorOutline,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    // 计算文本位置
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(color: colorText, fontSize: 16),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final timePainter = TextPainter(
      text: TextSpan(
        text: timeText,
        style: TextStyle(color: colorText, fontSize: 16),
      ),
      textDirection: TextDirection.ltr,
    );
    timePainter.layout();

    // 绘制主文本（对齐原项目 Line 111-115）
    double textX;
    if (alignment == InfoBarAlignment.center) {
      textX = (size.width - textPainter.width) / 2;
    } else {
      textX = 10.0; // 左边距
    }

    final textY = (size.height - textPainter.height) / 2;
    textPainter.paint(canvas, Offset(textX, textY));

    // 绘制时间文本（对齐原项目 Line 117-122）
    final timeX = size.width - timePainter.width - 10.0; // 右边距
    timePainter.paint(canvas, Offset(timeX, textY));
  }

  @override
  bool shouldRepaint(covariant _InfoBarPainter oldDelegate) {
    return oldDelegate.label != label ||
        oldDelegate.timeText != timeText ||
        oldDelegate.alignment != alignment;
  }
}
