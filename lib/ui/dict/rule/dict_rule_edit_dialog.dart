/// 词典规则编辑对话框 - 对应原 Android 项目的 DictRuleEditDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/dict_rule.dart';
import 'package:legado_flutter/constants/app_log.dart'; // AppLog

/// 词典规则编辑对话框
class DictRuleEditDialog extends ConsumerStatefulWidget {
  final String? ruleName;

  const DictRuleEditDialog({super.key, this.ruleName});

  @override
  ConsumerState<DictRuleEditDialog> createState() => _DictRuleEditDialogState();
}

class _DictRuleEditDialogState extends ConsumerState<DictRuleEditDialog> {
  final _nameController = TextEditingController();
  final _urlRuleController = TextEditingController();
  final _showRuleController = TextEditingController();

  DictRule? _dictRule;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRule();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlRuleController.dispose();
    _showRuleController.dispose();
    super.dispose();
  }

  /// 加载词典规则
  Future<void> _loadRule() async {
    if (widget.ruleName != null) {
      try {
        final rule = await appDb.dictRuleDao.getByName(widget.ruleName!);
        if (mounted) {
          setState(() {
            _dictRule = rule;
            _nameController.text = rule?.name ?? '';
            _urlRuleController.text = rule?.urlRule ?? '';
            _showRuleController.text = rule?.showRule ?? '';
            _isLoading = false;
          });
        }
      } catch (e) {
        AppLog().put('加载词典规则失败', error: e);
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 获取当前编辑的规则
  DictRule _getDictRule() {
    final rule =
        _dictRule?.copyWith(
          name: _nameController.text,
          urlRule: _urlRuleController.text,
          showRule: _showRuleController.text,
        ) ??
        DictRule(
          name: _nameController.text,
          urlRule: _urlRuleController.text,
          showRule: _showRuleController.text,
        );
    return rule;
  }

  /// 保存规则
  Future<void> _saveRule() async {
    final newRule = _getDictRule();

    try {
      // 如果存在旧规则，先删除
      if (_dictRule != null) {
        await appDb.dictRuleDao.deleteDictRule(dictRule: _dictRule!);
      }

      // 插入新规则
      await appDb.dictRuleDao.insertDictRule(dictRule: newRule);

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('保存失败: $e')));
      }
    }
  }

  /// 复制规则到剪贴板（对应原项目 Line 101-103）
  void _copyRule() {
    final rule = _getDictRule();
    final json = jsonEncode(rule.toJson());

    // 复制到剪贴板（对应原项目 context.sendToClip）
    Clipboard.setData(ClipboardData(text: json));

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('已复制到剪贴板')));
  }

  /// 从剪贴板粘贴规则（对应原项目 Line 105-118）
  Future<void> _pasteRule() async {
    try {
      // 获取剪贴板内容（对应原项目 Line 106）
      final data = await Clipboard.getData(Clipboard.kTextPlain);

      if (data == null || data.text == null || data.text!.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('剪贴板没有内容')));
        return;
      }

      // 解析 JSON（对应原项目 Line 112）
      final jsonData = jsonDecode(data.text!);
      final rule = DictRule.fromJson(jsonData as Map<String, dynamic>);

      if (!mounted) return;

      // 更新界面（对应原项目 Line 114）
      setState(() {
        _dictRule = rule;
        _nameController.text = rule.name;
        _urlRuleController.text = rule.urlRule;
        _showRuleController.text = rule.showRule;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('粘贴成功')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('格式不对')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).primaryColor,
            child: Row(
              children: [
                const Text(
                  '编辑词典规则',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                // 保存按钮
                IconButton(
                  icon: const Icon(Icons.save, color: Colors.white),
                  tooltip: '保存',
                  onPressed: _saveRule,
                ),
                // 复制按钮
                IconButton(
                  icon: const Icon(Icons.copy, color: Colors.white),
                  tooltip: '复制',
                  onPressed: _copyRule,
                ),
                // 粘贴按钮
                IconButton(
                  icon: const Icon(Icons.paste, color: Colors.white),
                  tooltip: '粘贴',
                  onPressed: _pasteRule,
                ),
              ],
            ),
          ),

          // 内容区域
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    // 规则名称
                    TextField(
                      controller: _nameController,
                      decoration: const InputDecoration(
                        labelText: '规则名称',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // URL 规则
                    TextField(
                      controller: _urlRuleController,
                      decoration: const InputDecoration(
                        labelText: 'URL 规则',
                        hintText: '请输入搜索 URL 规则',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),

                    // 显示规则
                    TextField(
                      controller: _showRuleController,
                      decoration: const InputDecoration(
                        labelText: '显示规则',
                        hintText: '请输入结果显示规则',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 5,
                    ),
                  ],
                ),
              ),
            ),

          // 底部按钮
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _saveRule, child: const Text('保存')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
