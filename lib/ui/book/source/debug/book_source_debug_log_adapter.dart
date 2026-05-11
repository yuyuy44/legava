import 'package:flutter/material.dart';

/// 书源调试日志项 - 对应原 Android 项目的 BookSourceDebugAdapter.kt
///
/// TODO: 需要实现调试日志列表项（支持文本选择、复制等）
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
