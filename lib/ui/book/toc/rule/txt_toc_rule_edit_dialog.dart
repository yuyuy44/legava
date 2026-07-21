import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'dart:convert'; // jsonDecode, jsonEncode
import 'package:legava_flutter/data/entities/txt_toc_rule.dart';

/// TXT 目录规则编辑对话框 - 对应原 Android 项目的 TxtTocRuleEditDialog.kt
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
                    const PopupMenuItem<String>(
                      value: 'copy',
                      child: Text('复制规则'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'paste',
                      child: Text('粘贴规则'),
                    ),
                    const PopupMenuItem<String>(
                      value: 'test',
                      child: Text('测试规则'),
                    ),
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
  Future<void> _handleMenuAction(String action) async {
    switch (action) {
      case 'copy':
        // 复制规则到剪贴板（对应原项目 Line 67）
        await _copyRuleToClipboard();
        break;
      case 'paste':
        // 从剪贴板粘贴规则（对应原项目 Line 68-70）
        await _pasteRuleFromClipboard();
        break;
      case 'test':
        // 测试规则（使用示例文本验证正则表达式）
        _testRule();
        break;
    }
  }

  /// 复制规则到剪贴板
  Future<void> _copyRuleToClipboard() async {
    try {
      final tocRule = TxtTocRule(
        id: widget.rule?.id ?? 0,
        name: _nameController.text.trim(),
        rule: _ruleController.text.trim(),
        example: _exampleController.text.trim().isEmpty
            ? null
            : _exampleController.text.trim(),
        enable: _enable,
        serialNumber: widget.rule?.serialNumber ?? 0,
      );

      // 转换为 JSON
      final jsonString = jsonEncode(tocRule.toJson());

      // 复制到剪贴板
      await Clipboard.setData(ClipboardData(text: jsonString));

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已复制规则到剪贴板')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('复制失败: $e')));
    }
  }

  /// 从剪贴板粘贴规则
  Future<void> _pasteRuleFromClipboard() async {
    try {
      // 获取剪贴板内容
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      final text = clipboardData?.text;

      if (text == null || text.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('剪贴板为空')));
        return;
      }

      // 尝试解析 JSON
      final jsonData = jsonDecode(text);
      if (jsonData is! Map<String, dynamic>) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('格式不对')));
        return;
      }

      // 转换为 TxtTocRule
      final pastedRule = TxtTocRule.fromJson(jsonData);

      if (!mounted) return;

      // 更新表单
      setState(() {
        _nameController.text = pastedRule.name;
        _ruleController.text = pastedRule.rule;
        _exampleController.text = pastedRule.example ?? '';
        _enable = pastedRule.enable;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('已粘贴规则')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('粘贴失败: $e')));
    }
  }

  /// 测试规则（使用示例文本验证正则表达式）
  void _testRule() {
    final ruleText = _ruleController.text.trim();
    final exampleText = _exampleController.text.trim();

    if (ruleText.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先输入正则表达式')));
      return;
    }

    if (exampleText.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请先输入示例文本')));
      return;
    }

    try {
      // 编译正则表达式
      final regex = RegExp(ruleText, multiLine: true);

      // 执行匹配
      final matches = regex.allMatches(exampleText).toList();

      if (!mounted) return;

      if (matches.isEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未找到匹配项')));
      } else {
        // 显示匹配结果
        final matchResults = matches
            .map((m) {
              final matchedText = exampleText.substring(m.start, m.end);
              // 如果有捕获组，显示第一个捕获组
              if (m.groupCount > 0 && m.group(1) != null) {
                return '完整匹配: "$matchedText"\n捕获组: "${m.group(1)}"';
              }
              return '匹配: "$matchedText"';
            })
            .take(5)
            .join('\n\n'); // 最多显示 5 个匹配

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('找到 ${matches.length} 个匹配'),
            content: SingleChildScrollView(child: Text(matchResults)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('正则表达式错误: $e')));
    }
  }
}
