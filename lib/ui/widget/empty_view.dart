import 'package:material_ui/material_ui.dart';

/// 通用空态占位（图标 + 说明文案）
///
/// 统一在这里处理「居中」，原因：文案往往是一整句（如
/// 「书架还空着，先去搜索书籍或从发现里添加吧！」），窄屏（iPhone XS、
/// 小屏 Android）必然折行；`Text` 默认 `textAlign: start`，多行会被
/// 排成左对齐，视觉上就像「文案没居中」。
///
/// 用法：
/// ```dart
/// const EmptyView(icon: Icons.book, text: '…')
/// ```
/// 各处空态都走这个组件，避免再出现「有的居中、有的靠左」。
class EmptyView extends StatelessWidget {
  const EmptyView({
    super.key,
    this.icon,
    required this.text,
    this.padding = const EdgeInsets.symmetric(horizontal: 32),
    this.iconSize = 64,
    this.iconColor,
    this.style,
  });

  /// 顶部图标（可空）
  final IconData? icon;

  /// 文案（自动居中，可折行）
  final String text;

  /// 外层留白（保证长句不会贴边）
  final EdgeInsets padding;

  final double iconSize;

  /// 图标颜色；为空时用主题 outline 色（深色模式同样有对比度）
  final Color? iconColor;

  /// 文案样式；为空时用 [TextStyle] 默认（16/outline）
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? Theme.of(context).colorScheme.outline;
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: iconSize, color: color),
              const SizedBox(height: 16),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: style ?? TextStyle(fontSize: 16, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
