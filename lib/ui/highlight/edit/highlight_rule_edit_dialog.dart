/// 高亮规则的编辑对话框
///
/// 对应原项目: ui/highlight/edit/HighlightRuleEditDialog.kt
///
/// **必须能选样式**：规则的 style 为空时，匹配会命中、区间也会算出来，但
/// 绘制阶段会因为"没有任何样式通道开启"而什么都不画——表现就是"设了规则
/// 却看不到高亮"。因此新建规则默认给一个预设背景色。
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle, HighlightColors
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/utils/app_i18n.dart'; // AppI18n

/// 显示编辑对话框，返回是否保存成功
Future<bool> showHighlightRuleEditDialog(
  BuildContext context, {
  HighlightRule? rule,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => _HighlightRuleEditDialog(rule: rule),
  );
  return result ?? false;
}

class _HighlightRuleEditDialog extends ConsumerStatefulWidget {
  const _HighlightRuleEditDialog({this.rule});

  /// 为空表示新建
  final HighlightRule? rule;

  @override
  ConsumerState<_HighlightRuleEditDialog> createState() =>
      _HighlightRuleEditDialogState();
}

class _HighlightRuleEditDialogState
    extends ConsumerState<_HighlightRuleEditDialog> {
  late final TextEditingController _name;
  late final TextEditingController _pattern;
  late final TextEditingController _scope;
  late final TextEditingController _group;
  late final TextEditingController _timeout;

  late bool _isRegex;
  late bool _applyToTitle;
  late bool _applyToBody;

  // ---- 样式 ----
  late int _fill;
  late int _textColor;
  late bool _bold;
  late bool _italic;
  late HighlightUnderlineKind? _underlineKind;
  late bool _strike;

  String? _error;

  bool get _isNew => widget.rule == null;

  @override
  void initState() {
    super.initState();
    final r = widget.rule;
    final s = r?.styleObj() ?? const HighlightStyle();

    _name = TextEditingController(text: r?.name ?? '');
    _pattern = TextEditingController(text: r?.pattern ?? '');
    _scope = TextEditingController(text: r?.scope ?? '');
    _group = TextEditingController(text: r?.group ?? '');
    _timeout = TextEditingController(
      text:
          '${r?.timeoutMillisecond ?? HighlightRule.defaultTimeoutMilliseconds}',
    );
    _isRegex = r?.isRegex ?? false;
    _applyToTitle = r?.applyToTitle ?? false;
    _applyToBody = r?.applyToBody ?? true;

    // 新建且样式为空时给一个预设背景色，避免建出来"看不见"
    _fill = s.fill != 0 ? s.fill : HighlightColors.bg.first;
    _textColor = s.textColor;
    _bold = s.bold;
    _italic = s.italic;
    _underlineKind = s.underline?.kind;
    _strike = s.strike != null;
  }

  @override
  void dispose() {
    _name.dispose();
    _pattern.dispose();
    _scope.dispose();
    _group.dispose();
    _timeout.dispose();
    super.dispose();
  }

  /// 收集表单，非法输入返回 null 并给出提示
  HighlightRule? _collect() {
    final pattern = _pattern.text.trim();
    if (pattern.isEmpty) {
      setState(() => _error = AppI18n.t('highlight_rule_pattern'));
      return null;
    }
    final timeout = int.tryParse(_timeout.text.trim());
    if (timeout == null || timeout <= 0) {
      setState(() => _error = AppI18n.t('highlight_rule_pattern'));
      return null;
    }
    final group = _group.text.trim();
    final rule = HighlightRule(
      id: widget.rule?.id ?? 0,
      uuid: widget.rule?.uuid,
      name: _name.text.trim(),
      pattern: pattern,
      isRegex: _isRegex,
      scope: _scope.text.trim().isEmpty ? null : _scope.text.trim(),
      isEnabled: widget.rule?.isEnabled ?? true,
      style: widget.rule?.style ?? '',
      order: widget.rule?.order ?? HighlightRule.defaultOrder,
      timeoutMillisecond: timeout,
      group: group.isEmpty ? null : group,
      applyToTitle: _applyToTitle,
      applyToBody: _applyToBody,
    );

    // 未在本对话框暴露的样式位（方框、着重号、阴影、字体、字号字距）保持原样
    final base = widget.rule?.styleObj() ?? const HighlightStyle();
    rule.applyStyle(HighlightStyle(
      fill: _fill,
      fillShape: base.fillShape,
      textColor: _textColor,
      bold: _bold,
      italic: _italic,
      underline: _underlineKind == null
          ? null
          : HighlightUnderline(kind: _underlineKind!),
      strike: _strike ? const HighlightDeco() : null,
      box: base.box,
      emphasis: base.emphasis,
      shadow: base.shadow,
      fontPath: base.fontPath,
      pillPaddingScale: base.pillPaddingScale,
      fontSize: base.fontSize,
      letterSpacing: base.letterSpacing,
    ));
    return rule;
  }

  Future<void> _save() async {
    final rule = _collect();
    if (rule == null) return;
    final error = await ref.read(highlightRuleListProvider.notifier).save(rule);
    if (!mounted) return;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isNew
            ? AppI18n.t('highlight_rule_add')
            : AppI18n.t('highlight_rule_edit_title'),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: AppI18n.t('name')),
            ),
            TextField(
              controller: _pattern,
              decoration: InputDecoration(
                  labelText: AppI18n.t('highlight_rule_pattern')),
              maxLines: 2,
            ),
            SwitchListTile(
              title: const Text('正则'),
              value: _isRegex,
              onChanged: (v) => setState(() => _isRegex = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),

            const Divider(),
            Text(AppI18n.t('highlight_style')),
            const SizedBox(height: 6),

            _buildColorRow(
              label: AppI18n.t('highlight_bg_color'),
              colors: HighlightColors.bg,
              selected: _fill,
              onPick: (c) => setState(() => _fill = c),
            ),
            const SizedBox(height: 6),
            _buildColorRow(
              label: AppI18n.t('highlight_text_color'),
              colors: HighlightColors.text,
              selected: _textColor,
              // 0 = 不指定（沿用正文颜色）
              allowNone: true,
              onPick: (c) => setState(() => _textColor = c),
            ),

            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: Text(AppI18n.t('highlight_bold')),
                    value: _bold,
                    onChanged: (v) => setState(() => _bold = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    title: Text(AppI18n.t('highlight_italic')),
                    value: _italic,
                    onChanged: (v) => setState(() => _italic = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: Text(AppI18n.t('highlight_strike')),
                    value: _strike,
                    onChanged: (v) => setState(() => _strike = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
            _buildUnderlinePicker(),

            const Divider(),
            TextField(
              controller: _scope,
              decoration: InputDecoration(
                labelText: AppI18n.t('highlight_rule_scope_hint'),
              ),
            ),
            TextField(
              controller: _group,
              decoration: InputDecoration(
                labelText: AppI18n.t('highlight_rule_group_hint'),
              ),
            ),
            SwitchListTile(
              title: Text(AppI18n.t('highlight_rule_apply_to_title')),
              value: _applyToTitle,
              onChanged: (v) => setState(() => _applyToTitle = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            SwitchListTile(
              title: const Text('作用于正文'),
              value: _applyToBody,
              onChanged: (v) => setState(() => _applyToBody = v),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            TextField(
              controller: _timeout,
              decoration: const InputDecoration(labelText: '正则超时（毫秒）'),
              keyboardType: TextInputType.number,
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(AppI18n.t('cancel')),
        ),
        TextButton(
          onPressed: _save,
          child: Text(AppI18n.t('ok')),
        ),
      ],
    );
  }

  /// 预设色一行（对应原项目 HighlightColors 的预设）
  Widget _buildColorRow({
    required String label,
    required List<int> colors,
    required int selected,
    required ValueChanged<int> onPick,
    bool allowNone = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          children: [
            if (allowNone)
              _swatch(0, selected, onPick, dashed: true),
            for (final c in colors) _swatch(c, selected, onPick),
          ],
        ),
      ],
    );
  }

  Widget _swatch(
    int color,
    int selected,
    ValueChanged<int> onPick, {
    bool dashed = false,
  }) {
    final isSelected = color == selected;
    return GestureDetector(
      onTap: () => onPick(color),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: dashed ? Colors.transparent : Color(color),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Colors.grey.shade400,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: dashed
            ? const Icon(Icons.block, size: 16, color: Colors.grey)
            : null,
      ),
    );
  }

  /// 下划线类型选择
  Widget _buildUnderlinePicker() {
    return Row(
      children: [
        Text('${AppI18n.t('highlight_underline')}：'),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButton<HighlightUnderlineKind?>(
            value: _underlineKind,
            isExpanded: true,
            items: [
              DropdownMenuItem<HighlightUnderlineKind?>(
                value: null,
                child: Text(AppI18n.t('no')),
              ),
              for (final kind in HighlightUnderlineKind.values)
                DropdownMenuItem<HighlightUnderlineKind?>(
                  value: kind,
                  child: Text(_underlineLabel(kind)),
                ),
            ],
            onChanged: (v) => setState(() => _underlineKind = v),
          ),
        ),
      ],
    );
  }

  String _underlineLabel(HighlightUnderlineKind kind) => switch (kind) {
        HighlightUnderlineKind.solid =>
          AppI18n.t('highlight_underline_solid'),
        HighlightUnderlineKind.wavy => AppI18n.t('highlight_underline_wavy'),
        HighlightUnderlineKind.dashed =>
          AppI18n.t('highlight_underline_dashed'),
        HighlightUnderlineKind.dotted =>
          AppI18n.t('highlight_underline_dotted'),
        HighlightUnderlineKind.double =>
          AppI18n.t('highlight_underline_double'),
      };
}
