import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/read_book.dart';

/// 按书籍手动选择替换规则对话框 - 对应原 Android 项目的 ManualReplaceRulesDialog.kt
///
/// 与「生效替换」的区别：那个只**查看**当前章实际生效的规则；本弹窗用来**选择**
/// 本书应用哪些规则（开启 [AppConfig.manualReplaceRule] 后本书只应用选中的规则，
/// 空选 = 一本都不应用）。
///
/// 交互对齐上游：
/// - 顶部开关「按本书手动选择替换规则」（原项目在设置里，这里放在弹窗内更易发现）；
/// - 列表点击勾选/取消；
/// - 底部「全选/取消全选（已选 N / 共 M）」一键切换；
/// - 确定后写回 `ReadConfig.manualReplaceRuleIds` 并重新加载正文。
class ManualReplaceRulesDialog extends ConsumerStatefulWidget {
  const ManualReplaceRulesDialog({super.key});

  @override
  ConsumerState<ManualReplaceRulesDialog> createState() =>
      _ManualReplaceRulesDialogState();
}

class _ManualReplaceRulesDialogState
    extends ConsumerState<ManualReplaceRulesDialog> {
  List<ReplaceRule> _candidates = [];
  final Set<int> _selectedIds = <int>{};
  bool _isLoading = true;
  late bool _enabled;

  @override
  void initState() {
    super.initState();
    _enabled = AppConfig.instance.manualReplaceRule;
    unawaited(_loadCandidates());
  }

  /// 加载候选规则与当前书的已选集合（对应原项目 Line 59-65）
  Future<void> _loadCandidates() async {
    setState(() => _isLoading = true);
    try {
      final candidates = await appDb.replaceRuleDao.findManualCandidates();
      final book = ref.read(readBookProvider).book;
      final saved = book?.config.manualReplaceRuleIds ?? const <int>[];
      if (!mounted) return;
      setState(() {
        _candidates = candidates;
        _selectedIds
          ..clear()
          ..addAll(saved.where((id) => candidates.any((r) => r.id == id)));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_failed_arg', [e]))),
      );
    }
  }

  /// 全选 / 取消全选（对应原项目 tvFooterLeft Line 83-91）
  void _toggleSelectAll() {
    setState(() {
      if (_selectedIds.length == _candidates.length) {
        _selectedIds.clear();
      } else {
        _selectedIds.addAll(_candidates.map((r) => r.id));
      }
    });
  }

  /// 确定（对应原项目 tvOk Line 71-81）
  Future<void> _confirm() async {
    // AppConfig 的 setter 即写 SharedPreferences，无需额外保存调用
    AppConfig.instance.manualReplaceRule = _enabled;
    final notifier = ref.read(readBookProvider.notifier);
    // 固定按候选顺序保存，避免 Set 迭代顺序影响配置可比性
    final ids = _candidates
        .where((r) => _selectedIds.contains(r.id))
        .map((r) => r.id)
        .toList();
    await notifier.saveManualReplaceRuleIds(ids);
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final allSelected =
        _candidates.isNotEmpty &&
        _selectedIds.length == _candidates.length;

    return AlertDialog(
      title: Text(AppI18n.t('manual_replace_rule')),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(AppI18n.t('manual_replace_rule')),
              subtitle: Text(AppI18n.t('manual_replace_rule_summary')),
              value: _enabled,
              onChanged: (value) => setState(() => _enabled = value),
            ),
            const Divider(),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_candidates.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(AppI18n.t('no_replace_rule')),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _candidates.length,
                  itemBuilder: (context, index) {
                    final rule = _candidates[index];
                    return CheckboxListTile(
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      value: _selectedIds.contains(rule.id),
                      title: Text(rule.name),
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedIds.add(rule.id);
                          } else {
                            _selectedIds.remove(rule.id);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        // 全选 / 取消全选 + 计数（对应原项目 tvFooterLeft）
        TextButton(
          onPressed: _candidates.isEmpty ? null : _toggleSelectAll,
          child: Text(
            allSelected
                ? AppI18n.tFormat('select_cancel_count', [
                    _selectedIds.length,
                    _candidates.length,
                  ])
                : AppI18n.tFormat('select_all_count', [
                    _selectedIds.length,
                    _candidates.length,
                  ]),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppI18n.t('cancel')),
        ),
        ElevatedButton(
          onPressed: _confirm,
          child: Text(AppI18n.t('confirm')),
        ),
      ],
    );
  }
}
