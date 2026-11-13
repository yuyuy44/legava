import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/utils/app_i18n.dart';

/// 正文标注的预设样式选择弹窗
///
/// 对应原项目 ReadBookActivity.showHighlightActionMenu —— 划完线后弹出，
/// 可换样式或删除。上游是定位在选区旁的小菜单，这里用底部弹窗：
/// 条目更多（7 个预设 + 删除）、且不受选区位置影响，更稳。
///
/// 返回被选中的样式；选择「删除」返回 null 并置 [deleted] 为 true。
class HighlightPresetResult {
  const HighlightPresetResult({
    this.style,
    this.deleted = false,
    this.cleared = false,
  });

  final HighlightStyle? style;
  final bool deleted;

  /// 清除样式但保留标注记录（笔记不丢）
  final bool cleared;
}

Future<HighlightPresetResult?> showHighlightPresetSheet(
  BuildContext context, {
  required HighlightStyle current,
}) => showModalBottomSheet<HighlightPresetResult>(
  context: context,
  showDragHandle: true,
  builder: (_) => _HighlightPresetSheet(current: current),
);

class _HighlightPresetSheet extends StatelessWidget {
  const _HighlightPresetSheet({required this.current});

  final HighlightStyle current;

  /// 预设的名称，直接复用既有文案，避免新增 i18n
  String _labelOf(BuildContext context, HighlightStyle s) {
    if (s.fill != 0) {
      return switch (s.resolvedFillShape) {
        HighlightFillShape.rounded => AppI18n.t('highlight_fill_rounded'),
        HighlightFillShape.half => AppI18n.t('highlight_fill_half'),
        // 其余（矩形/马克笔/底衬/胶囊）都归到「矩形」这个大类下展示
        _ => AppI18n.t('highlight_fill_rectangle'),
      };
    }
    final u = s.underline;
    if (u != null) {
      final kind = switch (u.kind) {
        HighlightUnderlineKind.wavy => AppI18n.t('highlight_underline_wavy'),
        _ => AppI18n.t('highlight_underline_solid'),
      };
      return s.bold ? '$kind · ${AppI18n.t('highlight_bold')}' : kind;
    }
    if (s.strike != null) return AppI18n.t('highlight_strike');
    if (s.emphasis != null) return AppI18n.t('highlight_emphasis');
    return AppI18n.t('highlight_style');
  }

  Widget _presetTile(BuildContext context, HighlightStyle style) {
    final selected = style == current;
    return ListTile(
      leading: _PresetPreview(style: style),
      title: Text(_labelOf(context, style)),
      trailing: selected ? const Icon(Icons.check) : null,
      selected: selected,
      onTap: () =>
          Navigator.of(context).pop(HighlightPresetResult(style: style)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                AppI18n.t('highlight_style'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          // 预设数量固定（7 个），不用 ListView.builder：弹窗高度有限时懒构建
          // 只会有部分条目存在，既不利于滚动到任意项，也让测试无法稳定断言。
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final style in HighlightStyles.presets)
                    _presetTile(context, style),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          // 清除样式但保留这条标注（笔记不丢）：
          // 同一选区重复划线时，用户可能只想取消着色而不想删掉备注。
          ListTile(
            leading: const Icon(Icons.format_color_reset),
            title: Text(AppI18n.t('highlight_clear_style_keep_note')),
            onTap: () =>
                Navigator.of(context)
                    .pop(const HighlightPresetResult(cleared: true)),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(AppI18n.t('delete')),
            onTap: () =>
                Navigator.of(context)
                    .pop(const HighlightPresetResult(deleted: true)),
          ),
        ],
      ),
    );
  }
}

/// 预设样式的缩略预览
///
/// 不复用正文的绘制管线（那需要 TextLine 与排版上下文），这里只画最能区分
/// 各预设的那一笔：填充色块 / 下划线 / 删除线 / 着重号。
class _PresetPreview extends StatelessWidget {
  const _PresetPreview({required this.style});

  final HighlightStyle style;

  @override
  Widget build(BuildContext context) {
    final color =
        Theme.of(context).textTheme.bodyMedium?.color ??
        const Color(0xFF424242);
    return SizedBox(
      width: 40,
      height: 28,
      child: CustomPaint(painter: _PresetPainter(style, color)),
    );
  }
}

class _PresetPainter extends CustomPainter {
  const _PresetPainter(this.style, this.textColor);

  final HighlightStyle style;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    const text = '示例';
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 12,
          color: textColor,
          fontWeight: style.bold ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    // 填充：用半高带近似（预览只需区分色与形状，不必精确复刻）
    if (style.fill != 0) {
      final radius = switch (style.resolvedFillShape) {
        HighlightFillShape.rounded => 4.0,
        HighlightFillShape.pill => size.height / 2,
        _ => 0.0,
      };
      final top = style.resolvedFillShape == HighlightFillShape.half
          ? size.height * 0.45
          : 0.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, top, size.width, size.height - top),
          Radius.circular(radius),
        ),
        Paint()..color = Color(style.fill),
      );
    }

    painter.paint(canvas, Offset((size.width - painter.width) / 2, 6));

    final u = style.underline;
    if (u != null) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Color(u.color == 0 ? 0xFFE53935 : u.color);
      final y = 6 + painter.height + 2.0;
      final path = ui.Path()..moveTo(2, y);
      if (u.kind == HighlightUnderlineKind.wavy) {
        for (var x = 2.0; x < size.width - 2; x += 2) {
          path.lineTo(x, y + ((x ~/ 2) % 2 == 0 ? 0 : 1.5));
        }
      } else {
        path.lineTo(size.width - 2, y);
      }
      canvas.drawPath(path, paint);
    }

    if (style.strike != null) {
      canvas.drawLine(
        Offset(2, 6 + painter.height / 2),
        Offset(size.width - 2, 6 + painter.height / 2),
        Paint()
          ..strokeWidth = 1.5
          ..color = Color(
            style.strike!.color == 0 ? 0xFF9E9E9E : style.strike!.color,
          ),
      );
    }

    if (style.emphasis != null) {
      canvas.drawCircle(
        Offset(size.width / 2, size.height - 3),
        1.6,
        Paint()
          ..color = Color(
            style.emphasis!.color == 0 ? 0xFFE53935 : style.emphasis!.color,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PresetPainter oldDelegate) =>
      oldDelegate.style != style;
}
