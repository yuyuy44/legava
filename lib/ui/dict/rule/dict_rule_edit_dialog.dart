/// 词典规则编辑对话框 - 对应原 Android 项目的 DictRuleEditDialog.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import 'dart:convert';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart'; // AppLog

/// 词典规则编辑对话框
class DictRuleEditDialog extends ConsumerStatefulWidget {
  final String? ruleName;

  const DictRuleEditDialog({super.key, this.ruleName});

  @override
  ConsumerState<DictRuleEditDialog> createState() => _DictRuleEditDialogState();
}

class _DictRuleEditDialogState extends ConsumerState<DictRuleEditDialog> {
  final _nameController = TextEditingController();
  final _urlRuleController = TextEditingController();
  final _showRuleController = TextEditingController();

  DictRule? _dictRule;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRule());
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlRuleController.dispose();
    _showRuleController.dispose();
    super.dispose();
  }

  /// 加载词典规则
  Future<void> _loadRule() async {
    if (widget.ruleName != null) {
      try {
        final rule = await appDb.dictRuleDao.getByName(widget.ruleName!);
        if (mounted) {
          setState(() {
            _dictRule = rule;
            _nameController.text = rule?.name ?? '';
            _urlRuleController.text = rule?.urlRule ?? '';
            _showRuleController.text = rule?.showRule ?? '';
            _isLoading = false;
          });
        }
      } catch (e) {
        AppLog().put('加载词典规则失败', error: e);
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 获取当前编辑的规则
  DictRule _getDictRule() {
    final rule =
        _dictRule?.copyWith(
          name: _nameController.text,
          urlRule: _urlRuleController.text,
          showRule: _showRuleController.text,
        ) ??
        DictRule(
          name: _nameController.text,
          urlRule: _urlRuleController.text,
          showRule: _showRuleController.text,
        );
    return rule;
  }

  /// 保存规则
  Future<void> _saveRule() async {
    final newRule = _getDictRule();

    try {
      // 如果存在旧规则，先删除
      if (_dictRule != null) {
        await appDb.dictRuleDao.deleteDictRule(dictRule: _dictRule);
      }

      // 插入新规则
      await appDb.dictRuleDao.insertDictRule(dictRule: newRule);

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.tFormat('save_failed', [e]))),
        );
      }
    }
  }

  /// 复制规则到剪贴板（对应原项目 Line 101-103）
  void _copyRule() {
    final rule = _getDictRule();
    final json = jsonEncode(rule.toJson());

    // 复制到剪贴板（对应原项目 context.sendToClip）
    unawaited(Clipboard.setData(ClipboardData(text: json)));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('copied_to_clipboard'.getString(context))),
    );
  }

  /// 从剪贴板粘贴规则（对应原项目 Line 105-118）
  Future<void> _pasteRule() async {
    try {
      // 获取剪贴板内容（对应原项目 Line 106）
      final data = await Clipboard.getData(Clipboard.kTextPlain);

      if (data == null || data.text == null || data.text!.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('clipboard_no_content'.getString(context))),
        );
        return;
      }

      // 解析 JSON（对应原项目 Line 112）
      final jsonData = jsonDecode(data.text!);
      final rule = DictRule.fromJson(jsonData as Map<String, dynamic>);

      if (!mounted) return;

      // 更新界面（对应原项目 Line 114）
      setState(() {
        _dictRule = rule;
        _nameController.text = rule.name;
        _urlRuleController.text = rule.urlRule;
        _showRuleController.text = rule.showRule;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('paste_success'.getString(context))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('wrong_format'.getString(context))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).primaryColor,
            child: Row(
              children: [
                Text(
                  'dict_rule'.getString(context),
                  style: TextStyle(
                    color: Theme.of(context).appBarTheme.foregroundColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                // 保存按钮
                IconButton(
                  icon: Icon(
                    Icons.save,
                    color: Theme.of(context).appBarTheme.foregroundColor,
                  ),
                  tooltip: 'action_save'.getString(context),
                  onPressed: _saveRule,
                ),
                // 复制按钮
                IconButton(
                  icon: Icon(
                    Icons.copy,
                    color: Theme.of(context).appBarTheme.foregroundColor,
                  ),
                  tooltip: 'copy_label'.getString(context),
                  onPressed: _copyRule,
                ),
                // 粘贴按钮
                IconButton(
                  icon: Icon(
                    Icons.paste,
                    color: Theme.of(context).appBarTheme.foregroundColor,
                  ),
                  tooltip: 'paste_label'.getString(context),
                  onPressed: _pasteRule,
                ),
              ],
            ),
          ),

          // 内容区域
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // 规则名称
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'name'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // URL 规则
                    TextField(
                      controller: _urlRuleController,
                      decoration: InputDecoration(
                        labelText: 'url_rule_label'.getString(context),
                        hintText: 'please_input_search_url_rule'.getString(
                          context,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),

                    // 显示规则
                    TextField(
                      controller: _showRuleController,
                      decoration: InputDecoration(
                        labelText: 'show_rule_label'.getString(context),
                        hintText: 'please_input_show_rule'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                      maxLines: 5,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
