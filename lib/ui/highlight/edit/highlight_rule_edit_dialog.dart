/// 高亮规则的编辑对话框
///
/// 对应原项目: ui/highlight/edit/HighlightRuleEditDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/utils/app_i18n.dart'; // AppI18n

/// 显示编辑对话框，返回是否保存成功
Future<bool> showHighlightRuleEditDialog(
  BuildContext context, {
  HighlightRule? rule,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _HighlightRuleEditDialog(rule: rule),
  );
  return result ?? false;
}

class _HighlightRuleEditDialog extends ConsumerStatefulWidget {
  const _HighlightRuleEditDialog({this.rule});

  /// 为空表示新建
  final HighlightRule? rule;

  @override
  ConsumerState<_HighlightRuleEditDialog> createState() =>
      _HighlightRuleEditDialogState();
}

class _HighlightRuleEditDialogState
    extends ConsumerState<_HighlightRuleEditDialog> {
  late final TextEditingController _name;
  late final TextEditingController _pattern;
  late final TextEditingController _scope;
  late final TextEditingController _group;
  late final TextEditingController _timeout;

  late bool _isRegex;
  late bool _applyToTitle;
  late bool _applyToBody;
  String? _error;

  bool get _isNew => widget.rule == null;

  @override
  void initState() {
    super.initState();
    final r = widget.rule;
    _name = TextEditingController(text: r?.name ?? '');
    _pattern = TextEditingController(text: r?.pattern ?? '');
    _scope = TextEditingController(text: r?.scope ?? '');
    _group = TextEditingController(text: r?.group ?? '');
    _timeout = TextEditingController(
      text: '${r?.timeoutMillisecond ?? HighlightRule.defaultTimeoutMilliseconds}',
    );
    _isRegex = r?.isRegex ?? false;
    _applyToTitle = r?.applyToTitle ?? false;
    _applyToBody = r?.applyToBody ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _pattern.dispose();
    _scope.dispose();
    _group.dispose();
    _timeout.dispose();
    super.dispose();
  }

  /// 收集表单，非法输入返回 null 并给出提示
  HighlightRule? _collect() {
    final pattern = _pattern.text.trim();
    if (pattern.isEmpty) {
      setState(() => _error = AppI18n.t('highlight_rule_pattern'));
      return null;
    }
    final timeout = int.tryParse(_timeout.text.trim());
    if (timeout == null || timeout <= 0) {
      setState(() => _error = AppI18n.t('highlight_rule_pattern'));
      return null;
    }
    final group = _group.text.trim();
    return HighlightRule(
      id: widget.rule?.id ?? 0,
      uuid: widget.rule?.uuid,
      name: _name.text.trim(),
      pattern: pattern,
      isRegex: _isRegex,
      scope: _scope.text.trim().isEmpty ? null : _scope.text.trim(),
      isEnabled: widget.rule?.isEnabled ?? true,
      style: widget.rule?.style ?? '',
      order: widget.rule?.order ?? HighlightRule.defaultOrder,
      timeoutMillisecond: timeout,
      group: group.isEmpty ? null : group,
      applyToTitle: _applyToTitle,
      applyToBody: _applyToBody,
    );
  }

  Future<void> _save() async {
    final rule = _collect();
    if (rule == null) return;
    final error = await ref.read(highlightRuleListProvider.notifier).save(rule);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isNew
            ? AppI18n.t('highlight_rule_add')
            : AppI18n.t('highlight_rule_edit_title'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: AppI18n.t('name')),
            ),
            TextField(
              controller: _pattern,
              decoration:
                  InputDecoration(labelText: AppI18n.t('highlight_rule_pattern')),
              maxLines: 2,
            ),
            SwitchListTile(
              title: const Text('正则'),
              value: _isRegex,
              onChanged: (v) => setState(() => _isRegex = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            TextField(
              controller: _scope,
              decoration: InputDecoration(
                labelText: AppI18n.t('highlight_rule_scope_hint'),
              ),
            ),
            TextField(
              controller: _group,
              decoration: InputDecoration(
                labelText: AppI18n.t('highlight_rule_group_hint'),
              ),
            ),
            SwitchListTile(
              title: Text(AppI18n.t('highlight_rule_apply_to_title')),
              value: _applyToTitle,
              onChanged: (v) => setState(() => _applyToTitle = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              title: const Text('作用于正文'),
              value: _applyToBody,
              onChanged: (v) => setState(() => _applyToBody = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            TextField(
              controller: _timeout,
              decoration: const InputDecoration(labelText: '正则超时（毫秒）'),
              keyboardType: TextInputType.number,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(AppI18n.t('cancel')),
        ),
        TextButton(
          onPressed: _save,
          child: Text(AppI18n.t('ok')),
        ),
      ],
    );
  }
}
