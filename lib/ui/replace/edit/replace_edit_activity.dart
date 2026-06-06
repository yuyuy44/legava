/// 编辑替换规则页面 - 对应原 Android 项目的 ReplaceEditActivity.kt
library;

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
          // 正则帮助按钮
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: '正则帮助',
            onPressed: () => _showRegexHelp(),
          ),
          IconButton(
            icon: const Icon(Icons.save),
            onPressed: () => _saveRule(),
          ),
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'copy',
                child: Text('复制规则'),
              ), // 对应原项目 menu_copy_rule
              const PopupMenuItem(
                value: 'paste',
                child: Text('粘贴规则'),
              ), // 对应原项目 menu_paste_rule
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

  /// 菜单选择处理（对应原项目 ReplaceEditActivity.onCompatOptionsItemSelected Line 70-83）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'copy':
        // 复制规则到剪贴板（对应原项目 Line 77）
        final rule = ref.read(replaceEditViewModelProvider).rule;
        if (rule == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('没有可复制的规则')));
          return;
        }

        // 序列化为 JSON（对应原项目 GSON.toJson）
        final jsonStr = jsonEncode(rule.toJson());
        await Clipboard.setData(ClipboardData(text: jsonStr));

        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('复制成功')));
        break;

      case 'paste':
        // 从剪贴板粘贴规则（对应原项目 Line 78-80）
        final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
        final clipboardText = clipboardData?.text?.trim();

        if (!mounted) return;

        if (clipboardText == null || clipboardText.isEmpty) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('剪贴板为空')));
          return;
        }

        // 调用 ViewModel 的 pasteRule 方法
        await ref
            .read(replaceEditViewModelProvider.notifier)
            .pasteRule(clipboardText);

        if (!mounted) return;

        // 检查是否成功
        final state = ref.read(replaceEditViewModelProvider);
        if (state.error != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.error!)));
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('粘贴成功')));
        }
        break;
    }
  }

  /// 显示正则帮助
  ///
  /// 对应原项目 ReplaceEditActivity 的帮助入口
  void _showRegexHelp() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('正则语法参考'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('常用正则语法：', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('• . 匹配任意字符（除换行符）'),
              Text('• * 匹配前一个字符0次或多次'),
              Text('• + 匹配前一个字符1次或多次'),
              Text('• ? 匹配前一个字符0次或1次'),
              Text('• ^ 匹配行首'),
              Text('• \$ 匹配行尾'),
              Text('• \\d 匹配数字'),
              Text('• \\w 匹配字母、数字、下划线'),
              Text('• \\s 匹配空白字符'),
              Text('• [abc] 匹配字符集'),
              Text('• (abc) 分组捕获'),
              Text('• | 或运算'),
              Text('• {n,m} 匹配n到m次'),
              SizedBox(height: 12),
              Text('替换引用：', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('• \$1 引用第1个捕获组'),
              Text('• \$2 引用第2个捕获组'),
              SizedBox(height: 12),
              Text('示例：', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('匹配: 【(.*?)】'),
              Text('替换: [\$1]'),
              Text('效果: 【标题】→ [标题]'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}
