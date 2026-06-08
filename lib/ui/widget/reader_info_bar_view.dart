/// 阅读器信息栏视图 - 对应原项目的 ReaderInfoBarView.kt (195行)
///
/// 功能：
/// - 显示阅读进度信息和时间
/// - 支持居左/居中显示
/// - 实时更新时间（使用 Timer，每分钟更新）
/// - 描边文字效果（先绘制 STROKE，再绘制 FILL）
/// - 自动调整字体大小（根据容器尺寸）
/// - 阴影效果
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
  late String _label; // 可变状态，对应原项目 Line 65: private var text: String = ""
  late String _timeText;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _label = widget.label; // 初始化 label
    _timeText = _formatTime(DateTime.now());
    // 使用 Timer 每分钟更新时间（对齐原项目 Line 130-143）
    // Flutter 中使用 Timer 替代 Android 的 BroadcastReceiver
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {
          _timeText = _formatTime(DateTime.now());
        });
      }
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
        label: _label, // 使用可变状态 _label，而非 widget.label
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
    if (!mounted) return;
    setState(() {
      _label = label; // 对应原项目 Line 146: text = label
    });
    // Flutter 中 setState 会自动触发重绘，无需手动调用 invalidate()
    // 对应原项目 Line 147-148: updateTextSize() 和 invalidate()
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
    // 计算内边距（对齐原项目 Line 72-78）
    const insetStart = 10.0;
    const insetEnd = 10.0;
    final insetTop = insetStart < insetEnd ? insetStart : insetEnd;

    // 计算内部可用尺寸（对齐原项目 Line 66-69）
    final innerHeight = size.height - insetTop;
    final innerWidth = size.width - insetStart - insetEnd;

    // 计算自动字体大小（对齐原项目 Line 151-164）
    final fontSize = _calculateFontSize(
      label: label,
      innerHeight: innerHeight,
      innerWidth: innerWidth,
    );

    // 创建描边画笔（对齐原项目 Line 178-185）
    final outlinePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = colorOutline
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0); // 阴影效果

    // 计算文本位置
    final textSpan = TextSpan(
      text: label,
      style: TextStyle(fontSize: fontSize),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final timeSpan = TextSpan(
      text: timeText,
      style: TextStyle(fontSize: fontSize),
    );
    final timePainter = TextPainter(
      text: timeSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
    );
    timePainter.layout();

    // 计算 Y 位置（对齐原项目 Line 93）
    final ty =
        (innerHeight / 2) + (textPainter.height / 2) - textPainter.height;
    final baseY = insetTop + ty;

    // 绘制主文本（对齐原项目 Line 111-115）
    double textX;
    if (alignment == InfoBarAlignment.center) {
      // 居中对齐，考虑边界限制（对齐原项目 Line 96-102）
      final textWidth = textPainter.width;
      textX = (size.width / 2).clamp(
        insetStart + textWidth / 2,
        size.width - insetEnd - textWidth / 2,
      );
      textPainter.textAlign = TextAlign.center;
    } else {
      // 左对齐
      textX = insetStart;
      textPainter.textAlign = TextAlign.left;
    }

    // 使用描边+填充方式绘制文字（对齐原项目 Line 178-185 drawTextOutline）
    // 先绘制描边（STROKE），再绘制填充（FILL），实现文字描边效果

    // 绘制主文本描边+填充（对齐原项目 Line 111-115）
    final textOffset = Offset(textX, baseY);
    // 先绘制描边
    canvas.save();
    final textStrokeSpan = TextSpan(
      text: label,
      style: TextStyle(
        fontSize: fontSize,
        foreground: outlinePaint,
      ),
    );
    final textStrokePainter = TextPainter(
      text: textStrokeSpan,
      textDirection: TextDirection.ltr,
    );
    textStrokePainter.layout();
    textStrokePainter.textAlign = textPainter.textAlign;
    textStrokePainter.paint(canvas, textOffset);
    canvas.restore();
    // 再绘制填充
    textPainter.paint(canvas, textOffset);

    // 绘制时间文本描边+填充（对齐原项目 Line 117-122）
    timePainter.textAlign = TextAlign.right;
    final timeX = size.width - insetEnd;
    final timeOffset = Offset(timeX, baseY);
    // 先绘制描边
    canvas.save();
    final timeStrokeSpan = TextSpan(
      text: timeText,
      style: TextStyle(
        fontSize: fontSize,
        foreground: outlinePaint,
      ),
    );
    final timeStrokePainter = TextPainter(
      text: timeStrokeSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
    );
    timeStrokePainter.layout();
    timeStrokePainter.paint(canvas, timeOffset);
    canvas.restore();
    // 再绘制填充
    timePainter.paint(canvas, timeOffset);
  }

  /// 计算字体大小（对齐原项目 Line 151-176）
  double _calculateFontSize({
    required String label,
    required double innerHeight,
    required double innerWidth,
  }) {
    const testTextSize = 48.0;

    // 测量测试字体的文本边界
    final testPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(fontSize: testTextSize),
      ),
      textDirection: TextDirection.ltr,
    );
    testPainter.layout();

    // 计算最大文本高度（对齐原项目 Line 156）
    final maxTextHeight = innerHeight * 0.8;

    // 计算高度缩放比例
    final heightScale = maxTextHeight / testPainter.height;

    // 计算宽度缩放比例（对齐原项目 Line 166-176）
    final widthScale = _calculateMaxWidthScale(
      label: label,
      testTextSize: testTextSize,
      innerWidth: innerWidth,
    );

    // 取较小的缩放比例
    final scaleFactor = heightScale < widthScale ? heightScale : widthScale;

    // 返回最终字体大小
    return testTextSize * scaleFactor;
  }

  /// 计算最大宽度缩放比例（对齐原项目 Line 166-176）
  double _calculateMaxWidthScale({
    required String label,
    required double testTextSize,
    required double innerWidth,
  }) {
    if (alignment == InfoBarAlignment.center) {
      // 居中对齐时，需要检查文本宽度是否超出可用宽度
      final testPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(fontSize: testTextSize),
        ),
        textDirection: TextDirection.ltr,
      );
      testPainter.layout();

      final availableWidth = innerWidth;
      final requiredWidth = testPainter.width;

      if (requiredWidth > availableWidth) {
        return availableWidth / requiredWidth;
      }
      return 1.0;
    }

    // 左对齐时，不需要缩放
    return 1.0;
  }

  @override
  bool shouldRepaint(covariant _InfoBarPainter oldDelegate) {
    return oldDelegate.label != label ||
        oldDelegate.timeText != timeText ||
        oldDelegate.alignment != alignment;
  }
}
