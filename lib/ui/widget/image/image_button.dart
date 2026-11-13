/// 图片按钮 - 对应原项目的 ImageButton.kt (20行)
///
/// 功能：禁用时降低透明度
library;

import 'package:material_ui/material_ui.dart';

/// 图片按钮组件
class ImageButton extends StatelessWidget {
  /// 图片资源
  final Widget child;

  /// 是否启用
  final bool enabled;

  /// 点击回调
  final VoidCallback? onPressed;

  const ImageButton({
    super.key,
    required this.child,
    this.enabled = true,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled
          ? 1.0
          : 0.25, // 对齐原项目 Line 15: 0xFF=255, 0x3F=63, 63/255≈0.25
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }
}
