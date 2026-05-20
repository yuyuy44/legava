/// 词典规则管理页面 - 对应原 Android 项目的 DictRuleActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:legado_flutter/data/entities/dict_rule.dart';
import 'package:legado_flutter/ui/association/import_dict_rule_dialog.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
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
  final bool _isSelectionMode = true; // 默认进入选择模式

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
          // 添加按钮
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '添加',
            onPressed: () => _showEditDialog(),
          ),
          // 导入本地文件
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'import_local', child: Text('导入本地文件')),
              const PopupMenuItem(value: 'import_online', child: Text('在线导入')),
              const PopupMenuItem(value: 'import_qr', child: Text('二维码导入')),
              const PopupMenuItem(
                value: 'import_default',
                child: Text('导入默认规则'),
              ),
              const PopupMenuItem(value: 'help', child: Text('帮助')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 规则列表
          Expanded(
            child: DictRuleAdapter(
              rules: state.rules,
              callback: this,
              selectedRules: _selectedRules,
            ),
          ),

          // 底部操作栏（选择模式）
          if (_isSelectionMode && _selectedRules.isNotEmpty)
            Container(
              color: Theme.of(context).primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Text(
                    '已选 ${_selectedRules.length}/${state.rules.length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                  const Spacer(),
                  // 启用选中
                  IconButton(
                    icon: const Icon(Icons.check_circle, color: Colors.white),
                    tooltip: '启用选中',
                    onPressed: _enableSelection,
                  ),
                  // 禁用选中
                  IconButton(
                    icon: const Icon(Icons.cancel, color: Colors.white),
                    tooltip: '禁用选中',
                    onPressed: _disableSelection,
                  ),
                  // 导出选中
                  IconButton(
                    icon: const Icon(Icons.upload, color: Colors.white),
                    tooltip: '导出选中',
                    onPressed: _exportSelection,
                  ),
                  // 删除选中
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.white),
                    tooltip: '删除选中',
                    onPressed: _deleteSelection,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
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
      final typeGroup = XTypeGroup(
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
  void _importOnline() {
    // 显示在线导入对话框
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('在线导入'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'url',
            labelText: '请输入词典规则 URL',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                Navigator.pop(context);
                // 显示导入对话框（对应原项目 Line 233-235）
                showDialog(
                  context: context,
                  builder: (context) => ImportDictRuleDialog(source: url),
                );
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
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

  /// 显示帮助（对应原项目 Line 137）
  void _showHelp() {
    // 显示帮助文档（对应原项目 showHelp("dictRuleHelp")）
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
              const Text('- urlTemplate: URL 模板'),
              const Text('- ruleContent: 内容提取规则'),
              const SizedBox(height: 8),
              const Text('示例：'),
              const Text('{'),
              const Text('  "name": "有道词典",'),
              const Text(
                '  "urlTemplate": "https://dict.youdao.com/w/{word}",',
              ),
              const Text('  "ruleContent": "//div[@class="trans-container"]"'),
              const Text('}'),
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

  /// 启用选中
  void _enableSelection() {
    if (_selectedRules.isEmpty) return;

    ref
        .read(dictRuleViewModelProvider.notifier)
        .enableSelection(_selectedRules.toList());

    setState(() {
      _selectedRules.clear();
    });
  }

  /// 禁用选中
  void _disableSelection() {
    if (_selectedRules.isEmpty) return;

    ref
        .read(dictRuleViewModelProvider.notifier)
        .disableSelection(_selectedRules.toList());

    setState(() {
      _selectedRules.clear();
    });
  }

  /// 导出选中（对应原项目 Line 152-159）
  void _exportSelection() {
    if (_selectedRules.isEmpty) return;

    try {
      // 将选中的规则转换为 JSON（对应原项目 Line 156）
      final json = jsonEncode(
        _selectedRules.map((rule) => rule.toJson()).toList(),
      );

      // 复制到剪贴板（对应原项目 Line 74）
      Clipboard.setData(ClipboardData(text: json));

      if (!mounted) return;

      // 显示导出成功对话框（对应原项目 Line 64-77）
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导出成功'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('词典规则已复制到剪贴板'),
              const SizedBox(height: 8),
              const Text(
                '您可以将其粘贴到文本文件中保存',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败: $e')));
    }
  }

  /// 删除选中
  void _deleteSelection() {
    if (_selectedRules.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除选中的 ${_selectedRules.length} 个规则吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              ref
                  .read(dictRuleViewModelProvider.notifier)
                  .deleteAll(_selectedRules.toList());

              setState(() {
                _selectedRules.clear();
              });

              Navigator.pop(context);
            },
            child: const Text('删除'),
          ),
        ],
      ),
    );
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
        title: const Text('确认删除'),
        content: Text('确定要删除规则 "${rule.name}" 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              ref.read(dictRuleViewModelProvider.notifier).delete(rule);
              Navigator.pop(context);
            },
            child: const Text('删除'),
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
  void upCountView(int selectedCount, int totalCount) {
    // 更新计数视图（已在底部操作栏中显示）
    setState(() {
      // 触发重建以更新 UI
    });
  }
}
