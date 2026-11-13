import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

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
    unawaited(_loadRules());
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_rule_failed_arg', [e]))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('text_chapter_list_rule'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: _rules.isEmpty
            ? EmptyView(text: 'no_rule'.getString(context))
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
                            color: Color(ThemeConfig.getAccentColor()),
                          ),
                        IconButton(
                          icon: const Icon(Icons.edit),
                          onPressed: () {
                            unawaited(_editRule(rule));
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
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () {
            unawaited(_addNewRule());
          },
          child: Text('add'.getString(context)),
        ),
        ElevatedButton(
          onPressed: () {
            if (_selectedName != null) {
              Navigator.pop(context, _selectedName);
            }
          },
          child: Text('confirm'.getString(context)),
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
          title: Text('edit_rule'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'rule_name_label'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ruleController,
                decoration: InputDecoration(
                  labelText: 'regex_expression'.getString(context),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: exampleController,
                decoration: InputDecoration(
                  labelText: 'example_text'.getString(context),
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty ||
                    ruleController.text.isEmpty) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('name_and_rule_empty'.getString(context)),
                    ),
                  );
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppI18n.tFormat('save_failed', [e])),
                    ),
                  );
                }
              },
              child: Text('action_save'.getString(context)),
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
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            AppI18n.tFormat('confirm_delete_with_name', [rule.name]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () async {
                try {
                  await appDb.txtTocRuleDao.deleteTxtTocRule(rule: rule);
                  if (!context.mounted) return;
                  Navigator.pop(context);
                  // 重新加载列表
                  await _loadRules();
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppI18n.tFormat('delete_failed', [e])),
                    ),
                  );
                }
              },
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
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
          title: Text('add_rule'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'rule_name_label'.getString(context),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: ruleController,
                decoration: InputDecoration(
                  labelText: 'regex_expression'.getString(context),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: exampleController,
                decoration: InputDecoration(
                  labelText: 'example_text_optional'.getString(context),
                ),
                maxLines: 2,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            ElevatedButton(
              onPressed: () async {
                if (nameController.text.isEmpty ||
                    ruleController.text.isEmpty) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('name_and_rule_empty'.getString(context)),
                    ),
                  );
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
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppI18n.tFormat('add_failed_arg', [e])),
                    ),
                  );
                }
              },
              child: Text('add'.getString(context)),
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
