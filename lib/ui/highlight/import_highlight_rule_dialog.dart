import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/highlight_rule.dart';
import 'package:legava/helpers/highlight/highlight_rule_loader.dart';
import 'package:legava/helpers/highlight/highlight_rule_merge.dart';
import 'package:legava/ui/highlight/highlight_rule_view_model.dart';
import 'package:legava/utils/app_i18n.dart';

/// 导入高亮规则（对应原项目 ImportHighlightRuleDialog）
///
/// 两步：粘贴/解析 → 逐条预览（新 / 覆盖 / 已存在）→ 导入选中项。
///
/// 用本地状态而不是 Riverpod Notifier：这些导入对话框要配合 build_runner 生成
/// `.g.dart`，为一次性流程引入代码生成不划算，也容易在生成时被误删文件。
class ImportHighlightRuleDialog extends ConsumerStatefulWidget {
  const ImportHighlightRuleDialog({super.key, this.initialText});

  /// 外部带入的待解析文本（如从剪贴板/文件读入）
  final String? initialText;

  @override
  ConsumerState<ImportHighlightRuleDialog> createState() =>
      _ImportHighlightRuleDialogState();
}

class _ImportHighlightRuleDialogState
    extends ConsumerState<ImportHighlightRuleDialog> {
  late final TextEditingController _controller;
  List<HighlightRuleImportItem> _items = const [];
  late List<bool> _selected;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText ?? '');
    _selected = const [];
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _parse() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final imported = parseHighlightRuleFile(_controller.text);
      final local = await appDb.highlightRuleDao.all;
      final items = compareImportedHighlightRules(imported, local);
      setState(() {
        _items = items;
        _selected = items.map((e) => e.defaultSelected).toList();
      });
    } catch (e) {
      setState(() {
        // 上游对解析失败统一提示「格式不对」，不把内部异常细节抛给用户
        _error = AppI18n.t('wrong_format');
        _items = const [];
        _selected = const [];
      });
      AppLog().put('高亮规则导入解析失败\n$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final picked = <HighlightRule>[];
    for (var i = 0; i < _items.length; i++) {
      if (i < _selected.length && _selected[i]) picked.add(_items[i].rule);
    }
    if (picked.isEmpty) return;

    setState(() => _busy = true);
    try {
      await appDb.highlightRuleDao.importRules(picked);
      // 排版侧缓存了「某本书适用的规则」，不失效的话导入完看不到效果
      HighlightRuleLoader.invalidate();
      if (!mounted) return;
      await ref.read(highlightRuleListProvider.notifier).reload();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            AppBar(
              title: Text(AppI18n.t('highlight_rule')),
              automaticallyImplyLeading: false,
              actions: [
                if (_items.isNotEmpty)
                  TextButton(
                    onPressed: _busy ? null : _import,
                    child: Text('ok'.getString(context)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _controller,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: AppI18n.t('highlight_rule'),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _parse,
                    icon: const Icon(Icons.upload_file),
                    label: Text('import'.getString(context)),
                  ),
                  const SizedBox(width: 8),
                  if (_items.isNotEmpty)
                    Text('共 ${_items.length} 条'),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const Divider(height: 1),
            Expanded(
              child: _items.isEmpty
                  ? const SizedBox.shrink()
                  : ListView.builder(
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return CheckboxListTile(
                          value:
                              index < _selected.length ? _selected[index] : false,
                          onChanged: (v) =>
                              setState(() => _selected[index] = v ?? false),
                          title: Text(item.rule.displayName),
                          subtitle: Text(_statusLabel(item.status)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String _statusLabel(HighlightRuleImportStatus status) => switch (status) {
        HighlightRuleImportStatus.newRule =>
          AppI18n.t('import_status_new'),
        HighlightRuleImportStatus.existing =>
          AppI18n.t('import_status_exist'),
        HighlightRuleImportStatus.update =>
          AppI18n.t('import_status_update'),
      };
}

/// 把规则导出成可导入的 JSON（与 [parseHighlightRuleFile] 配套）
String encodeRulesForExport(List<HighlightRule> rules) => jsonEncode(
      HighlightRuleFile(rules: rules).toJson(),
    );
