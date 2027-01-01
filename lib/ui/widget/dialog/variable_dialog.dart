/// 变量对话框 - 对应原项目的 VariableDialog.kt (96行)
///
/// 功能：
/// - 显示和编辑单个变量
/// - 支持 comment 注释显示
/// - 支持保存回调
library;

import 'package:legava/ui/widget/dialog/keyboard_safe_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/utils/app_i18n.dart';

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
    // 对齐原项目 dialog_variable.xml: MATCH_PARENT x MATCH_PARENT（全屏）
    final screen = MediaQuery.of(context).size;
    return KeyboardSafeDialog(
      child: Dialog(
        child: SizedBox(
          width: screen.width,
          height: screen.height,
          child: Column(
            children: [
              // Toolbar（对齐原项目 Line 40-53: toolBar 背景为 primaryColor）
              Container(
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).primaryColor,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          color: Theme.of(context).appBarTheme.foregroundColor,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.save,
                        color: Theme.of(context).appBarTheme.foregroundColor,
                      ),
                      onPressed: _saveVariable,
                      tooltip: 'action_save'.getString(context),
                    ),
                  ],
                ),
              ),

              // Content（对齐原项目 dialog_variable.xml 字段顺序）
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // AccentTextView "variable"（对齐原项目 XML Line 30-35）
                      Padding(
                        padding: const EdgeInsets.all(3),
                        child: Text(
                          'variable',
                          style: TextStyle(
                            color: Color(ThemeConfig.getAccentColor()),
                          ),
                        ),
                      ),

                      // ThemeEditText tv_variable（对齐原项目 XML Line 37-41）
                      // 原项目 EditText 未设置 minLines，默认单行可扩展
                      TextField(
                        controller: _controller,
                        maxLines: null,
                        minLines: 1,
                      ),

                      // NestedScrollView 包裹的注释区域
                      // （对齐原项目 XML Line 43-70）
                      Expanded(
                        child: SingleChildScrollView(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // AccentTextView "@string/variable_comment"
                              // （对齐原项目 XML Line 54-58）
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: Text(
                                  AppI18n.t('variable_comment'),
                                  style: TextStyle(
                                    color: Color(ThemeConfig.getAccentColor()),
                                  ),
                                ),
                              ),

                              // TextView tv_comment（对齐原项目 XML Line 60-66:
                              // secondaryText 颜色, textIsSelectable）
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: SelectableText(
                                  widget.comment,
                                  style: TextStyle(
                                    color: Theme.of(context).hintColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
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
