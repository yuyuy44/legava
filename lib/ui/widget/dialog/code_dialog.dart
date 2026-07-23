/// 代码对话框 - 对应原项目的 CodeDialog.kt (77行)
///
/// 功能：
/// - 显示可编辑/只读的代码文本
/// - 支持 Legado/JSON/JavaScript 语法高亮
/// - 支持保存回调
/// - 支持 requestId 标识
library;

import 'package:flutter/material.dart';
import '../code/code_view.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 代码对话框回调接口
abstract class CodeDialogCallback {
  /// 代码保存回调
  void onCodeSave(String code, String? requestId);
}

/// 代码对话框
class CodeDialog extends StatefulWidget {
  /// 代码内容
  final String code;

  /// 是否禁用编辑（只读模式）
  final bool disableEdit;

  /// 请求 ID（用于标识）
  final String? requestId;

  /// 回调接口
  final CodeDialogCallback? callback;

  const CodeDialog({
    super.key,
    required this.code,
    this.disableEdit = true,
    this.requestId,
    this.callback,
  });

  @override
  State<CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<CodeDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // Toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Text(
                    widget.disableEdit ? 'code view' : 'code edit',
                    style: TextStyle(
                      color: Theme.of(context).appBarTheme.foregroundColor,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  // 如果不是只读模式，显示保存按钮
                  if (!widget.disableEdit)
                    IconButton(
                      icon: Icon(Icons.save, color: Theme.of(context).appBarTheme.foregroundColor),
                      onPressed: _saveCode,
                      tooltip: 'action_save'.getString(context),
                    ),
                ],
              ),
            ),

            // CodeView
            Expanded(
              child: CodeView(
                key: _codeViewKey,
                text: widget.code,
                enableSyntaxHighlight: true,
                enableAutoIndent: !widget.disableEdit,
              ),
            ),
          ],
        ),
      ),
    );
  }

  final GlobalKey _codeViewKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    // 延迟初始化语法高亮
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initCodeView();
    });
  }

  void _initCodeView() {
    final state = _codeViewKey.currentState as dynamic;
    if (state == null) return;

    // 添加语法高亮模式（对齐原项目 Line 44-46）
    if (state.addLegadoPattern is Function) state.addLegadoPattern();
    if (state.addJsonPattern is Function) state.addJsonPattern();
    if (state.addJsPattern is Function) state.addJsPattern();
  }

  void _saveCode() {
    final state = _codeViewKey.currentState as dynamic;
    if (state == null) return;

    // 获取代码内容（对齐原项目 Line 58）
    final code = state.getText is Function ? state.getText() : '';

    // 调用回调（对齐原项目 Line 60-61）
    widget.callback?.onCodeSave(code, widget.requestId);

    // 关闭对话框
    Navigator.of(context).pop();
  }
}
