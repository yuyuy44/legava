/// 编辑替换规则页面 - 对应原 Android 项目的 ReplaceEditActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/replace_rule.dart';
import 'replace_edit_view_model.dart';

/// 编辑替换规则页面
class ReplaceEditActivity extends ConsumerStatefulWidget {
  final int? id;
  final String? pattern;
  final bool? isRegex;
  final String? scope;

  const ReplaceEditActivity({
    super.key,
    this.id,
    this.pattern,
    this.isRegex,
    this.scope,
  });

  @override
  ConsumerState<ReplaceEditActivity> createState() =>
      _ReplaceEditActivityState();
}

class _ReplaceEditActivityState extends ConsumerState<ReplaceEditActivity> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _groupController;
  late TextEditingController _patternController;
  late TextEditingController _replacementController;
  late TextEditingController _scopeController;
  late TextEditingController _excludeScopeController;
  late TextEditingController _timeoutController;

  bool _isRegex = false;
  bool _scopeTitle = false;
  bool _scopeContent = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _groupController = TextEditingController();
    _patternController = TextEditingController();
    _replacementController = TextEditingController();
    _scopeController = TextEditingController();
    _excludeScopeController = TextEditingController();
    _timeoutController = TextEditingController(text: '3000');

    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(replaceEditViewModelProvider.notifier)
          .initData(
            id: widget.id,
            pattern: widget.pattern,
            isRegex: widget.isRegex,
            scope: widget.scope,
          );
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _groupController.dispose();
    _patternController.dispose();
    _replacementController.dispose();
    _scopeController.dispose();
    _excludeScopeController.dispose();
    _timeoutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(replaceEditViewModelProvider);

    // 监听规则变化并更新表单
    if (state.rule != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateForm(state.rule!);
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑替换规则'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () => _saveRule(),
          ),
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'copy', child: Text('复制规则')),
              const PopupMenuItem(value: 'paste', child: Text('粘贴规则')),
              const PopupMenuItem(value: 'help', child: Text('帮助')),
            ],
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: '名称',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入名称';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _groupController,
              decoration: const InputDecoration(
                labelText: '分组',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _patternController,
              decoration: const InputDecoration(
                labelText: '匹配规则',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入匹配规则';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              title: const Text('使用正则表达式'),
              value: _isRegex,
              onChanged: (value) {
                setState(() {
                  _isRegex = value ?? false;
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _replacementController,
              decoration: const InputDecoration(
                labelText: '替换为',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            CheckboxListTile(
              title: const Text('应用于标题'),
              value: _scopeTitle,
              onChanged: (value) {
                setState(() {
                  _scopeTitle = value ?? false;
                });
              },
            ),
            CheckboxListTile(
              title: const Text('应用于内容'),
              value: _scopeContent,
              onChanged: (value) {
                setState(() {
                  _scopeContent = value ?? false;
                });
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _scopeController,
              decoration: const InputDecoration(
                labelText: '作用范围',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _excludeScopeController,
              decoration: const InputDecoration(
                labelText: '排除范围',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _timeoutController,
              decoration: const InputDecoration(
                labelText: '超时时间（毫秒）',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
            ),
            if (state.error != null) ...[
              const SizedBox(height: 16),
              Text(state.error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
    );
  }

  /// 更新表单数据
  void _updateForm(ReplaceRule rule) {
    _nameController.text = rule.name;
    _groupController.text = rule.group ?? '';
    _patternController.text = rule.pattern;
    _replacementController.text = rule.replacement;
    _scopeController.text = rule.scope ?? '';
    _excludeScopeController.text = rule.excludeScope ?? '';
    _timeoutController.text = rule.timeoutMillisecond.toString();
    _isRegex = rule.isRegex;
    _scopeTitle = rule.scopeTitle;
    _scopeContent = rule.scopeContent;
  }

  /// 保存规则
  Future<void> _saveRule() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final rule = ref.read(replaceEditViewModelProvider).rule ?? ReplaceRule();
    rule.name = _nameController.text;
    rule.group = _groupController.text;
    rule.pattern = _patternController.text;
    rule.isRegex = _isRegex;
    rule.replacement = _replacementController.text;
    rule.scopeTitle = _scopeTitle;
    rule.scopeContent = _scopeContent;
    rule.scope = _scopeController.text;
    rule.excludeScope = _excludeScopeController.text;
    rule.timeoutMillisecond = int.tryParse(_timeoutController.text) ?? 3000;

    final success = await ref
        .read(replaceEditViewModelProvider.notifier)
        .save(rule);

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// 菜单选择处理
  void _onMenuSelected(String value) {
    switch (value) {
      case 'copy':
        // TODO: 实现复制到剪贴板
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('TODO: 实现复制功能')));
        break;
      case 'paste':
        // TODO: 实现从剪贴板粘贴
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('TODO: 实现粘贴功能')));
        break;
      case 'help':
        // TODO: 显示帮助
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('TODO: 实现帮助功能')));
        break;
    }
  }
}
