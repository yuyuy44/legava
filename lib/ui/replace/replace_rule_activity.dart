/// 替换规则管理页面 - 对应原 Android 项目的 ReplaceRuleActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_drop/file_selector.dart' as fd;
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/helpers/book/content_processor.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/config/replace_preview_config.dart';
import 'package:legava/helpers/storage/export_file.dart';
import 'package:legava/ui/association/import_replace_rule_dialog.dart';
import 'package:legava/ui/qrcode/qrcode_result.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';
import 'package:legava/ui/widget/dialog/import_url_dialog.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'group_manage_dialog.dart';
import 'replace_rule_adapter.dart';
import 'replace_rule_view_model.dart';
import 'edit/replace_edit_activity.dart';

import 'package:legava/utils/app_toast.dart';

/// 替换规则管理页面
class ReplaceRuleActivity extends ConsumerStatefulWidget {
  const ReplaceRuleActivity({super.key});

  @override
  ConsumerState<ReplaceRuleActivity> createState() =>
      _ReplaceRuleActivityState();
}

class _ReplaceRuleActivityState extends ConsumerState<ReplaceRuleActivity>
    implements ReplaceRuleAdapterCallback {
  final Set<ReplaceRule> _selected = {};
  String _searchKeyword = '';
  bool _isSelectionMode = false;
  List<String> _groups = []; // 分组列表（对应原项目 groups）
  StreamSubscription<List<String>>?
  _groupsSubscription; // 分组数据流订阅（对应原项目 observeGroupData）
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(replaceRuleViewModelProvider.notifier).loadRules();
      _listenGroupsStream();
    });
  }

  @override
  void dispose() {
    unawaited(_groupsSubscription?.cancel());
    _searchController.dispose();
    // 对应原项目 onDestroy Line 314-317: ContentProcessor.upReplaceRules()
    // 原项目调用伴生对象的静态方法更新所有处理器的替换规则
    unawaited(ContentProcessor.updateAllReplaceRules());
    super.dispose();
  }

  /// 实时监听分组数据变化（对应原项目 observeGroupData）
  void _listenGroupsStream() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = ref
        .read(replaceRuleViewModelProvider.notifier)
        .flowGroups()
        .listen((groups) {
          if (mounted) {
            setState(() {
              _groups = groups;
            });
          }
        });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(replaceRuleViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        // 搜索框内嵌在 TitleBar（对应原项目 TitleBar + SearchView）
        title: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            // 对应原项目 R.string.replace_purify_search = "替换净化-搜索"
            hintText: 'replace_purify_search'.getString(context),
            border: InputBorder.none,
            hintStyle: TextStyle(
              color: Theme.of(context).appBarTheme.foregroundColor
                  ?.withValues(alpha: 0.7),
            ),
          ),
          // 保留 fallback：自定义主题没设 foregroundColor 时仍可读
          style: TextStyle(
            color:
                Theme.of(context).appBarTheme.foregroundColor ??
                Theme.of(context).colorScheme.onSurface,
          ),
          onChanged: (value) {
            // 实时搜索（对应原项目 onQueryTextChange）
            _searchKeyword = value.trim();
            if (_searchKeyword.isEmpty) {
              ref.read(replaceRuleViewModelProvider.notifier).loadRules();
            } else if (_searchKeyword == 'enabled'.getString(context)) {
              // 对应原项目搜索关键字"已启用"过滤
              ref
                  .read(replaceRuleViewModelProvider.notifier)
                  .loadEnabledRules();
            } else if (_searchKeyword == 'disabled'.getString(context)) {
              // 对应原项目搜索关键字"已禁用"过滤
              ref
                  .read(replaceRuleViewModelProvider.notifier)
                  .loadDisabledRules();
            } else if (_searchKeyword == 'no_group'.getString(context)) {
              ref
                  .read(replaceRuleViewModelProvider.notifier)
                  .loadNoGroupRules();
            } else if (_searchKeyword.startsWith('group:')) {
              final group = _searchKeyword.substring(6);
              ref
                  .read(replaceRuleViewModelProvider.notifier)
                  .searchByGroup(group);
            } else {
              ref
                  .read(replaceRuleViewModelProvider.notifier)
                  .searchRules(_searchKeyword);
            }
          },
        ),
        actions: [
          // 清除搜索按钮
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                _searchKeyword = '';
                ref.read(replaceRuleViewModelProvider.notifier).loadRules();
              },
            ),
          // 分组过滤菜单（对应原项目 menu_group，showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: 'group_filter'.getString(context),
            onSelected: _onGroupSelected,
            itemBuilder: (context) => [
              // 分组管理（对应原项目 menu_group_manage）
              PopupMenuItem(
                value: 'group_manage',
                child: Row(
                  children: [
                    Icon(
                      Icons.settings,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('group_manage'.getString(context)),
                  ],
                ),
              ),
              // 无分组（对应原项目 menu_group_null，R.string.no_group = "未分组"）
              PopupMenuItem(
                value: 'group_null',
                child: Row(
                  children: [
                    Icon(
                      Icons.folder_off,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('no_group'.getString(context)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              // 动态分组列表（对应原项目 replace_group）
              ..._groups.map(
                (group) => PopupMenuItem(
                  value: 'group:$group',
                  child: Row(
                    children: [
                      Icon(
                        Icons.folder,
                        color: ColorUtils.popupMenuForeground(
                          Theme.of(context),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(group),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // 更多菜单（对应原项目 replace_rule.xml）
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              // 添加替换规则（对应原项目 menu_add_replace_rule，R.string.add_replace_rule = "新建替换"）
              PopupMenuItem(
                value: 'add',
                child: Text('add_replace_rule'.getString(context)),
              ),
              // 本地导入在前，网络导入在后（对应原项目菜单顺序 menu_import_local -> menu_import_onLine）
              PopupMenuItem(
                value: 'import_local',
                child: Text('import_local'.getString(context)),
              ), // menu_import_local
              PopupMenuItem(
                value: 'import_online',
                child: Text('import_on_line'.getString(context)),
              ), // menu_import_onLine
              PopupMenuItem(
                value: 'import_qr',
                child: Text('import_by_qr_code'.getString(context)),
              ), // menu_import_qr
              PopupMenuItem(
                value: 'help',
                child: Text('help'.getString(context)),
              ), // menu_help
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 选择操作栏
          if (_isSelectionMode) _buildSelectActionBar(),

          // 规则列表
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : ReplaceRuleAdapter(
                    rules: state.rules,
                    callback: this,
                    selected: _selected,
                  ),
          ),
        ],
      ),
      // 原项目无 FAB，添加规则通过菜单项实现
    );
  }

  /// 构建选择操作栏（对应原项目 SelectActionBar + replace_rule_sel.xml）
  Widget _buildSelectActionBar() {
    return Container(
      padding: const EdgeInsets.all(8),
      color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.1),
      child: Row(
        children: [
          Text(
            I18nFmt.selectedCountTotal(
              _selected.length,
              ref.read(replaceRuleViewModelProvider).rules.length,
            ),
          ),
          const Spacer(),
          IconButton(icon: const Icon(Icons.select_all), onPressed: _selectAll),
          IconButton(
            icon: const Icon(Icons.deselect),
            onPressed: _revertSelection,
          ),
          // 更多选择操作菜单（对应原项目 replace_rule_sel.xml）
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'select_action'.getString(context),
            onSelected: _onSelectionMenuSelected,
            itemBuilder: (context) => [
              // 启用选中（对应原项目 menu_enable_selection）
              PopupMenuItem(
                value: 'enable_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('enable_selected'.getString(context)),
                  ],
                ),
              ),
              // 禁用选中（对应原项目 menu_disable_selection）
              PopupMenuItem(
                value: 'disable_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.block,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('disable_selected'.getString(context)),
                  ],
                ),
              ),
              // 加入分组（对应原项目 menu_add_group）
              PopupMenuItem(
                value: 'add_group',
                child: Row(
                  children: [
                    Icon(
                      Icons.drive_file_move_outline,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('add_group'.getString(context)),
                  ],
                ),
              ),
              // 移出分组（对应原项目 menu_remove_group）
              PopupMenuItem(
                value: 'remove_group',
                child: Row(
                  children: [
                    Icon(
                      Icons.folder_off_outlined,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('remove_group'.getString(context)),
                  ],
                ),
              ),
              // 置顶选中（对应原项目 menu_top_sel）
              PopupMenuItem(
                value: 'top_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.vertical_align_top,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('top_selected'.getString(context)),
                  ],
                ),
              ),
              // 置底选中（对应原项目 menu_bottom_sel）
              PopupMenuItem(
                value: 'bottom_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.vertical_align_bottom,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('bottom_selected'.getString(context)),
                  ],
                ),
              ),
              // 分享选中（对应原项目 menu_share_source）
              PopupMenuItem(
                value: 'share_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.share,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('share_selected'.getString(context)),
                  ],
                ),
              ),
              // 导出选中（对应原项目 menu_export_selection）
              PopupMenuItem(
                value: 'export_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.file_upload,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('export_selected'.getString(context)),
                  ],
                ),
              ),
              // 删除选中（对应原项目 menu_del_selection）
              PopupMenuItem(
                value: 'del_selection',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete,
                      color: ColorUtils.popupMenuForeground(Theme.of(context)),
                    ),
                    const SizedBox(width: 8),
                    Text('delete_selected'.getString(context)),
                  ],
                ),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _deleteSelection(),
          ),
        ],
      ),
    );
  }

  /// 添加规则
  Future<void> _addRule() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const ReplaceEditActivity()),
    );

    if (result == true && mounted) {
      ref.read(replaceRuleViewModelProvider.notifier).loadRules();
    }
  }

  /// 菜单选择处理（对应原项目 ReplaceRuleActivity.onCompatOptionsItemSelected Line 221-245）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'add':
        // 添加替换规则（对应原项目 menu_add_replace_rule）
        await _addRule();
        break;

      case 'import_online':
        // 在线导入（对应原项目 Line 228, 273-303）
        await _showImportOnlineDialog();
        break;

      case 'import_local':
        // 本地导入（对应原项目 Line 229-232）
        await _importLocalFile();
        break;

      case 'import_qr':
        // 二维码导入（对应原项目 Line 234）
        final result = await QrCodeResult.launch(context);
        if (!mounted) return;

        if (result != null && result.isNotEmpty) {
          unawaited(
            showDialog(
              context: context,
              builder: (context) => ImportReplaceRuleDialog(source: result),
            ),
          );
        }
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 235）
        await _showHelp('replaceRuleHelp');
        break;
    }
  }

  /// 分组菜单选择处理（对应原项目 ReplaceRuleActivity.onCompatOptionsItemSelected Line 236-242）
  Future<void> _onGroupSelected(String value) async {
    switch (value) {
      case 'group_manage':
        await _showGroupManageDialog();
        // 分组数据已通过 flowGroups 实时监听，无需手动刷新
        break;

      case 'group_null':
        // 未分组（对应原项目 searchView.setQuery(getString(R.string.no_group), true)）
        _searchController.text = 'no_group'.getString(context);
        ref.read(replaceRuleViewModelProvider.notifier).loadNoGroupRules();
        break;

      default:
        // 动态分组项（对应原项目 else if (item.groupId == R.id.replace_group)）
        if (value.startsWith('group:')) {
          final group = value.substring(6);
          _searchController.text = 'group:$group';
          ref.read(replaceRuleViewModelProvider.notifier).searchByGroup(group);
        }
        break;
    }
  }

  /// 选择操作菜单选择处理（对应原项目 ReplaceRuleActivity.onMenuItemClick Line 247-263）
  Future<void> _onSelectionMenuSelected(String value) async {
    if (_selected.isEmpty) return;

    switch (value) {
      // 启用选中（对应原项目 Line 249）
      case 'enable_selection':
        await ref
            .read(replaceRuleViewModelProvider.notifier)
            .enableSelection(_selected.toList());
        setState(() {
          _selected.clear();
          _isSelectionMode = false;
        });
        break;

      // 禁用选中（对应原项目 Line 250）
      case 'disable_selection':
        await ref
            .read(replaceRuleViewModelProvider.notifier)
            .disableSelection(_selected.toList());
        setState(() {
          _selected.clear();
          _isSelectionMode = false;
        });
        break;

      // 加入分组（对应原项目 menu_add_group → selectionAddToGroups）
      case 'add_group':
        final addGroupValue = await _showGroupInputDialog(add: true);
        if (addGroupValue != null && addGroupValue.isNotEmpty) {
          await ref
              .read(replaceRuleViewModelProvider.notifier)
              .addToGroups(_selected.toList(), addGroupValue);
          setState(() {
            _selected.clear();
            _isSelectionMode = false;
          });
        }
        break;

      // 移出分组（对应原项目 menu_remove_group → selectionRemoveFromGroups）
      case 'remove_group':
        final removeGroupValue = await _showGroupInputDialog(add: false);
        if (removeGroupValue != null && removeGroupValue.isNotEmpty) {
          await ref
              .read(replaceRuleViewModelProvider.notifier)
              .removeFromGroups(_selected.toList(), removeGroupValue);
          setState(() {
            _selected.clear();
            _isSelectionMode = false;
          });
        }
        break;

      // 置顶选中（对应原项目 Line 251）
      case 'top_selection':
        await ref
            .read(replaceRuleViewModelProvider.notifier)
            .topSelect(_selected.toList());
        setState(() {
          _selected.clear();
          _isSelectionMode = false;
        });
        break;

      // 置底选中（对应原项目 Line 252）
      case 'bottom_selection':
        await ref
            .read(replaceRuleViewModelProvider.notifier)
            .bottomSelect(_selected.toList());
        setState(() {
          _selected.clear();
          _isSelectionMode = false;
        });
        break;

      // 分享选中（对应原项目 menu_share_source）
      case 'share_selection':
        await _shareSelection();
        break;

      // 导出选中（对应原项目 Line 253-260）
      case 'export_selection':
        await _exportSelection();
        break;

      // 删除选中（对应原项目 menu_del_selection Line 227）
      case 'del_selection':
        await _deleteSelection();
        break;
    }
  }

  /// 输入/选择分组
  ///
  /// 对应原项目 `selectionAddToGroups` / `selectionRemoveFromGroups` 里的
  /// `alert { DialogEditText(editView.setFilterValues(groups)) }`：
  /// 输入框 + 现有分组候选（原项目是输入框下拉，这里用 chip 平铺，
  /// 触屏上更好点）。
  Future<String?> _showGroupInputDialog({required bool add}) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((add ? 'add_group' : 'remove_group').getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'group_name'.getString(context),
              ),
            ),
            if (_groups.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'group'.getString(context),
                style: Theme.of(ctx).textTheme.labelSmall,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: _groups
                    .map(
                      (g) => ActionChip(
                        label: Text(g),
                        onPressed: () => controller.text = g,
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text('ok'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示分组管理对话框
  Future<void> _showGroupManageDialog() async {
    await showDialog(
      context: context,
      builder: (context) => const GroupManageDialog(),
    );
  }

  /// 显示网络导入对话框（对应原项目 ReplaceRuleActivity.showImportDialog Line 273-303）
  ///
  /// 原项目: alert(titleResource = R.string.import_on_line) { ... }
  Future<void> _showImportOnlineDialog() async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_on_line'),
        hintText: AppI18n.t('input_url'),
        cacheKey: 'replaceRuleRecordKey',
      ),
    );

    if (!mounted) return;

    if (url != null && url.isNotEmpty) {
      // 显示导入对话框
      unawaited(
        showDialog(
          context: context,
          builder: (context) => ImportReplaceRuleDialog(source: url),
        ),
      );
    }
  }

  /// 本地导入文件（对应原项目 ReplaceRuleActivity.importDoc Line 86-90）
  Future<void> _importLocalFile() async {
    // 定义允许的文件类型（对应原项目 allowExtensions = arrayOf("txt", "json")）
    final fd.XTypeGroup typeGroup = fd.XTypeGroup(
      label: 'replace_rule_file'.getString(context),
      extensions: ['txt', 'json'],
    );

    try {
      // 打开文件选择器
      final file = await fd.openFile(acceptedTypeGroups: [typeGroup]);

      if (!mounted) return;

      if (file != null) {
        // 获取文件路径并显示导入对话框
        final uri = file.path;
        unawaited(
          showDialog(
            context: context,
            builder: (context) => ImportReplaceRuleDialog(source: uri),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.fileSelectFailedArg(e));
    }
  }

  /// 显示帮助对话框（对应原项目 AppCompatActivity.showHelp Line 251-254）
  Future<void> _showHelp(String fileName) async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 assets.open("web/help/md/${fileName}.md")）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/$fileName.md',
      );

      if (!mounted) return;

      // 显示文本对话框（对应原项目 showDialogFragment(TextDialog(getString(R.string.help), mdText, TextDialog.Mode.MD))）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: 'help'.getString(context),
            content: mdText,
            mode: TextDialogMode.md,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.loadHelpFailed(e));
    }
  }

  /// 全选
  void _selectAll() {
    setState(() {
      _selected.clear();
      _selected.addAll(ref.read(replaceRuleViewModelProvider).rules);
      _isSelectionMode = true;
    });
  }

  /// 反选
  void _revertSelection() {
    setState(() {
      final allRules = ref.read(replaceRuleViewModelProvider).rules;
      for (final rule in allRules) {
        if (_selected.contains(rule)) {
          _selected.remove(rule);
        } else {
          _selected.add(rule);
        }
      }
      _isSelectionMode = _selected.isNotEmpty;
    });
  }

  /// 删除选中（对应原项目 onClickSelectBarMainAction Line 163-168）
  ///
  /// 原项目: alert(titleResource = R.string.draw, messageResource = R.string.sure_del) { yesButton {...}; noButton() }
  Future<void> _deleteSelection() async {
    if (_selected.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('draw')),
        content: Text(AppI18n.t('del_msg')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppI18n.t('no')),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(AppI18n.t('yes')),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(replaceRuleViewModelProvider.notifier)
          .delSelection(_selected.toList());
      setState(() {
        _selected.clear();
        _isSelectionMode = false;
      });
    }
  }

  /// 分享选中规则为 JSON 文本（对应上游 ReplaceRuleActivity.shareRules）
  Future<void> _shareSelection() async {
    if (_selected.isEmpty) return;
    try {
      final withSamples = await ReplacePreviewConfig.withSamples(_selected);
      final jsonStr = const JsonEncoder.withIndent('  ')
          .convert(withSamples.map((r) => r.toJson()).toList());
      await SharePlus.instance.share(
        ShareParams(text: jsonStr, subject: AppI18n.t('replace_rule')),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.exportFailedArg(e));
    }
  }

  /// 导出选中规则为 JSON（对应原项目 ReplaceRuleActivity.onMenuItemClick Line 253-260）
  Future<void> _exportSelection() async {
    if (_selected.isEmpty) return;

    try {
      // 生成 JSON 数据，附上预览示例（示例存 prefs，需异步读取）
      final withSamples = await ReplacePreviewConfig.withSamples(_selected);
      final jsonList = withSamples.map((rule) => rule.toJson()).toList();
      final jsonStr = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 桌面选保存位置；移动端写入导出目录（对应原项目 exportResult.launch）
      const fileName = 'exportReplaceRule.json';
      final savedPath = await saveExportText(
        content: jsonStr,
        suggestedName: fileName,
        acceptedTypeGroups: const [
          fd.XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (savedPath == null) return;

      // 复制路径到剪贴板（对应原项目 sendToClip(uri.toString())）
      await Clipboard.setData(ClipboardData(text: savedPath));

      if (!mounted) return;

      AppToast.showMessage(I18nFmt.exportSuccessPathCopiedArg(savedPath));
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.exportFailedArg(e));
    }
  }

  // ========== ReplaceRuleAdapterCallback 实现 ==========

  @override
  void update(ReplaceRule rule) {
    unawaited(ref.read(replaceRuleViewModelProvider.notifier).update(rule));
  }

  @override
  Future<void> delete(ReplaceRule rule) async {
    // 对应原项目 delete(rule) Line 331-340:
    //   alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + rule.name); noButton(); yesButton { viewModel.delete(rule) } }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text(I18nFmt.confirmDeleteWithName(rule.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      unawaited(ref.read(replaceRuleViewModelProvider.notifier).delete(rule));
    }
  }

  @override
  Future<void> edit(ReplaceRule rule) async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => ReplaceEditActivity(id: rule.id)),
    );

    if (result == true && mounted) {
      ref.read(replaceRuleViewModelProvider.notifier).loadRules();
    }
  }

  @override
  void toTop(ReplaceRule rule) {
    unawaited(ref.read(replaceRuleViewModelProvider.notifier).toTop(rule));
  }

  @override
  void toBottom(ReplaceRule rule) {
    unawaited(ref.read(replaceRuleViewModelProvider.notifier).toBottom(rule));
  }

  @override
  void upOrder() {
    unawaited(ref.read(replaceRuleViewModelProvider.notifier).upOrder());
  }

  @override
  void reorder(int oldIndex, int newIndex) {
    unawaited(
      ref
          .read(replaceRuleViewModelProvider.notifier)
          .reorder(oldIndex, newIndex),
    );
  }

  @override
  void upCountView(int selectedCount, int totalCount) {
    setState(() {
      _isSelectionMode = selectedCount > 0;
    });
  }
}
