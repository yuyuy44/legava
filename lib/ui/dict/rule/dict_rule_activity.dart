/// 词典规则管理页面 - 对应原 Android 项目的 DictRuleActivity.kt
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/color_utils.dart';
import 'package:legava/data/entities/dict_rule.dart';
import 'package:legava/ui/association/import_dict_rule_dialog.dart';
import 'package:legava/ui/qrcode/qrcode_result.dart';
import 'package:legava/ui/widget/dialog/import_url_dialog.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';
import 'package:legava/ui/widget/select_action_bar.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dict_rule_adapter.dart';
import 'dict_rule_edit_dialog.dart';
import 'dict_rule_view_model.dart';

/// 词典规则管理页面
class DictRuleActivity extends ConsumerStatefulWidget {
  const DictRuleActivity({super.key});

  @override
  ConsumerState<DictRuleActivity> createState() => _DictRuleActivityState();
}

class _DictRuleActivityState extends ConsumerState<DictRuleActivity>
    implements DictRuleAdapterCallback {
  final Set<DictRule> _selectedRules = {};

  @override
  void initState() {
    super.initState();
    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadRules());
    });
  }

  /// 加载词典规则
  Future<void> _loadRules() async {
    try {
      await ref.read(dictRuleViewModelProvider.notifier).loadRules();
    } catch (e) {
      AppLog().put('加载词典规则失败', error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dictRuleViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('dict_rule_manage'.getString(context)),
        actions: [
          // 添加按钮（对应原项目 menu_add, showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'add'.getString(context),
            onPressed: () => _showEditDialog(),
          ),
          // 更多菜单（对应原项目 dict_rule.xml）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              // 对应原项目 menu_import_local
              PopupMenuItem(
                value: 'import_local',
                child: Text('import_local_file'.getString(context)),
              ),
              // 对应原项目 menu_import_onLine
              PopupMenuItem(
                value: 'import_online',
                child: Text('import_on_line'.getString(context)),
              ),
              // 对应原项目 menu_import_qr
              PopupMenuItem(
                value: 'import_qr',
                child: Text('import_by_qr_code'.getString(context)),
              ),
              // 对应原项目 menu_import_default
              PopupMenuItem(
                value: 'import_default',
                child: Text('import_default_rule'.getString(context)),
              ),
              // 对应原项目 menu_help
              PopupMenuItem(
                value: 'help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 规则列表：对应原项目 FrameLayout(weight=1) 内的 RecyclerView，
          // 上边紧贴 TitleBar，没有任何间隔
          Expanded(
            child: DictRuleAdapter(
              rules: state.rules,
              callback: this,
              selectedRules: _selectedRules,
            ),
          ),

          // 选择操作栏：原项目 activity_dict_rule.xml 里 SelectActionBar 在
          // LinearLayout 的**最后**（TitleBar → RecyclerView → SelectActionBar），
          // 是底部操作栏。之前放在列表上方，既与上游相反，又因为它自带
          // applyNavigationBarPadding 的 bottom inset，在工具条和列表之间
          // 顶出一段明显空白。移到底部后列表直接紧贴 AppBar。
          SelectActionBar(
            selectCount: _selectedRules.length,
            allCount: state.rules.length,
            mainActionText: 'action_del'.getString(context),
            callback: SelectActionBarCallback(
              onSelectAll: (selectAll) {
                if (selectAll) {
                  _selectAll();
                } else {
                  _revertSelection();
                }
              },
              onRevertSelection: _revertSelection,
              onClickSelectBarMainAction: _deleteSelection,
            ),
            // 对应原项目 dict_rule_sel.xml 菜单项
            actions: [
              // 对应原项目 menu_enable_selection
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
              // 对应原项目 menu_disable_selection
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
              // 对应原项目 menu_export_selection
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
            ],
            onActionSelected: _onSelectionMenuSelected,
          ),
        ],
      ),
    );
  }

  /// 全选（对应原项目 DictRuleAdapter.selectAll）
  void _selectAll() {
    setState(() {
      _selectedRules.clear();
      _selectedRules.addAll(ref.read(dictRuleViewModelProvider).rules);
    });
  }

  /// 反选（对应原项目 DictRuleAdapter.revertSelection）
  void _revertSelection() {
    setState(() {
      final allRules = ref.read(dictRuleViewModelProvider).rules;
      for (final rule in allRules) {
        if (_selectedRules.contains(rule)) {
          _selectedRules.remove(rule);
        } else {
          _selectedRules.add(rule);
        }
      }
    });
  }

  /// 选择操作菜单选择处理（对应原项目 DictRuleActivity.onMenuItemClick）
  Future<void> _onSelectionMenuSelected(String value) async {
    if (_selectedRules.isEmpty) return;

    switch (value) {
      // 对应原项目 menu_enable_selection
      case 'enable_selection':
        await ref
            .read(dictRuleViewModelProvider.notifier)
            .enableSelection(_selectedRules.toList());
        setState(() {
          _selectedRules.clear();
        });
        break;

      // 对应原项目 menu_disable_selection
      case 'disable_selection':
        await ref
            .read(dictRuleViewModelProvider.notifier)
            .disableSelection(_selectedRules.toList());
        setState(() {
          _selectedRules.clear();
        });
        break;

      // 对应原项目 menu_export_selection
      case 'export_selection':
        await _exportSelection();
        break;
    }
  }

  /// 处理菜单操作
  void _handleMenuAction(String action) {
    switch (action) {
      case 'import_local':
        unawaited(_importLocalFile());
        break;
      case 'import_online':
        unawaited(_importOnline());
        break;
      case 'import_qr':
        unawaited(_importQrCode());
        break;
      case 'import_default':
        _importDefault();
        break;
      case 'help':
        unawaited(_showHelp());
        break;
    }
  }

  /// 显示编辑对话框
  void _showEditDialog([String? ruleName]) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => DictRuleEditDialog(ruleName: ruleName),
      ),
    );
  }

  /// 导入本地文件（对应原项目 Line 129-132）
  Future<void> _importLocalFile() async {
    try {
      // 文件选择器（对应原项目 HandleFileContract.FILE）
      const typeGroup = XTypeGroup(
        label: 'Dict Rule Files',
        extensions: ['txt', 'json'],
      );

      final file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (file == null || !mounted) return;

      // 显示导入对话框（对应原项目 Line 59）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => ImportDictRuleDialog(source: file.path),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('import_failed_arg', [e]))),
      );
    }
  }

  /// 网络导入（对应原项目 Line 134, 210-240）
  Future<void> _importOnline() async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_on_line'),
        hintText: AppI18n.t('input_url'),
        cacheKey: 'dictRuleUrls',
      ),
    );

    if (!mounted) return;

    if (url != null && url.isNotEmpty) {
      // 显示导入对话框（对应原项目 Line 233-235）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => ImportDictRuleDialog(source: url),
        ),
      );
    }
  }

  /// 二维码导入（对应原项目 Line 135, 53-56）
  Future<void> _importQrCode() async {
    try {
      // 启动二维码扫描（对应原项目 Line 53-56）
      final result = await QrCodeResult.launch(context);

      if (result == null || !mounted) return;

      // 显示导入对话框（对应原项目 Line 55）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => ImportDictRuleDialog(source: result),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('qr_scan_failed_arg', [e]))),
      );
    }
  }

  /// 导入默认规则
  void _importDefault() {
    unawaited(ref.read(dictRuleViewModelProvider.notifier).importDefault());
  }

  /// 显示帮助（对应原项目 Line 137, showHelp("dictRuleHelp")）
  Future<void> _showHelp() async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 assets.open("web/help/md/dictRuleHelp.md")）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/dictRuleHelp.md',
      );

      if (!mounted) return;

      // 显示文本对话框（对应原项目 TextDialog）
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
      // 如果帮助文件不存在，显示简单帮助对话框
      unawaited(
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('dict_rule_help'.getString(context)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'dict_rule_description'.getString(context),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text('rule_format_label'.getString(context)),
                  Text('rule_name_format'.getString(context)),
                  Text('url_rule_format'.getString(context)),
                  Text('show_rule_format'.getString(context)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('close'.getString(context)),
              ),
            ],
          ),
        ),
      );
    }
  }

  /// 导出选中（对应原项目 Line 152-159）
  Future<void> _exportSelection() async {
    if (_selectedRules.isEmpty) return;

    try {
      // 生成 JSON 数据（对应原项目 GSON.toJson(adapter.selection)）
      final jsonList = _selectedRules.map((rule) => rule.toJson()).toList();
      final jsonStr = const JsonEncoder.withIndent('  ').convert(jsonList);

      // 使用 file_selector 选择保存位置（对应原项目 exportResult.launch）
      const fileName = 'exportDictRule.json';
      final outputLocation = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );

      if (outputLocation == null) return;

      // 写入文件
      final file = File(outputLocation.path);
      await file.writeAsString(jsonStr);

      // 复制路径到剪贴板（对应原项目 sendToClip(uri.toString())）
      await Clipboard.setData(ClipboardData(text: outputLocation.path));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('export_success_path_copied_arg', [
              outputLocation.path,
            ]),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }

  /// 删除选中（对应原项目 onClickSelectBarMainAction）
  Future<void> _deleteSelection() async {
    if (_selectedRules.isEmpty) return;

    await ref
        .read(dictRuleViewModelProvider.notifier)
        .deleteAll(_selectedRules.toList());
    setState(() {
      _selectedRules.clear();
    });
  }

  // ==================== DictRuleAdapterCallback 实现 ====================

  @override
  void update(DictRule rule) {
    unawaited(ref.read(dictRuleViewModelProvider.notifier).update(rule));
  }

  @override
  void delete(DictRule rule) {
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
              onPressed: () {
                unawaited(
                  ref.read(dictRuleViewModelProvider.notifier).delete(rule),
                );
                Navigator.pop(context);
              },
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void edit(DictRule rule) {
    _showEditDialog(rule.name);
  }

  @override
  void upOrder() {
    unawaited(ref.read(dictRuleViewModelProvider.notifier).upSortNumber());
  }

  @override
  void reorder(int oldIndex, int newIndex) {
    unawaited(
      ref.read(dictRuleViewModelProvider.notifier).reorder(oldIndex, newIndex),
    );
  }

  @override
  void upCountView(int selectedCount, int totalCount) {
    // 更新计数视图（对应原项目 upCountView 更新 SelectActionBar）
    // SelectActionBar 始终可见，仅需触发重建以更新按钮禁用状态
    setState(() {});
  }
}
