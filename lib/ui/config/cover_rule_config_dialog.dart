/// 封面规则配置对话框 - 对应原 Android 项目的 CoverRuleConfigDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/book_cover.dart';

/// 封面规则配置对话框
class CoverRuleConfigDialog extends ConsumerStatefulWidget {
  const CoverRuleConfigDialog({super.key});

  @override
  ConsumerState<CoverRuleConfigDialog> createState() =>
      _CoverRuleConfigDialogState();
}

class _CoverRuleConfigDialogState extends ConsumerState<CoverRuleConfigDialog> {
  // 表单控制器
  final _searchUrlController = TextEditingController();
  final _coverRuleController = TextEditingController();
  bool _enable = false;

  @override
  void initState() {
    super.initState();
    _loadCoverRule();
  }

  @override
  void dispose() {
    _searchUrlController.dispose();
    _coverRuleController.dispose();
    super.dispose();
  }

  /// 加载封面规则（对应原项目 Line 56-66）
  Future<void> _loadCoverRule() async {
    try {
      // 获取封面规则（对应原项目 Line 58-60）
      final rule = await BookCover.getCoverRule();

      if (!mounted) return;

      setState(() {
        _enable = rule.enable;
        _searchUrlController.text = rule.searchUrl;
        _coverRuleController.text = rule.coverRule;
      });
    } catch (e) {
      print('加载封面规则失败: $e');
      if (!mounted) return;

      // 加载失败时使用默认值
      setState(() {
        _enable = false;
        _searchUrlController.text = '';
        _coverRuleController.text = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('封面规则配置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 启用开关
            SwitchListTile(
              title: const Text('启用自定义封面规则'),
              value: _enable,
              onChanged: (value) {
                setState(() {
                  _enable = value;
                });
              },
            ),
            const SizedBox(height: 16),

            // 搜索 URL 输入
            TextField(
              controller: _searchUrlController,
              decoration: const InputDecoration(
                labelText: '搜索 URL',
                hintText: '请输入搜索 URL',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // 封面规则输入
            TextField(
              controller: _coverRuleController,
              decoration: const InputDecoration(
                labelText: '封面规则',
                hintText: '请输入封面提取规则',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _deleteCoverRule, child: const Text('删除')),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(onPressed: _saveCoverRule, child: const Text('确定')),
      ],
    );
  }

  /// 保存封面规则（对应原项目 Line 37-48）
  void _saveCoverRule() {
    final searchUrl = _searchUrlController.text.trim();
    final coverRule = _coverRuleController.text.trim();

    // 验证输入（对应原项目 Line 41-43）
    if (searchUrl.isEmpty || coverRule.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('搜索 URL 和封面规则不能为空')));
      return;
    }

    // 创建 CoverRule 对象并保存（对应原项目 Line 44-46）
    final config = CoverRule(
      enable: _enable,
      searchUrl: searchUrl,
      coverRule: coverRule,
    );
    BookCover.saveCoverRuleObj(config);

    Navigator.pop(context);
  }

  /// 删除封面规则（对应原项目 Line 50-53）
  void _deleteCoverRule() {
    // 删除封面规则配置（对应原项目 Line 51）
    BookCover.delCoverRule();

    Navigator.pop(context);
  }
}
