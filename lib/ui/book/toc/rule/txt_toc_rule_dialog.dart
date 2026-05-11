import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    // TODO: 需要从数据库加载 TXT 目录规则
    setState(() {
      _rules = [];
    });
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

  void _editRule(TxtTocRule rule) {
    // TODO: 显示编辑对话框
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('编辑规则'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              decoration: const InputDecoration(labelText: '规则名称'),
              controller: TextEditingController(text: rule.name),
            ),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(labelText: '正则表达式'),
              controller: TextEditingController(text: rule.rule),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              // TODO: 保存规则
              Navigator.pop(context);
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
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
            onPressed: () {
              // TODO: 从数据库删除规则
              setState(() {
                _rules.remove(rule);
              });
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  void _addNewRule() {
    // TODO: 显示添加对话框
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('添加规则'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TextField(decoration: InputDecoration(labelText: '规则名称')),
            const SizedBox(height: 8),
            const TextField(
              decoration: InputDecoration(labelText: '正则表达式'),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              // TODO: 保存新规则
              Navigator.pop(context);
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
  }
}
