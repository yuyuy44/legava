import 'dart:async';

import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/highlight/highlight_rule_loader.dart';
import 'package:legava/ui/highlight/highlight_rule_view_model.dart';
import 'package:legava/utils/app_i18n.dart';

/// 高亮分组管理（对应原项目 HighlightGroupManageDialog）
///
/// 列出已有分组，可改名，可删除。删除时给三条路：
/// - 删除：把该分组下的规则**全部删掉**
/// - 移入分组：把规则移到别的分组（或「未分组」），规则保留
/// - 取消
///
/// 这个三选一是必要的：直接删分组会让用户丢失规则，而只提供移动又删不掉。
class HighlightGroupManageDialog extends ConsumerStatefulWidget {
  const HighlightGroupManageDialog({super.key});

  @override
  ConsumerState<HighlightGroupManageDialog> createState() =>
      _HighlightGroupManageDialogState();
}

class _HighlightGroupManageDialogState
    extends ConsumerState<HighlightGroupManageDialog> {
  List<String> _groups = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final groups = await appDb.highlightRuleDao.groups();
    if (!mounted) return;
    setState(() {
      _groups = groups;
      _loading = false;
    });
  }

  /// 所有写操作收尾都要失效缓存，否则改完在阅读页看不到变化
  Future<void> _refresh() async {
    HighlightRuleLoader.invalidate();
    await ref.read(highlightRuleListProvider.notifier).reload();
    await _load();
  }

  Future<void> _rename(String group) async {
    final controller = TextEditingController(text: group);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('group_edit')),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: AppI18n.t('group_name'),
            border: const OutlineInputBorder(),
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () {
              final text = controller.text.trim();
              // 空名字不改（上游 takeIf { it.isNotEmpty() }）
              Navigator.pop(context, text.isEmpty ? null : text);
            },
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name == group) return;
    await appDb.highlightRuleDao.moveGroup(group, name);
    await _refresh();
  }

  /// 选择移动目标：其它分组，或「未分组」（null）
  Future<void> _chooseMoveTarget(String source) async {
    final others = _groups.where((g) => g != source).toList();
    final target = await showDialog<String?>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppI18n.t('move_to_group')),
        children: [
          for (final g in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, g),
              child: Text(g),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, _noGroupSentinel),
            child: Text(AppI18n.t('no_group')),
          ),
        ],
      ),
    );
    if (target == null) return;
    final real = target == _noGroupSentinel ? null : target;
    await appDb.highlightRuleDao.moveGroup(source, real);
    await _refresh();
  }

  /// 用哨兵区分「未分组」与「对话框被取消」——两者都可能是 null
  static const String _noGroupSentinel = '__no_group__';

  Future<void> _delete(String group) async {
    final action = await showDialog<_DeleteAction>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('highlight_rule_group_delete')),
        content: Text(AppI18n.t('highlight_rule_group_delete_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteAction.cancel),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteAction.move),
            child: Text(AppI18n.t('move_to_group')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DeleteAction.delete),
            child: Text(AppI18n.t('delete')),
          ),
        ],
      ),
    );

    switch (action) {
      case _DeleteAction.delete:
        await appDb.highlightRuleDao.deleteGroup(group);
        await _refresh();
        break;
      case _DeleteAction.move:
        await _chooseMoveTarget(group);
        break;
      case _DeleteAction.cancel:
      case null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            AppBar(
              title: Text(AppI18n.t('highlight_rule_group_manage')),
              automaticallyImplyLeading: false,
            ),
            if (_loading)
              const Expanded(
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_groups.isEmpty)
              Expanded(
                child: EmptyView(text: AppI18n.t('no_group')),
              )
            else
              Expanded(
                child: ListView.builder(
                  itemCount: _groups.length,
                  itemBuilder: (context, index) {
                    final group = _groups[index];
                    return ListTile(
                      title: Text(group),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            tooltip: AppI18n.t('group_edit'),
                            onPressed: () => unawaited(_rename(group)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: AppI18n.t('delete'),
                            onPressed: () => unawaited(_delete(group)),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

enum _DeleteAction { delete, move, cancel }
