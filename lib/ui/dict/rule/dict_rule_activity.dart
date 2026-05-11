/// 词典规则管理页面 - 对应原 Android 项目的 DictRuleActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';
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
      print('加载词典规则失败: $e');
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

  /// 导入本地文件
  void _importLocalFile() {
    // TODO: 实现文件选择器
    print('TODO: 导入本地文件');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('TODO: 实现文件导入')));
  }

  /// 在线导入
  void _importOnline() {
    // TODO: 实现在线导入对话框
    print('TODO: 在线导入');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('TODO: 实现在线导入')));
  }

  /// 二维码导入
  void _importQrCode() {
    // TODO: 实现二维码扫描
    print('TODO: 二维码导入');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('TODO: 实现二维码扫描')));
  }

  /// 导入默认规则
  void _importDefault() {
    ref.read(dictRuleViewModelProvider.notifier).importDefault();
  }

  /// 显示帮助
  void _showHelp() {
    // TODO: 显示帮助文档
    print('TODO: 显示帮助文档');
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

  /// 导出选中
  void _exportSelection() {
    if (_selectedRules.isEmpty) return;

    // TODO: 实现导出功能
    print('TODO: 导出选中的规则');
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('TODO: 实现导出功能')));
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
