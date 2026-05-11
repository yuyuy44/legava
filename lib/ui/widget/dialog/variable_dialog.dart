/// 变量对话框 - 对应原项目的 VariableDialog.kt (96行)
///
/// 功能：
/// - 显示和编辑单个变量
/// - 支持 comment 注释显示
/// - 支持保存回调
library;

import 'package:flutter/material.dart';

/// 变量对话框回调接口（对齐原项目 Line 90-94）
abstract class VariableDialogCallback {
  /// 设置变量回调
  void setVariable(String key, String? variable);
}

/// 变量对话框
class VariableDialog extends StatefulWidget {
  /// 标题
  final String title;

  /// 键名（使用 variableKey 避免与 Widget.key 冲突）
  final String variableKey;

  /// 变量值
  final String? variable;

  /// 注释
  final String comment;

  /// 回调接口
  final VariableDialogCallback? callback;

  const VariableDialog({
    super.key,
    required this.title,
    required this.variableKey,
    this.variable,
    required this.comment,
    this.callback,
  });

  @override
  State<VariableDialog> createState() => _VariableDialogState();
}

class _VariableDialogState extends State<VariableDialog> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.variable ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            // Toolbar（对齐原项目 Line 40-53）
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.save, color: Colors.white),
                    onPressed: _saveVariable,
                    tooltip: '保存',
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Comment（对齐原项目 Line 44）
                    if (widget.comment.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          widget.comment,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 14,
                          ),
                        ),
                      ),

                    // Variable TextField（对齐原项目 Line 45）
                    TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        labelText: 'Variable',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: null,
                      minLines: 10,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _saveVariable() {
    // 调用回调（对齐原项目 Line 59-62）
    widget.callback?.setVariable(widget.variableKey, _controller.text);

    // 关闭对话框
    Navigator.of(context).pop();
  }
}
