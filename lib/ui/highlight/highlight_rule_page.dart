/// 高亮规则管理页
///
/// 对应原项目: ui/highlight/HighlightRuleActivity.kt
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/ui/highlight/edit/highlight_rule_edit_dialog.dart'; // showHighlightRuleEditDialog
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/utils/app_i18n.dart'; // AppI18n

/// 高亮规则管理页
class HighlightRulePage extends ConsumerWidget {
  const HighlightRulePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncRules = ref.watch(highlightRuleListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppI18n.t('highlight_rule')),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(highlightRuleListProvider.notifier).reload(),
          ),
        ],
      ),
      body: asyncRules.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (rules) {
          if (rules.isEmpty) {
            return Center(child: Text(AppI18n.t('highlight_rule_empty')));
          }
          return ListView.builder(
            itemCount: rules.length,
            itemBuilder: (context, index) =>
                _buildTile(context, ref, rules[index]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => unawaited(showHighlightRuleEditDialog(context)),
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildTile(
    BuildContext context,
    WidgetRef ref,
    HighlightRule rule,
  ) {
    return ListTile(
      title: Text(rule.displayName),
      subtitle: Text(
        rule.isRegex ? '/${rule.pattern}/' : rule.pattern,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      leading: Switch(
        value: rule.isEnabled,
        onChanged: (v) => unawaited(
          ref.read(highlightRuleListProvider.notifier).setEnabled(rule, v),
        ),
      ),
      trailing: PopupMenuButton<_RuleAction>(
        onSelected: (action) => _onAction(context, ref, action, rule),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _RuleAction.edit,
            child: Text(AppI18n.t('edit')),
          ),
          const PopupMenuItem(
            value: _RuleAction.moveToTop,
            child: Text('移到最前'),
          ),
          const PopupMenuItem(
            value: _RuleAction.moveToBottom,
            child: Text('移到最后'),
          ),
          PopupMenuItem(
            value: _RuleAction.delete,
            child: Text(AppI18n.t('delete')),
          ),
        ],
      ),
    );
  }

  void _onAction(
    BuildContext context,
    WidgetRef ref,
    _RuleAction action,
    HighlightRule rule,
  ) {
    final notifier = ref.read(highlightRuleListProvider.notifier);
    switch (action) {
      case _RuleAction.edit:
        unawaited(showHighlightRuleEditDialog(context, rule: rule));
        break;
      case _RuleAction.moveToTop:
        unawaited(notifier.move({rule.uuid}, true));
        break;
      case _RuleAction.moveToBottom:
        unawaited(notifier.move({rule.uuid}, false));
        break;
      case _RuleAction.delete:
        unawaited(notifier.remove(rule));
        break;
    }
  }
}

/// 单条规则的操作
enum _RuleAction { edit, moveToTop, moveToBottom, delete }
