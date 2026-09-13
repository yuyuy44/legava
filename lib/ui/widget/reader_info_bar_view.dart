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
import 'package:intl/intl.dart' hide TextDirection;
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

  /// 格式化时间（对齐原项目 Line 38: SimpleDateFormat.getTimeInstance(SimpleDateFormat.SHORT)）
  /// 原项目使用 locale 相关的短时间格式，这里用 intl 的 DateFormat.jm() 对齐
  /// jm() 会根据 Intl.defaultLocale 返回对应格式（如 en: "h:mm a"，zh: "ah:mm"）
  String _formatTime(DateTime dateTime) {
    return DateFormat.jm().format(dateTime);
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
    const insetTop = insetStart < insetEnd ? insetStart : insetEnd;

    // 计算内部可用尺寸（对齐原项目 Line 66-69）
    final innerHeight = size.height - insetTop;
    final innerWidth = size.width - insetStart - insetEnd;

    // 计算自动字体大小（对齐原项目 Line 151-164）
    final fontSize = _calculateFontSize(
      label: label,
      innerHeight: innerHeight,
      innerWidth: innerWidth,
    );

    // 创建描边画笔（对齐原项目 Line 74: paint.strokeWidth = 2f.dpToPx()）
    final outlinePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = colorOutline;

    // 阴影（对齐原项目 Line 75: paint.setShadowLayer(2f, 1f, 1f, Color.GRAY)）
    // Android Color.GRAY = 0xFF888888；radius=2f, dx=1f, dy=1f
    const shadow = Shadow(
      color: Color(0xFF888888),
      offset: Offset(1, 1),
      blurRadius: 2,
    );

    // 计算文本位置
    final textSpan = TextSpan(
      text: label,
      style: TextStyle(fontSize: fontSize, color: colorText, shadows: [shadow]),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final timeSpan = TextSpan(
      text: timeText,
      style: TextStyle(fontSize: fontSize, color: colorText, shadows: [shadow]),
    );
    final timePainter = TextPainter(
      text: timeSpan,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
    );
    timePainter.layout();

    // 计算 Y 位置（对齐原项目 Line 93: val ty = innerHeight / 2f + textBounds.height() / 2f - textBounds.bottom）
    // 原项目 textBounds 基于 baseline 坐标，textBounds.bottom 即 descent
    // Flutter TextPainter 使用顶部坐标，需先求 descent 再减去 ascent 转换
    final baselineDistance = textPainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final descent = textPainter.height - baselineDistance;
    // 原项目 ty（baseline 坐标）= innerHeight/2 + height/2 - descent
    // Flutter 顶部坐标 = baseline 坐标 - ascent
    final ty =
        (innerHeight / 2) +
        (textPainter.height / 2) -
        descent -
        baselineDistance;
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
        shadows: [shadow],
      ),
    );
    final textStrokePainter = TextPainter(
      text: textStrokeSpan,
      textDirection: TextDirection.ltr,
      // 必须在 layout() 之前设置：layout 之后再改 textAlign 会使文本几何失效，
      // 随后的 paint() 会抛出「geometry was not yet calculated」。
      textAlign: textPainter.textAlign,
    );
    textStrokePainter.layout();
    textStrokePainter.paint(canvas, textOffset);
    canvas.restore();
    // 再绘制填充。上面修改过 textAlign，必须重新布局后再绘制，
    // 否则 paint() 会因文本几何失效而抛异常。
    textPainter.layout();
    textPainter.paint(canvas, textOffset);

    // 绘制时间文本描边+填充（对齐原项目 Line 117-122）
    // textAlign 已在构造时指定为 right，此处不重复赋值，避免使文本几何失效
    final timeX = size.width - insetEnd;
    final timeOffset = Offset(timeX, baseY);
    // 先绘制描边
    canvas.save();
    final timeStrokeSpan = TextSpan(
      text: timeText,
      style: TextStyle(
        fontSize: fontSize,
        foreground: outlinePaint,
        shadows: [shadow],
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
        oldDelegate.alignment != alignment ||
        oldDelegate.colorText != colorText ||
        oldDelegate.colorOutline != colorOutline;
  }
}
