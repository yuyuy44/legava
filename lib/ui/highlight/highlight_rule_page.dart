/// 高亮规则管理页
///
/// 对应原项目: ui/highlight/HighlightRuleActivity.kt
library;

import 'package:legava/ui/widget/safe_fab_location.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:file_drop/file_selector.dart'; // getSaveLocation, XTypeGroup
import 'package:share_plus/share_plus.dart';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/storage/export_file.dart';
import 'package:legava/helpers/highlight/highlight_action_trigger.dart';
import 'package:legava/ui/highlight/edit/highlight_rule_edit_dialog.dart'; // showHighlightRuleEditDialog
import 'package:legava/ui/highlight/import_highlight_rule_dialog.dart'; // ImportHighlightRuleDialog
import 'package:legava/ui/highlight/highlight_group_manage_dialog.dart'; // HighlightGroupManageDialog
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/app_toast.dart';

/// 高亮规则管理页
class HighlightRulePage extends ConsumerStatefulWidget {
  const HighlightRulePage({super.key});

  @override
  ConsumerState<HighlightRulePage> createState() => _HighlightRulePageState();
}

class _HighlightRulePageState extends ConsumerState<HighlightRulePage> {
  /// 当前分组筛选，空串表示全部
  String _groupFilter = '';

  /// 批量选择（对应上游 SelectActionBar）
  final Set<String> _selected = {};
  bool _isSelectionMode = false;

  /// 导出规则为 JSON（对应原项目 exportRules Line 175-190）
  ///
  /// 与导入配套：用 [HighlightRuleFile] 包装，带 type 字段。空列表时提示，
  /// 不弹文件选择器。
  Future<void> _exportRules(List<HighlightRule> rules) async {
    if (rules.isEmpty) {
      if (!mounted) return;
      AppToast.showMessage(AppI18n.t('highlight_rule_empty'));
      return;
    }

    try {
      const fileName = 'HighlightRules.json';
      final savedPath = await saveExportText(
        content: encodeRulesForExport(rules),
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (savedPath == null) return;

      // 与替换规则页一致：路径进剪贴板，方便用户找到文件
      await Clipboard.setData(ClipboardData(text: savedPath));
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.exportSuccessPathCopiedArg(savedPath));
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.exportFailedArg(e));
    }
  }

  /// 从本地 JSON 文件导入（对应上游 HighlightRuleActivity.kt:57-59,120-125）
  Future<void> _importFromFile() async {
    try {
      final files = await openFiles(
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (files.isEmpty || !mounted) return;
      final bytes = await files.first.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: true);
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (_) => ImportHighlightRuleDialog(initialText: text),
      );
      if (ok == true && mounted) setState(() {});
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.importFailedArg(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final asyncRules = ref.watch(highlightRuleListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppI18n.t('highlight_rule')),
        actions: [
          // 对应上游 menu_import_local：先选 .json 文件，再传入导入对话框
          IconButton(
            icon: const Icon(Icons.file_upload),
            tooltip: AppI18n.t('import'),
            onPressed: _importFromFile,
          ),
          // 导出全部（对应原项目 menu_export_all）
          IconButton(
            icon: const Icon(Icons.file_download),
            tooltip: AppI18n.t('export'),
            onPressed: () =>
                unawaited(_exportRules(asyncRules.value ?? const [])),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(highlightRuleListProvider.notifier).reload(),
          ),
          // 高亮唤起方式（对应上游 AppConfig.highlightActionTrigger）
          IconButton(
            icon: const Icon(Icons.touch_app),
            tooltip: AppI18n.t('highlight_action_trigger'),
            onPressed: _showActionTriggerDialog,
          ),
          _buildGroupMenu(asyncRules.value ?? const []),
        ],
      ),
      body: asyncRules.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => EmptyView(text: '$e'),
        data: (rules) {
          final shown = _filter(rules);
          if (shown.isEmpty) {
            return EmptyView(text: AppI18n.t('highlight_rule_empty'));
          }
          return Column(
            children: [
              if (_isSelectionMode) _buildSelectActionBar(),
              Expanded(
                // 分组筛选下显示索引与全量 order 不一致，禁用拖拽避免错位
                child: _groupFilter.isEmpty
                    ? DragSelectReorderableListView(
                        itemCount: shown.length,
                        callback: _HighlightDragSelectCallback(shown, (
                          index,
                          selected,
                        ) {
                          if (index < 0 || index >= shown.length) return;
                          if (!mounted) return;
                          setState(() {
                            _isSelectionMode = true;
                            if (selected) {
                              _selected.add(shown[index].uuid);
                            } else {
                              _selected.remove(shown[index].uuid);
                            }
                          });
                        }),
                        selectedIndices: _selectedIndices(shown),
                        onReorder: (oldIndex, newIndex) {
                          if (oldIndex < 0 ||
                              oldIndex >= shown.length ||
                              newIndex < 0 ||
                              newIndex > shown.length) {
                            return;
                          }
                          final target = newIndex > oldIndex
                              ? newIndex - 1
                              : newIndex;
                          if (target < 0 || target >= shown.length) return;
                          unawaited(
                            ref
                                .read(highlightRuleListProvider.notifier)
                                .reorder(
                                  shown[oldIndex].uuid,
                                  shown[target].uuid,
                                ),
                          );
                        },
                        keyBuilder: (index) => ValueKey(shown[index].uuid),
                        itemBuilder: (context, index) =>
                            _buildTile(context, ref, shown[index]),
                      )
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (context, index) =>
                            _buildTile(context, ref, shown[index]),
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButtonLocation: const SafeFabLocation(),
      floatingActionButton: FloatingActionButton(
        onPressed: () => unawaited(showHighlightRuleEditDialog(context)),
        child: const Icon(Icons.add),
      ),
    );
  }

  Set<int> _selectedIndices(List<HighlightRule> shown) {
    final indices = <int>{};
    for (var i = 0; i < shown.length; i++) {
      if (_selected.contains(shown[i].uuid)) indices.add(i);
    }
    return indices;
  }

  /// 批量选择操作栏
  Widget _buildSelectActionBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.1),
      child: Row(
        children: [
          Text('${_selected.length}'),
          const Spacer(),
          IconButton(
            icon: const Icon(Icons.select_all),
            tooltip: AppI18n.t('select_all'),
            onPressed: () => setState(() {
              _selected.addAll(
                ref.read(highlightRuleListProvider).value?.map((r) => r.uuid) ??
                    const <String>[],
              );
            }),
          ),
          IconButton(
            icon: const Icon(Icons.deselect),
            onPressed: () => setState(() => _selected.clear()),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: AppI18n.t('select_action'),
            onSelected: _onSelectionMenuSelected,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'enable',
                child: Text(AppI18n.t('enable_selected')),
              ),
              PopupMenuItem(
                value: 'disable',
                child: Text(AppI18n.t('disable_selected')),
              ),
              PopupMenuItem(
                value: 'top',
                child: Text(AppI18n.t('top_selected')),
              ),
              PopupMenuItem(
                value: 'bottom',
                child: Text(AppI18n.t('bottom_selected')),
              ),
              PopupMenuItem(
                value: 'share',
                child: Text(AppI18n.t('share_selected')),
              ),
              PopupMenuItem(value: 'delete', child: Text(AppI18n.t('delete'))),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _onSelectionMenuSelected(String value) async {
    final notifier = ref.read(highlightRuleListProvider.notifier);
    switch (value) {
      case 'enable':
        await notifier.setEnabledBatch(_selected, true);
      case 'disable':
        await notifier.setEnabledBatch(_selected, false);
      case 'top':
        await notifier.move(_selected, true);
      case 'bottom':
        await notifier.move(_selected, false);
      case 'share':
        final rules = (ref.read(highlightRuleListProvider).value ?? const [])
            .where((r) => _selected.contains(r.uuid))
            .toList();
        if (rules.isEmpty) return;
        final jsonStr = encodeRulesForExport(rules);
        await SharePlus.instance.share(
          ShareParams(text: jsonStr, subject: AppI18n.t('highlight_rule')),
        );
        break;
      case 'delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(AppI18n.t('delete')),
            content: Text('${_selected.length}'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(AppI18n.t('cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(AppI18n.t('ok')),
              ),
            ],
          ),
        );
        if (ok != true) return;
        await notifier.deleteBatch(_selected);
    }
    if (!mounted) return;
    setState(() {
      _selected.clear();
      _isSelectionMode = false;
    });
  }

  /// 高亮唤起方式选择（对应上游 highlightActionTrigger 四取值）
  Future<void> _showActionTriggerDialog() async {
    final config = AppConfig.instance;
    var trigger = HighlightActionTrigger.fromValue(
      config.highlightActionTrigger,
    );
    final selected = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(AppI18n.t('highlight_action_trigger')),
          content: RadioGroup<HighlightActionTrigger>(
            groupValue: trigger,
            onChanged: (value) {
              if (value == null) return;
              setDialogState(() => trigger = value);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<HighlightActionTrigger>(
                  value: HighlightActionTrigger.click,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppI18n.t('highlight_trigger_click')),
                ),
                RadioListTile<HighlightActionTrigger>(
                  value: HighlightActionTrigger.longPress,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppI18n.t('highlight_trigger_long_press')),
                ),
                RadioListTile<HighlightActionTrigger>(
                  value: HighlightActionTrigger.doubleTap,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppI18n.t('highlight_trigger_double_tap')),
                ),
                RadioListTile<HighlightActionTrigger>(
                  value: HighlightActionTrigger.off,
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(AppI18n.t('highlight_trigger_off')),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppI18n.t('cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(AppI18n.t('confirm')),
            ),
          ],
        ),
      ),
    );
    if (selected != true || !mounted) return;
    config.highlightActionTrigger = trigger.value;
  }

  /// 分组筛选菜单
  ///
  /// 分组直接从已加载的规则里派生，不再单独查库：列表变化时分组必然同步，
  /// 也省掉一次异步查询。
  Widget _buildGroupMenu(List<HighlightRule> rules) {
    final groups = <String>{
      for (final r in rules)
        if ((r.group ?? '').trim().isNotEmpty) (r.group ?? '').trim(),
    }.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    // 图标颜色必须显式取 AppBar 的 foregroundColor：PopupMenuButton 不会
    // 自动继承 AppBar 的 actionsIconTheme，退回全局 iconTheme（深色）后
    // 会与相邻的刷新按钮不一致。这是本项目 AppBar 内菜单的通行写法
    // （参见 rss_source_activity.dart / dict_rule_activity.dart）。
    return PopupMenuButton<String>(
      icon: const Icon(Icons.filter_list),
      iconColor: Theme.of(context).appBarTheme.foregroundColor,
      tooltip: AppI18n.t('highlight_rule_group_filter'),
      onSelected: (value) {
        // 管理入口与筛选项放在同一个菜单里（对应原项目 menu_highlight_group_manage
        // 与 menu_highlight_group_filter 两个菜单项）
        if (value == _manageGroupValue) {
          unawaited(
            showDialog(
              context: context,
              builder: (_) => const HighlightGroupManageDialog(),
            ),
          );
          return;
        }
        setState(() => _groupFilter = value);
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _manageGroupValue,
          child: Text(AppI18n.t('highlight_rule_group_manage')),
        ),
        const PopupMenuItem(value: '', child: Text('全部')),
        for (final g in groups) PopupMenuItem(value: g, child: Text(g)),
      ],
    );
  }

  /// 菜单里「管理分组」的取值；与真实分组名不会冲突（分组名不可能为空？
  /// 仍用一个不可能出现的前缀，避免与用户建的分组同名）
  static const String _manageGroupValue = '__manage_group__';

  List<HighlightRule> _filter(List<HighlightRule> rules) => _groupFilter.isEmpty
      ? rules
      : rules.where((r) => (r.group ?? '').trim() == _groupFilter).toList();

  Widget _buildTile(BuildContext context, WidgetRef ref, HighlightRule rule) {
    // 色块直接显示规则的填充色：样式为空时是个透明方块（只剩边框），
    // 用户一眼能看出"这条规则没有颜色，所以不会显示高亮"。
    final fill = rule.styleObj().fill;
    return ListTile(
      title: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: Color(fill),
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(rule.displayName, overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
      subtitle: Text(
        rule.isRegex ? '/${rule.pattern}/' : rule.pattern,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      leading: _isSelectionMode
          ? Checkbox(
              value: _selected.contains(rule.uuid),
              onChanged: (checked) => setState(() {
                if (checked == true) {
                  _selected.add(rule.uuid);
                } else {
                  _selected.remove(rule.uuid);
                }
              }),
            )
          : Switch(
              value: rule.isEnabled,
              onChanged: (v) => unawaited(
                ref
                    .read(highlightRuleListProvider.notifier)
                    .setEnabled(rule, v),
              ),
            ),
      onLongPress: () => setState(() {
        _isSelectionMode = true;
        _selected.add(rule.uuid);
      }),
      onTap: _isSelectionMode
          ? () => setState(() {
              if (_selected.contains(rule.uuid)) {
                _selected.remove(rule.uuid);
              } else {
                _selected.add(rule.uuid);
              }
            })
          : null,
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

/// 拖拽选择回调：把索引变化映射回规则集合
class _HighlightDragSelectCallback extends DragSelectCallback {
  _HighlightDragSelectCallback(this.rules, this._onSelect);

  final List<HighlightRule> rules;
  final void Function(int index, bool selected) _onSelect;

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < rules.length;

  @override
  void onSelectChange(int index, bool selected) => _onSelect(index, selected);
}
