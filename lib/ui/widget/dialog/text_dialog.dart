/// 文本对话框 - 对应原项目的 TextDialog.kt (126行)
///
/// 功能：
/// - 显示纯文本、HTML 或 Markdown 内容
/// - 支持自动关闭计时器
/// - 支持 BadgeView 倒计时显示
library;

import 'dart:async';

import 'package:flutter/material.dart';

/// 文本模式枚举（对齐原项目 Line 30-32）
enum TextDialogMode {
  /// Markdown 模式
  md,

  /// HTML 模式
  html,

  /// 纯文本模式
  text,
}

/// 文本对话框回调接口
abstract class TextDialogCallback {
  /// 关闭回调
  void onClose();
}

/// 文本对话框
class TextDialog extends StatefulWidget {
  /// 标题
  final String title;

  /// 文本内容
  final String? content;

  /// 显示模式
  final TextDialogMode mode;

  /// 自动关闭时间（毫秒）
  final int time;

  /// 是否自动关闭
  final bool autoClose;

  /// 回调接口
  final TextDialogCallback? callback;

  const TextDialog({
    super.key,
    required this.title,
    this.content,
    this.mode = TextDialogMode.text,
    this.time = 0,
    this.autoClose = false,
    this.callback,
  });

  @override
  State<TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<TextDialog> {
  int _remainingTime = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remainingTime = widget.time;

    if (_remainingTime > 0) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        _remainingTime -= 1000;
        if (_remainingTime <= 0) {
          timer.cancel();
          // 倒计时结束
          if (widget.autoClose) {
            Navigator.of(context).pop();
          } else {
            // 允许关闭对话框
            // TODO: Flutter Dialog 默认就是可关闭的
          }
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(widget.title)),
          // 如果有倒计时，显示 Badge（对齐原项目 Line 104, 109）
          if (_remainingTime > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${_remainingTime ~/ 1000}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: SingleChildScrollView(child: _buildContent()),
      ),
      actions: [
        TextButton(
          onPressed: () {
            widget.callback?.onClose();
            Navigator.of(context).pop();
          },
          child: const Text('关闭'),
        ),
      ],
    );
  }

  Widget _buildContent() {
    final content = widget.content ?? '';

    switch (widget.mode) {
      case TextDialogMode.md:
        // TODO: 实现 Markdown 渲染
        // 原项目 Line 74-88: 使用 Markwon + GlideImagesPlugin + HtmlPlugin + TablePlugin
        return SelectableText(
          content,
          style: const TextStyle(fontFamily: 'monospace'),
        );

      case TextDialogMode.html:
        // TODO: 实现 HTML 渲染
        // 原项目 Line 90: binding.textView.setHtml(content)
        return SelectableText(
          content,
          style: const TextStyle(fontFamily: 'monospace'),
        );

      case TextDialogMode.text:
        // 纯文本模式（对齐原项目 Line 92-98）
        if (content.length >= 32 * 1024) {
          final truncatedContent =
              '${content.substring(0, 32 * 1024)}\n\n数据太大，无法全部显示…';
          return SelectableText(
            truncatedContent,
            style: const TextStyle(fontFamily: 'monospace'),
          );
        } else {
          return SelectableText(
            content,
            style: const TextStyle(fontFamily: 'monospace'),
          );
        }
    }
  }
}
