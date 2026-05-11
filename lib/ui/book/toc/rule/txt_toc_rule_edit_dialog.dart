import 'package:flutter/material.dart';
import 'package:legado_flutter/data/entities/txt_toc_rule.dart';

/// TXT 目录规则编辑对话框 - 对应原 Android 项目的 TxtTocRuleEditDialog.kt
///
/// TODO: 需要实现完整的规则编辑功能（正则表达式验证、复制/粘贴等）
class TxtTocRuleEditDialog extends StatefulWidget {
  final TxtTocRule? rule; // null 表示新建
  final Function(TxtTocRule) onSave;

  const TxtTocRuleEditDialog({super.key, this.rule, required this.onSave});

  @override
  State<TxtTocRuleEditDialog> createState() => _TxtTocRuleEditDialogState();
}

class _TxtTocRuleEditDialogState extends State<TxtTocRuleEditDialog> {
  late TextEditingController _nameController;
  late TextEditingController _ruleController;
  late TextEditingController _exampleController;
  bool _enable = true;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.rule?.name ?? '');
    _ruleController = TextEditingController(text: widget.rule?.rule ?? '');
    _exampleController = TextEditingController(
      text: widget.rule?.example ?? '',
    );
    _enable = widget.rule?.enable ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ruleController.dispose();
    _exampleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏
            AppBar(
              title: Text(widget.rule == null ? '新建规则' : '编辑规则'),
              actions: [
                // 保存按钮
                IconButton(
                  icon: const Icon(Icons.save),
                  onPressed: _saveRule,
                  tooltip: '保存',
                ),
                // 更多操作菜单
                PopupMenuButton<String>(
                  onSelected: _handleMenuAction,
                  itemBuilder: (context) => [
                    const PopupMenuItem<String>(value: 'copy', child: Text('复制规则')),
                    const PopupMenuItem<String>(value: 'paste', child: Text('粘贴规则')),
                    const PopupMenuItem<String>(value: 'test', child: Text('测试规则')),
                  ],
                ),
              ],
            ),
            // 表单内容
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 规则名称
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '规则名称',
                        border: OutlineInputBorder(),
                        hintText: '输入规则名称',
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 正则表达式
                    TextField(
                      controller: _ruleController,
                      decoration: const InputDecoration(
                        labelText: '正则表达式',
                        border: OutlineInputBorder(),
                        hintText: '输入匹配章节的正则表达式',
                      ),
                      maxLines: 5,
                    ),
                    const SizedBox(height: 16),
                    // 示例文本
                    TextField(
                      controller: _exampleController,
                      decoration: const InputDecoration(
                        labelText: '示例文本',
                        border: OutlineInputBorder(),
                        hintText: '输入用于测试的示例文本',
                      ),
                      maxLines: 5,
                    ),
                    const SizedBox(height: 16),
                    // 启用状态
                    Row(
                      children: [
                        const Text('启用'),
                        Switch(
                          value: _enable,
                          onChanged: (value) {
                            setState(() {
                              _enable = value;
                            });
                          },
                        ),
                      ],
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

  /// 保存规则
  void _saveRule() {
    final name = _nameController.text.trim();
    final rule = _ruleController.text.trim();
    final example = _exampleController.text.trim();

    // 验证
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('名称不能为空')));
      return;
    }

    if (rule.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('正则表达式不能为空')));
      return;
    }

    // 验证正则表达式
    try {
      RegExp(rule);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('正则表达式格式错误: $e')));
      return;
    }

    // 创建规则对象
    final tocRule = TxtTocRule(
      id: widget.rule?.id ?? 0,
      name: name,
      rule: rule,
      example: example.isEmpty ? null : example,
      enable: _enable,
      serialNumber: widget.rule?.serialNumber ?? 0,
    );

    widget.onSave(tocRule);
    Navigator.pop(context);
  }

  /// 处理菜单操作
  void _handleMenuAction(String action) {
    switch (action) {
      case 'copy':
        // TODO: 复制规则到剪贴板
        break;
      case 'paste':
        // TODO: 从剪贴板粘贴规则
        break;
      case 'test':
        // TODO: 测试规则
        break;
    }
  }
}
