import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/txt_toc_rule.dart';

/// TXT 目录规则对话框 - 对应原 Android 项目的 TxtTocRuleDialog
class TxtTocRuleDialog extends ConsumerStatefulWidget {
  final String? tocRegex;

  const TxtTocRuleDialog({super.key, this.tocRegex});

  @override
  ConsumerState<TxtTocRuleDialog> createState() => _TxtTocRuleDialogState();
}

class _TxtTocRuleDialogState extends ConsumerState<TxtTocRuleDialog> {
  List<TxtTocRule> _rules = [];
  String? _selectedName;

  @override
  void initState() {
    super.initState();
    _loadRules();
  }

  Future<void> _loadRules() async {
    try {
      final rules = await appDb.txtTocRuleDao.all;

      if (!mounted) return;

      setState(() {
        _rules = rules;
      });

      // 如果传入了 tocRegex，自动选择匹配的规则（对应原项目 Line 126-138）
      if (widget.tocRegex != null && _selectedName == null) {
        for (final rule in _rules) {
          if (rule.rule == widget.tocRegex) {
            setState(() {
              _selectedName = rule.name;
            });
            break;
          }
        }
        // 如果没有找到匹配的规则，设置为空字符串
        if (_selectedName == null) {
          setState(() {
            _selectedName = '';
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      // 错误处理：显示错误信息
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载规则失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('TXT 目录规则'),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: _rules.isEmpty
            ? const Center(child: Text('暂无规则'))
            : ListView.builder(
                itemCount: _rules.length,
                itemBuilder: (context, index) {
                  final rule = _rules[index];
                  final isSelected = rule.name == _selectedName;

                  return ListTile(
                    title: Text(rule.name),
                    subtitle: Text(
                      rule.rule,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isSelected)
                          Icon(
                            Icons.check,
                            color: Theme.of(context).primaryColor,
                          ),
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () {
                            _editRule(rule);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () {
                            _deleteRule(rule);
                          },
                        ),
                      ],
                    ),
                    selected: isSelected,
                    onTap: () {
                      _selectRule(rule);
                    },
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () {
            _addNewRule();
          },
          child: const Text('添加'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_selectedName != null) {
              Navigator.pop(context, _selectedName);
            }
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  void _selectRule(TxtTocRule rule) {
    setState(() {
      _selectedName = rule.name;
    });
  }

  Future<void> _editRule(TxtTocRule rule) async {
    final nameController = TextEditingController(text: rule.name);
    final ruleController = TextEditingController(text: rule.rule);
    final exampleController = TextEditingController(text: rule.example ?? '');

    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('编辑规则'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: '规则名称'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ruleController,
                decoration: const InputDecoration(labelText: '正则表达式'),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: exampleController,
                decoration: const InputDecoration(labelText: '示例文本'),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty ||
                    ruleController.text.isEmpty) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('名称和规则不能为空')));
                  return;
                }

                // 更新规则
                final updatedRule = rule.copyWith(
                  name: nameController.text,
                  rule: ruleController.text,
                  example: exampleController.text.isEmpty
                      ? null
                      : exampleController.text,
                );

                try {
                  await appDb.txtTocRuleDao.updateTxtTocRule(rule: updatedRule);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  // 重新加载列表
                  await _loadRules();
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      );
    } finally {
      nameController.dispose();
      ruleController.dispose();
      exampleController.dispose();
    }
  }

  void _deleteRule(TxtTocRule rule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('确定要删除规则 "${rule.name}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await appDb.txtTocRuleDao.deleteTxtTocRule(rule: rule);
                if (!context.mounted) return;
                Navigator.pop(context);
                // 重新加载列表
                await _loadRules();
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('删除失败: $e')));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  Future<void> _addNewRule() async {
    final nameController = TextEditingController();
    final ruleController = TextEditingController();
    final exampleController = TextEditingController();

    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('添加规则'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: '规则名称'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ruleController,
                decoration: const InputDecoration(labelText: '正则表达式'),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: exampleController,
                decoration: const InputDecoration(labelText: '示例文本（可选）'),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty ||
                    ruleController.text.isEmpty) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('名称和规则不能为空')));
                  return;
                }

                // 创建新规则
                final newRule = TxtTocRule(
                  id: DateTime.now().millisecondsSinceEpoch,
                  name: nameController.text,
                  rule: ruleController.text,
                  example: exampleController.text.isEmpty
                      ? null
                      : exampleController.text,
                  enable: true,
                  serialNumber: 0,
                );

                try {
                  await appDb.txtTocRuleDao.insertTxtTocRule(rule: newRule);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  // 重新加载列表
                  await _loadRules();
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
                }
              },
              child: const Text('添加'),
            ),
          ],
        ),
      );
    } finally {
      nameController.dispose();
      ruleController.dispose();
      exampleController.dispose();
    }
  }
}
