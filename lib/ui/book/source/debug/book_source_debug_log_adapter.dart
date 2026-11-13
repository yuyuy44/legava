import 'package:material_ui/material_ui.dart';

/// 书源调试日志项 - 对应原 Android 项目的 BookSourceDebugAdapter.kt
///
/// 使用 SelectableText 实现日志显示，支持：
/// - 文本选择
/// - 长按复制
/// - 等宽字体显示（便于查看代码和 URL）
class BookSourceDebugLogAdapter extends StatelessWidget {
  final String log;

  const BookSourceDebugLogAdapter({super.key, required this.log});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: SelectableText(
        log,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontFamily: 'monospace', // 使用等宽字体显示日志
        ),
      ),
    );
  }
}
