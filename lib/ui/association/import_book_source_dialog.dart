/// 导入书源对话框 - 对应原项目 ImportBookSourceDialog.kt (288行)
///
/// 功能：
/// - 显示待导入的书源列表（带复选框）
/// - 支持批量选择/取消选择
/// - 支持全选新书源/全选需更新的书源
/// - 支持查看和编辑书源 JSON（CodeDialog）
/// - 支持自定义分组（新增/替换）
/// - 支持保持选项配置（名称/分组/启用状态）
/// - 确认导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../../helpers/config/app_config.dart';
import '../../utils/color_utils.dart';
import '../book/source/edit/js_source_edit_page.dart'; // JsSourceEditPage
import '../replace/replace_rule_activity.dart'; // 替换规则管理
import 'import_book_source_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 导入书源对话框
class ImportBookSourceDialog extends ConsumerStatefulWidget {
  /// 待导入的 JSON 字符串或 URL
  final String source;

  /// 关闭时是否结束 Activity
  final bool finishOnDismiss;

  /// 重新导入本书书源的书源 URL（对应上游 reimportSourceUrl）
  ///
  /// 非空时表示从阅读页发起：确认导入后刷新阅读页书源，
  /// 下一次未缓存请求即使用更新规则（取消则保留原书源）。
  final String? reimportBookUrl;
  final String? reimportSourceUrl;

  const ImportBookSourceDialog({
    super.key,
    required this.source,
    this.finishOnDismiss = false,
    this.reimportBookUrl,
    this.reimportSourceUrl,
  });

  @override
  ConsumerState<ImportBookSourceDialog> createState() =>
      _ImportBookSourceDialogState();
}

class _ImportBookSourceDialogState
    extends ConsumerState<ImportBookSourceDialog> {
  late final ImportBookSourceViewModel notifier;

  /// 预览搜索控制器（对应上游导入预览筛选）
  final _searchController = TextEditingController();

  /// 已展开的注释（对应上游点击注释在 3 行 / 39 行之间切换）
  final Set<String> _expandedComments = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // provider 是 keepAlive 的，关闭对话框后状态不会清空——再次打开会带着
    // 上次的书源列表与「全选」状态（原项目每次都是新的 DialogFragment，
    // 不存在这个问题）。这里主动重建以对齐。
    ref.invalidate(importBookSourceViewModelProvider);
    notifier = ref.read(importBookSourceViewModelProvider.notifier);

    // JS 单文件书源内容：关闭本对话框并进入 JS 编辑页
    // （对应上游导入内容识别为 JS 源码时走 JS 导入流程）
    if (ImportBookSourceViewModel.isJsSourceContent(widget.source)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final navigator = Navigator.of(context);
        navigator.pushReplacement(
          MaterialPageRoute(
            builder: (_) => JsSourceEditPage(initialText: widget.source),
          ),
        );
      });
      return;
    }

    // 自动触发导入
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        notifier.importSource(
          widget.source,
          reimportBookUrl: widget.reimportBookUrl,
          reimportSourceUrl: widget.reimportSourceUrl,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(importBookSourceViewModelProvider);
    final screenWidth = MediaQuery.of(context).size.width;

    return Dialog(
      // 对应原项目 setLayout(MATCH_PARENT, WRAP_CONTENT)
      // 窄屏：EdgeInsets.zero 实现宽度铺满（MATCH_PARENT）
      // 宽屏： symmetric 边距实现悬浮效果，不占全屏幕
      insetPadding: screenWidth > 600
          ? const EdgeInsets.symmetric(horizontal: 40, vertical: 24)
          : EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          // 对应原项目 WRAP_CONTENT：高度包裹内容，但限制最大高度避免列表过长
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Toolbar
              _buildToolbar(state),

              // 预览搜索框（对应上游导入预览按名称/地址/分组/注释筛选）
              _buildSearchBar(state),

              // 分隔线
              const Divider(height: 1),

              // 内容区域
              Flexible(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state.error != null
                    ? _buildErrorView(state.error!)
                    : state.sources.isEmpty
                    ? EmptyView(text: 'format_error'.getString(context))
                    : state.visibleSources.isEmpty
                    ? EmptyView(
                        text: 'settings_search_empty'.getString(context),
                      )
                    : _buildSourceList(state),
              ),

              // 分隔线
              const Divider(height: 1),

              // 底部操作栏
              _buildFooter(state),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建预览搜索框（对应上游导入预览筛选）
  Widget _buildSearchBar(ImportBookSourceState state) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'search'.getString(context),
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixText: state.searchKey.trim().isEmpty
              ? null
              : '(${state.visibleSources.length}/${state.sources.length})',
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onChanged: (value) => notifier.setSearchKey(value),
      ),
    );
  }

  /// 构建 Toolbar
  Widget _buildToolbar(ImportBookSourceState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).primaryColor,
      child: Row(
        children: [
          // 标题
          Expanded(
            child: Text(
              'import_book_source'.getString(context),
              style: TextStyle(
                color: Theme.of(context).appBarTheme.foregroundColor,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),

          // 菜单按钮
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: Theme.of(context).appBarTheme.foregroundColor,
            ),
            onSelected: (value) => _handleMenuSelect(value),
            itemBuilder: (context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'new_group',
                child: Text(
                  notifier.groupName?.isNotEmpty == true
                      ? (notifier.isAddGroup
                            ? '+${notifier.groupName}'
                            : notifier.groupName!)
                      : 'custom_group'.getString(context),
                ),
              ),
              PopupMenuItem<String>(
                value: 'show_comment',
                child: Row(
                  children: [
                    AppConfig.instance.importShowComment
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('show_source_comment'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'select_new',
                child: Text('select_all_new_source'.getString(context)),
              ),
              PopupMenuItem<String>(
                value: 'select_update',
                child: Text('select_all_need_update'.getString(context)),
              ),
              PopupMenuItem<String>(
                value: 'keep_name',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepName
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_original_name_book'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'keep_group',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepGroup
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_original_group'.getString(context)),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'keep_enable',
                child: Row(
                  children: [
                    AppConfig.instance.importKeepEnable
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('keep_enable_state'.getString(context)),
                  ],
                ),
              ),
              // 记住上次分组（对应上游默认关闭的"记住上次分组"）
              PopupMenuItem<String>(
                value: 'remember_group',
                child: Row(
                  children: [
                    AppConfig.instance.importRememberGroup
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('remember_last_group'.getString(context)),
                  ],
                ),
              ),
              // 使用源替换（对应原项目 ImportBookSourceViewModel
              // setUseSourceReplacement：导入时对书源 JSON 应用替换规则，
              // 只作用于「作用域含书源」且启用、作用域匹配的规则）
              PopupMenuItem<String>(
                value: 'use_source_replacement',
                child: Row(
                  children: [
                    state.useSourceReplacement
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    Text('replace_source_on_import'.getString(context)),
                  ],
                ),
              ),
              // 起效的替换（对应上游 menu_effective_replaces）
              PopupMenuItem<String>(
                value: 'effective_replaces',
                child: Text('effective_replaces'.getString(context)),
              ),
              // 手动替换（对应上游 menu_manual_replace_rule，自动替换关闭时可用）
              if (!state.useSourceReplacement)
                PopupMenuItem<String>(
                  value: 'manual_replace',
                  child: Text('manual_replace_rule'.getString(context)),
                ),
              // 替换规则管理（对应上游 menu_replace_rule）
              PopupMenuItem<String>(
                value: 'replace_rule_manage',
                child: Text('menu_replace_rule'.getString(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 处理菜单选择
  void _handleMenuSelect(String value) {
    switch (value) {
      case 'new_group':
        unawaited(_showCustomGroupDialog());
        break;
      case 'select_new':
        notifier.toggleSelectAllNew();
        break;
      case 'select_update':
        notifier.toggleSelectAllUpdate();
        break;
      case 'show_comment':
        // 显示源注释（对应上游 menu_show_comment，默认关闭）
        AppConfig.instance.importShowComment =
            !AppConfig.instance.importShowComment;
        setState(() {});
        break;
      case 'keep_name':
        AppConfig.instance.importKeepName = !AppConfig.instance.importKeepName;
        break;
      case 'keep_group':
        AppConfig.instance.importKeepGroup =
            !AppConfig.instance.importKeepGroup;
        break;
      case 'keep_enable':
        AppConfig.instance.importKeepEnable =
            !AppConfig.instance.importKeepEnable;
        break;
      case 'remember_group':
        // 记住上次分组（对应上游默认关闭；关闭时清空上次自定义分组）
        AppConfig.instance.importRememberGroup =
            !AppConfig.instance.importRememberGroup;
        if (!AppConfig.instance.importRememberGroup) {
          AppConfig.instance.importLastGroup = '';
          AppConfig.instance.importLastGroupAdd = false;
          notifier.restoreLastGroup();
        }
        setState(() {});
        break;
      case 'use_source_replacement':
        // 切换「使用源替换」：重新准备候选（应用规则、算差异、记录错误）
        final current = ref.read(importBookSourceViewModelProvider);
        unawaited(
          notifier.setUseSourceReplacement(!current.useSourceReplacement),
        );
        setState(() {});
        break;
      // 起效的替换：聚合所有候选项实际应用的规则 id（对应上游 EffectiveReplacesDialog）
      case 'effective_replaces':
        _showEffectiveReplaces();
        break;
      // 手动替换：自动替换关闭时，给选中的源单独挑规则（上游同语义）
      case 'manual_replace':
        _showManualReplacePicker();
        break;
      // 替换规则管理（对应上游跳转 ReplaceRuleActivity）
      case 'replace_rule_manage':
        unawaited(
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
          ),
        );
        break;
    }
  }

  /// 起效的替换规则（对应上游 EffectiveReplacesDialog）
  void _showEffectiveReplaces() {
    final sources = ref.read(importBookSourceViewModelProvider).sources;
    final ids = <int>{};
    for (final item in sources) {
      ids.addAll(item.candidate.effectiveRuleIds);
    }
    final sorted = ids.toList()..sort();
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('effective_replaces'.getString(ctx)),
        content: SizedBox(
          width: double.maxFinite,
          child: sorted.isEmpty
              ? Text('no_data'.getString(ctx))
              : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final id in sorted)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text('#$id'),
                        ),
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('close'.getString(ctx)),
          ),
        ],
      ),
    );
  }

  /// 手动替换：给当前选中的第一个源挑规则
  void _showManualReplacePicker() {
    final sources = ref.read(importBookSourceViewModelProvider).sources;
    final index = sources.indexWhere((item) => item.isSelected);
    if (index < 0 || !mounted) return;
    unawaited(_showRulePicker(sources[index], index));
  }

  /// 显示自定义分组对话框
  Future<void> _showCustomGroupDialog() async {
    // 获取所有现有分组
    final allGroups = await appDb.bookSourceDao.allGroups();
    final groups = allGroups.whereType<String>().toList();

    // 检查 widget 是否仍然挂载
    if (!mounted) return;

    String? selectedGroup;
    bool isAddGroup = notifier.isAddGroup;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('custom_source_group'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 分组名称输入框（带自动完成）
            Autocomplete<String>(
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return groups;
                }
                return groups.where((String option) {
                  return option.toLowerCase().contains(
                    textEditingValue.text.toLowerCase(),
                  );
                });
              },
              onSelected: (String selection) {
                selectedGroup = selection;
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: InputDecoration(
                        labelText: 'group_name'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                    );
                  },
            ),
            const SizedBox(height: 16),

            // 添加到现有分组开关
            SwitchListTile(
              title: Text('add_to_existing_group'.getString(context)),
              value: isAddGroup,
              onChanged: (value) {
                setState(() {
                  isAddGroup = value;
                });
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(
                context,
              ).pop({'group': selectedGroup ?? '', 'isAddGroup': isAddGroup});
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );

    if (result != null && result['group'] != null) {
      final group = result['group'] as String;
      isAddGroup = result['isAddGroup'] as bool;

      setState(() {
        notifier.groupName = group.isEmpty ? null : group;
        notifier.isAddGroup = isAddGroup;
        // 记住上次分组（对应上游开启时随设置保存）
        notifier.saveLastGroup();
      });
    }
  }

  /// 构建错误视图
  Widget _buildErrorView(String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error, color: Colors.red, size: 48),
          const SizedBox(height: 16),
          Text(error, textAlign: TextAlign.center),
        ],
      ),
    );
  }

  /// 构建书源列表（按搜索关键字过滤，选择状态保留）
  Widget _buildSourceList(ImportBookSourceState state) {
    final visible = state.visibleSources;
    return ListView.builder(
      itemCount: visible.length,
      itemBuilder: (context, index) {
        final item = visible[index];
        return _buildSourceItem(item, state.sources.indexOf(item));
      },
    );
  }

  /// 书源项副标题：URL +（可选）源注释
  ///
  /// 对应上游：勾选「显示源注释」且注释非空时展示，点一下在 3 行 / 39 行之间
  /// 切换（`showComment.maxLines` 的两种取值）。
  Widget _buildSourceSubtitle(BookSourceAdapter item) {
    final comment = item.source.bookSourceComment;
    final showComment =
        AppConfig.instance.importShowComment &&
        comment != null &&
        comment.trim().isNotEmpty;
    if (!showComment) {
      return Text(item.source.bookSourceUrl);
    }
    final expanded = _expandedComments.contains(item.source.bookSourceUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.source.bookSourceUrl),
        GestureDetector(
          onTap: () {
            setState(() {
              if (expanded) {
                _expandedComments.remove(item.source.bookSourceUrl);
              } else {
                _expandedComments.add(item.source.bookSourceUrl);
              }
            });
          },
          child: Text(
            comment.trim(),
            maxLines: expanded ? 39 : 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  /// 构建书源项
  Widget _buildSourceItem(BookSourceAdapter item, int index) {
    return ListTile(
      leading: Checkbox(
        value: item.isSelected,
        onChanged: (value) {
          if (value != null) {
            notifier.toggleSelect(index);
          }
        },
      ),
      title: Text(
        item.source.bookSourceName,
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      subtitle: _buildSourceSubtitle(item),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 状态标签
          () {
            final chipColor = item.isNew
                ? Colors.green
                : item.isUpdate
                ? Colors.blue
                : Colors.grey;
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: chipColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                item.isNew
                    ? 'status_new'.getString(context)
                    : item.isUpdate
                    ? 'status_update'.getString(context)
                    : 'status_existing'.getString(context),
                // 按标签底色选前景，grey+白字对比度不足
                style: TextStyle(
                  color: ColorUtils.getContrastColor(chipColor),
                  fontSize: 12,
                ),
              ),
            );
          }(),
          const SizedBox(width: 8),

          // 替换状态：已应用规则 / 替换失败（点击看明细）
          if (ref
                  .read(importBookSourceViewModelProvider)
                  .useSourceReplacement &&
              (item.effectiveRuleIds.isNotEmpty ||
                  item.replacementError != null)) ...[
            IconButton(
              icon: Icon(
                item.replacementError != null
                    ? Icons.error_outline
                    : Icons.auto_fix_high,
                size: 20,
                color: item.replacementError != null
                    ? Theme.of(context).colorScheme.error
                    : Colors.teal,
              ),
              onPressed: () => _showReplacementDialog(item, index),
              tooltip: '替换详情',
            ),
            const SizedBox(width: 4),
          ],

          // 编辑按钮
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            onPressed: () => _showCodeDialog(item.source, index),
            tooltip: 'edit'.getString(context),
          ),
        ],
      ),
      onTap: () {
        notifier.toggleSelect(index);
      },
    );
  }

  /// 显示替换明细：原始 JSON / 替换后 JSON / 生效规则 / 错误
  ///
  /// 对应原项目 `originalSourceJson` / `replacedSourceJson` /
  /// `sourceReplacementError` 三个预览接口。
  void _showReplacementDialog(BookSourceAdapter item, int index) {
    final error = item.replacementError;
    var showReplaced = true;

    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(item.source.bookSourceName, maxLines: 2),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '替换失败：$error',
                        style: TextStyle(
                          color: Theme.of(ctx).colorScheme.error,
                        ),
                      ),
                    ),
                  Text(
                    item.effectiveRuleIds.isEmpty
                        ? '没有规则产生改动'
                        : '已应用 ${item.effectiveRuleIds.length} 条替换规则',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('原始'),
                        selected: !showReplaced,
                        onSelected: (_) => setDialogState(() {
                          showReplaced = false;
                        }),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('替换后'),
                        selected: showReplaced,
                        onSelected: (_) => setDialogState(() {
                          showReplaced = true;
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(ctx).colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          showReplaced
                              ? (item.replacedJson ?? item.originalJson)
                              : item.originalJson,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  // 对齐上游：规则选择弹窗叠在替换详情上，选择后回到详情。
                  unawaited(_showRulePicker(item, index));
                },
                child: const Text('选择规则'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('close'.getString(context)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 手动选择某个源要应用的替换规则
  ///
  /// 对应原项目 `ManualReplaceRulesDialog`（sourceReplacement 模式）：
  /// 候选为「启用 + 作用域含书源」的规则，确定后按选中集合重建该源候选。
  Future<void> _showRulePicker(BookSourceAdapter item, int index) async {
    final allRules = (await appDb.replaceRuleDao.allEnabled)
        .where((r) => r.scopeSource)
        .toList();
    if (!mounted) return;

    final picked = notifier.selectedManualRuleIds(index).toSet();

    final result = await showDialog<Set<int>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(item.source.bookSourceName, maxLines: 1),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: allRules.isEmpty
                ? const Center(
                    child: Text(
                      '没有可用的书源替换规则\n'
                      '（需要在替换规则里勾选「作用域：书源」并启用）',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: allRules.length,
                    itemBuilder: (_, i) {
                      final rule = allRules[i];
                      return CheckboxListTile(
                        dense: true,
                        value: picked.contains(rule.id),
                        title: Text(
                          rule.name.isEmpty ? rule.pattern : rule.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          rule.pattern,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onChanged: (v) {
                          setLocal(() {
                            if (v == true) {
                              picked.add(rule.id);
                            } else {
                              picked.remove(rule.id);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, picked),
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );

    if (result != null) {
      // 空集合 = 取消手动，回到自动模式（对应原项目 refreshSourceReplacements）
      await notifier.refreshSourceReplacements(
        index: index,
        ids: result.toList(),
      );
      if (mounted) setState(() {});
    }
  }

  /// 显示代码编辑对话框
  Future<void> _showCodeDialog(BookSource source, int index) async {
    // 创建 TextEditingController
    final controller = CodeHighlightController(
      text: const JsonEncoder.withIndent('  ').convert(source.toJson()),
      applyJsonPattern: true,
    );

    try {
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(I18nFmt.editBookSourceNameFormat(source.bookSourceName)),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: TextField(
              controller: controller,
              maxLines: null,
              expands: true,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: 'json_format_hint'.getString(context),
                suffixIcon: CodeFullscreenButton(
                  controller: controller,
                  title: source.bookSourceName,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                // 返回编辑后的 JSON 字符串
                Navigator.of(context).pop(controller.text);
              },
              child: Text('action_save'.getString(context)),
            ),
          ],
        ),
      );

      if (result != null && mounted) {
        try {
          // 解析 JSON 字符串
          final Map<String, dynamic> jsonMap = json.decode(result);
          final newSource = BookSource.fromJson(jsonMap);

          // 更新 Notifier 中的书源列表
          notifier.updateSource(index, newSource);

          // 刷新 UI
          setState(() {});
        } catch (e) {
          if (mounted) {
            AppToast.showMessage(I18nFmt.jsonParseFailedFormat(e));
          }
        }
      }
    } finally {
      controller.dispose();
    }
  }

  /// 构建底部操作栏
  Widget _buildFooter(ImportBookSourceState state) {
    final selectAll = state.isSelectAll;
    final selectCount = state.selectCount;
    final totalCount = state.sources.length;

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          // 左侧：全选/取消全选
          Expanded(
            child: TextButton(
              onPressed: () => notifier.toggleSelectAll(),
              child: Text(
                selectAll
                    ? I18nFmt.unselectAllFormat(selectCount, totalCount)
                    : I18nFmt.selectAllFormat(selectCount, totalCount),
              ),
            ),
          ),

          // 右侧：取消和确定按钮
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: state.sources.isEmpty || state.isLoading
                ? null
                : () => _confirmImport(),
            child: Text('import_str'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 确认导入
  Future<void> _confirmImport() async {
    // 显示加载对话框
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      ),
    );

    try {
      await notifier.importSelected();

      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框

        // 显示成功提示
        final successCount = ref
            .read(importBookSourceViewModelProvider)
            .successCount;
        AppToast.showMessage(I18nFmt.importSuccessCountFormat(successCount));

        // 关闭对话框
        Navigator.of(context).pop();

        // 如果需要，结束 Activity（对应原项目 Line 64-66）
        // 在 Flutter 中，这意味着关闭承载 Dialog 的父页面
        if (widget.finishOnDismiss && mounted) {
          // 再关闭父页面（FileAssociationScreen 或 OnLineImportScreen）
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // 关闭加载对话框
        AppToast.showMessage(I18nFmt.importFailedFormat(e));
      }
    }
  }
}
