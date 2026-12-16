/// 键盘安全对话框包装。
///
/// showDialog 的 AlertDialog 不会自动跟随 iOS 键盘上移；这里按 viewInsets
/// 整体上移，并在子节点中移除同一 viewInsets，避免内部 Scaffold 二次抬升。
library;

import 'package:material_ui/material_ui.dart';

class KeyboardSafeDialog extends StatelessWidget {
  const KeyboardSafeDialog({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: child,
      ),
    );
  }
}

/// 输入型弹窗内容区：限制最大高度并允许滚动，避免键盘弹出后按钮被挤出屏幕。
class KeyboardSafeContent extends StatelessWidget {
  const KeyboardSafeContent({
    super.key,
    required this.child,
    this.maxHeightFactor = 0.65,
  });

  final Widget child;
  final double maxHeightFactor;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
      ),
      child: SingleChildScrollView(child: child),
    );
  }
}
