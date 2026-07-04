/// 词典规则管理页面 - 对应原 Android 项目的 DictRuleActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'dart:io';
import 'package:legado_flutter/data/entities/dict_rule.dart';
import 'package:legado_flutter/ui/association/import_dict_rule_dialog.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/widget/select_action_bar.dart';
import 'package:legado_flutter/ui/widget/dialog/import_url_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import 'dict_rule_adapter.dart';
import 'dict_rule_view_model.dart';
import 'dict_rule_edit_dialog.dart';

/// 词典规则管理页面
class DictRuleActivity extends ConsumerStatefulWidget {
  const DictRuleActivity({super.key});

  @override
  ConsumerState<DictRuleActivity> createState() => _DictRuleActivityState();
}

class _DictRuleActivityState extends ConsumerState<DictRuleActivity>
    implements DictRuleAdapterCallback {
  final Set<DictRule> _selectedRules = {};
  // 对应原项目 dragSelectTouchHelper.activeSlideSelect()，默认进入选择模式
  bool _isSelectionMode = true;

  @override
  void initState() {
    super.initState();
    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadRules();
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
        title: const Text('词典规则管理'),
        actions: [
          // 添加按钮（对应原项目 menu_add, showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '添加',
            onPressed: () => _showEditDialog(),
          ),
          // 更多菜单（对应原项目 dict_rule.xml）
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              // 对应原项目 menu_import_local
              const PopupMenuItem(
                value: 'import_local',
                child: Text('导入本地文件'),
              ),
              // 对应原项目 menu_import_onLine
              const PopupMenuItem(
                value: 'import_online',
                child: Text('在线导入'),
              ),
              // 对应原项目 menu_import_qr
              const PopupMenuItem(
                value: 'import_qr',
                child: Text('二维码导入'),
              ),
              // 对应原项目 menu_import_default
              const PopupMenuItem(
                value: 'import_default',
                child: Text('导入默认规则'),
              ),
              // 对应原项目 menu_help
              const PopupMenuItem(value: 'help', child: Text('帮助')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 选择操作栏（对应原项目 SelectActionBar + dict_rule_sel.xml）
          if (_isSelectionMode)
            SelectActionBar(
              selectCount: _selectedRules.length,
              allCount: state.rules.length,
              mainActionText: '删除',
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
                const PopupMenuItem(
                  value: 'enable_selection',
                  child: Row(
                    children: [
                      Icon(Icons.check_circle),
                      SizedBox(width: 8),
                      Text('启用选中'),
                    ],
                  ),
                ),
                // 对应原项目 menu_disable_selection
                const PopupMenuItem(
                  value: 'disable_selection',
                  child: Row(
                    children: [
                      Icon(Icons.block),
                      SizedBox(width: 8),
                      Text('禁用选中'),
                    ],
                  ),
                ),
                // 对应原项目 menu_export_selection
                const PopupMenuItem(
                  value: 'export_selection',
                  child: Row(
                    children: [
                      Icon(Icons.file_upload),
                      SizedBox(width: 8),
                      Text('导出选中'),
                    ],
                  ),
                ),
              ],
              onActionSelected: _onSelectionMenuSelected,
            ),

          // 规则列表
          Expanded(
            child: DictRuleAdapter(
              rules: state.rules,
              callback: this,
              selectedRules: _selectedRules,
            ),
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
      _isSelectionMode = true;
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
      _isSelectionMode = _selectedRules.isNotEmpty;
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
          _isSelectionMode = false;
        });
        break;

      // 对应原项目 menu_disable_selection
      case 'disable_selection':
        await ref
            .read(dictRuleViewModelProvider.notifier)
            .disableSelection(_selectedRules.toList());
        setState(() {
          _selectedRules.clear();
          _isSelectionMode = false;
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
        _importLocalFile();
        break;
      case 'import_online':
        _importOnline();
        break;
      case 'import_qr':
        _importQrCode();
        break;
      case 'import_default':
        _importDefault();
        break;
      case 'help':
        _showHelp();
        break;
    }
  }

  /// 显示编辑对话框
  void _showEditDialog([String? ruleName]) {
    showDialog(
      context: context,
      builder: (context) => DictRuleEditDialog(ruleName: ruleName),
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
      showDialog(
        context: context,
        builder: (context) => ImportDictRuleDialog(source: file.path),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
    }
  }

  /// 在线导入（对应原项目 Line 134, 210-240）
  Future<void> _importOnline() async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => const ImportUrlDialog(
        title: '在线导入',
        hintText: '输入 URL',
        cacheKey: 'dictRuleUrls',
      ),
    );

    if (!mounted) return;

    if (url != null && url.isNotEmpty) {
      // 显示导入对话框（对应原项目 Line 233-235）
      showDialog(
        context: context,
        builder: (context) => ImportDictRuleDialog(source: url),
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
      showDialog(
        context: context,
        builder: (context) => ImportDictRuleDialog(source: result),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('二维码扫描失败: $e')));
    }
  }

  /// 导入默认规则
  void _importDefault() {
    ref.read(dictRuleViewModelProvider.notifier).importDefault();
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
      showDialog(
        context: context,
        builder: (context) =>
            TextDialog(title: '帮助', content: mdText, mode: TextDialogMode.md),
      );
    } catch (e) {
      if (!mounted) return;
      // 如果帮助文件不存在，显示简单帮助对话框
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('词典规则帮助'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '词典规则用于配置词典查询功能。',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text('规则格式：'),
                const Text('- name: 规则名称'),
                const Text('- urlRule: URL 规则'),
                const Text('- showRule: 显示规则'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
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
      final jsonStr = JsonEncoder.withIndent('  ').convert(jsonList);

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
        SnackBar(content: Text('导出成功，路径已复制: ${outputLocation.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 删除选中（对应原项目 onClickSelectBarMainAction）
  Future<void> _deleteSelection() async {
    if (_selectedRules.isEmpty) return;

    // TODO: 原项目 DictRuleActivity.kt 的 onClickSelectBarMainAction 无确认对话框，需确认是否应删除
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提醒'),
        content: const Text('是否确认删除？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('是'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref
          .read(dictRuleViewModelProvider.notifier)
          .deleteAll(_selectedRules.toList());
      setState(() {
        _selectedRules.clear();
        _isSelectionMode = false;
      });
    }
  }

  // ==================== DictRuleAdapterCallback 实现 ====================

  @override
  void update(DictRule rule) {
    ref.read(dictRuleViewModelProvider.notifier).update(rule);
  }

  @override
  void delete(DictRule rule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('提醒'),
        content: Text('是否确认删除？\n${rule.name}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('否'),
          ),
          TextButton(
            onPressed: () {
              ref.read(dictRuleViewModelProvider.notifier).delete(rule);
              Navigator.pop(context);
            },
            child: const Text('是'),
          ),
        ],
      ),
    );
  }

  @override
  void edit(DictRule rule) {
    _showEditDialog(rule.name);
  }

  @override
  void upOrder() {
    ref.read(dictRuleViewModelProvider.notifier).upSortNumber();
  }

  @override
  void reorder(int oldIndex, int newIndex) {
    ref.read(dictRuleViewModelProvider.notifier).reorder(oldIndex, newIndex);
  }

  @override
  void upCountView(int selectedCount, int totalCount) {
    // 更新计数视图（对应原项目 upCountView 更新 SelectActionBar）
    setState(() {
      _isSelectionMode = selectedCount > 0 || _isSelectionMode;
    });
  }
}
