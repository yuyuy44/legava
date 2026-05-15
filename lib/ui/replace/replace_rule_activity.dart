/// 替换规则管理页面 - 对应原 Android 项目的 ReplaceRuleActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';
import 'package:legado_flutter/ui/association/import_replace_rule_dialog.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'group_manage_dialog.dart';
import 'replace_rule_adapter.dart';
import 'replace_rule_view_model.dart';
import 'edit/replace_edit_activity.dart';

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

  @override
  void initState() {
    super.initState();
    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(replaceRuleViewModelProvider.notifier).loadRules();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(replaceRuleViewModelProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('替换规则管理'),
        actions: [
          // 搜索框
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearchDialog(),
          ),
          // 添加规则
          IconButton(icon: const Icon(Icons.add), onPressed: () => _addRule()),
          // 更多菜单（对应原项目 replace_rule.xml）
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'group_manage',
                child: Text('分组管理'),
              ), // menu_group_manage
              const PopupMenuItem(
                value: 'import_online',
                child: Text('在线导入'),
              ), // menu_import_onLine
              const PopupMenuItem(
                value: 'import_local',
                child: Text('本地导入'),
              ), // menu_import_local
              const PopupMenuItem(
                value: 'import_qr',
                child: Text('二维码导入'),
              ), // menu_import_qr
              const PopupMenuItem(
                value: 'help',
                child: Text('帮助'),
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
      floatingActionButton: _isSelectionMode
          ? null
          : FloatingActionButton(
              onPressed: _addRule,
              child: const Icon(Icons.add),
            ),
    );
  }

  /// 构建选择操作栏
  Widget _buildSelectActionBar() {
    return Container(
      padding: const EdgeInsets.all(8),
      color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
      child: Row(
        children: [
          Text(
            '已选 ${_selected.length}/${ref.read(replaceRuleViewModelProvider).rules.length}',
          ),
          const Spacer(),
          IconButton(icon: const Icon(Icons.select_all), onPressed: _selectAll),
          IconButton(
            icon: const Icon(Icons.deselect),
            onPressed: _revertSelection,
          ),
          IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _deleteSelection(),
          ),
        ],
      ),
    );
  }

  /// 显示搜索对话框
  Future<void> _showSearchDialog() async {
    final controller = TextEditingController(text: _searchKeyword);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索替换规则'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入关键词搜索',
            prefixIcon: Icon(Icons.search),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('搜索'),
          ),
        ],
      ),
    );

    if (result != null) {
      setState(() {
        _searchKeyword = result;
      });

      if (result.isEmpty) {
        ref.read(replaceRuleViewModelProvider.notifier).loadRules();
      } else {
        ref.read(replaceRuleViewModelProvider.notifier).searchRules(result);
      }
    }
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
      case 'group_manage':
        _showGroupManageDialog();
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
          showDialog(
            context: context,
            builder: (context) => ImportReplaceRuleDialog(source: result),
          );
        }
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 235）
        await _showHelp('replaceRuleHelp');
        break;
    }
  }

  /// 显示分组管理对话框
  Future<void> _showGroupManageDialog() async {
    await showDialog(
      context: context,
      builder: (context) => const GroupManageDialog(),
    );
  }

  /// 显示在线导入对话框（对应原项目 ReplaceRuleActivity.showImportDialog Line 273-303）
  Future<void> _showImportOnlineDialog() async {
    final controller = TextEditingController();

    final url = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('在线导入'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: '输入 URL',
            prefixIcon: Icon(Icons.link),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('导入'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (url != null && url.isNotEmpty) {
      // 显示导入对话框
      showDialog(
        context: context,
        builder: (context) => ImportReplaceRuleDialog(source: url),
      );
    }
  }

  /// 本地导入文件（对应原项目 ReplaceRuleActivity.importDoc Line 86-90）
  Future<void> _importLocalFile() async {
    // 定义允许的文件类型（对应原项目 allowExtensions = arrayOf("txt", "json")）
    const XTypeGroup typeGroup = XTypeGroup(
      label: '替换规则文件',
      extensions: ['txt', 'json'],
    );

    try {
      // 打开文件选择器
      final XFile? file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (!mounted) return;

      if (file != null) {
        // 获取文件路径并显示导入对话框
        final uri = file.path;
        showDialog(
          context: context,
          builder: (context) => ImportReplaceRuleDialog(source: uri),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('文件选择失败: $e')));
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
      showDialog(
        context: context,
        builder: (context) =>
            TextDialog(title: '帮助', content: mdText, mode: TextDialogMode.md),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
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

  /// 删除选中
  Future<void> _deleteSelection() async {
    if (_selected.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除选中的 ${_selected.length} 个规则吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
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

  // ========== ReplaceRuleAdapterCallback 实现 ==========

  @override
  void update(ReplaceRule rule) {
    ref.read(replaceRuleViewModelProvider.notifier).update(rule);
  }

  @override
  void delete(ReplaceRule rule) {
    ref.read(replaceRuleViewModelProvider.notifier).delete(rule);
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
    ref.read(replaceRuleViewModelProvider.notifier).toTop(rule);
  }

  @override
  void toBottom(ReplaceRule rule) {
    ref.read(replaceRuleViewModelProvider.notifier).toBottom(rule);
  }

  @override
  void upOrder() {
    ref.read(replaceRuleViewModelProvider.notifier).upOrder();
  }

  @override
  void upCountView(int selectedCount, int totalCount) {
    setState(() {
      _isSelectionMode = selectedCount > 0;
    });
  }
}
