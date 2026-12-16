/// 高亮规则的编辑对话框
///
/// 对应原项目: ui/highlight/edit/HighlightRuleEditDialog.kt
///
/// **必须能选样式**：规则的 style 为空时，匹配会命中、区间也会算出来，但
/// 绘制阶段会因为"没有任何样式通道开启"而什么都不画——表现就是"设了规则
/// 却看不到高亮"。因此新建规则默认给一个预设背景色。
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/highlight/highlight_deco_painter.dart'; // HighlightDecoPainter
import 'package:legava/helpers/highlight/highlight_fill_painter.dart'; // HighlightFillPainter
import 'package:legava/helpers/highlight/highlight_geometry.dart'; // HighlightGeometry
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle, HighlightColors
import 'package:legava/helpers/highlight/highlight_underline_painter.dart'; // HighlightUnderlinePainter
import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/ui/font/font_select_dialog.dart'; // FontSelectDialog
import 'package:legava/ui/highlight/highlight_rule_view_model.dart'; // highlightRuleListProvider
import 'package:legava/ui/widget/number/number_picker_dialog.dart'; // NumberPickerDialog
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/font_loader_service.dart'; // FontLoaderService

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

/// 由表单字段构造样式
///
/// 抽成顶层函数是为了**可测**：之前测试另写了一套构造逻辑，结果
/// `fillShape` 忘记接 UI（一直读 base.fillShape）这个 bug 完全没被覆盖到——
/// 测试用的是自己的代码，不是真实代码。
/// 现在对话框与测试共用同一份，接线漏了就会红。
///
/// 参数覆盖上游 HighlightStyleDialog 暴露的全部样式位：填充（含形状与胶囊
/// 边距）、下划线（线型/粗细/距离）、删除线、方框、着重号、阴影、字体、
/// 字号、字距、文字色、粗体、斜体。此前用不透传的 `base` 承载"未暴露的位"，
/// 现在没有未暴露的位了，故不再需要该参数。
HighlightStyle buildHighlightStyleFromForm({
  required int fill,
  required HighlightFillShape? fillShape,
  required int textColor,
  required bool bold,
  required bool italic,
  required HighlightUnderlineKind? underlineKind,
  required double underlineWidth,
  required double underlineDistance,
  required bool strike,
  required bool box,
  required bool emphasis,
  required double pillPaddingScale,
  required bool shadow,
  required double shadowRadius,
  required double shadowDx,
  required double shadowDy,
  required String fontPath,
  double? fontSize,
  double? letterSpacing,
  double? horizontalPadding,
}) => HighlightStyle(
  fill: fill,
  fillShape: fillShape,
  textColor: textColor,
  bold: bold,
  italic: italic,
  underline: underlineKind == null
      ? null
      : HighlightUnderline(
          kind: underlineKind,
          width: underlineWidth,
          distance: underlineDistance,
        ),
  strike: strike ? const HighlightDeco() : null,
  box: box ? const HighlightDeco() : null,
  emphasis: emphasis ? const HighlightDeco() : null,
  shadow: shadow
      ? HighlightShadow(radius: shadowRadius, dx: shadowDx, dy: shadowDy)
      : null,
  fontPath: fontPath,
  pillPaddingScale: pillPaddingScale,
  fontSize: fontSize,
  letterSpacing: letterSpacing,
  horizontalPadding: horizontalPadding,
);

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
  late double _underlineWidth;
  late double _underlineDistance;
  late bool _strike;
  late HighlightFillShape? _fillShape;
  late bool _box;
  late bool _emphasis;
  late double _pillPaddingScale;
  late bool _shadow;
  late double _shadowRadius;
  late double _shadowDx;
  late double _shadowDy;
  late String _fontPath;
  late double? _fontSize;
  late double? _letterSpacing;
  late double? _horizontalPadding;

  String? _error;

  bool get _isNew => widget.rule == null;

  @override
  void initState() {
    super.initState();
    final r = widget.rule;
    final s = r?.styleObj() ?? const HighlightStyle();

    _name = TextEditingController(text: r?.name ?? '');
    _pattern = CodeHighlightController(
      text: r?.pattern ?? '',
      applyLegadoPattern: true,
    );
    _scope = CodeHighlightController(
      text: r?.scope ?? '',
      applyLegadoPattern: true,
    );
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
    _underlineWidth = s.underline?.width ?? HighlightUnderline.defaultWidth;
    _underlineDistance =
        s.underline?.distance ?? HighlightUnderline.defaultDistance;
    _strike = s.strike != null;
    _fillShape = s.fillShape;
    _box = s.box != null;
    _emphasis = s.emphasis != null;
    _pillPaddingScale = s.resolvedPillPaddingScale;
    _shadow = s.shadow != null;
    _shadowRadius = s.shadow?.radius ?? HighlightShadow.defaultRadius;
    _shadowDx = s.shadow?.dx ?? HighlightShadow.defaultDx;
    _shadowDy = s.shadow?.dy ?? HighlightShadow.defaultDy;
    _fontPath = s.fontPath;
    // null 表示跟随全局阅读设置（与上游 `copy(fontSize = null)` 的"默认"一致）
    _fontSize = s.fontSize;
    _letterSpacing = s.letterSpacing;
    _horizontalPadding = s.horizontalPadding;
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

    rule.applyStyle(
      buildHighlightStyleFromForm(
        fill: _fill,
        fillShape: _fillShape,
        textColor: _textColor,
        bold: _bold,
        italic: _italic,
        underlineKind: _underlineKind,
        underlineWidth: _underlineWidth,
        underlineDistance: _underlineDistance,
        strike: _strike,
        box: _box,
        emphasis: _emphasis,
        pillPaddingScale: _pillPaddingScale,
        shadow: _shadow,
        shadowRadius: _shadowRadius,
        shadowDx: _shadowDx,
        shadowDy: _shadowDy,
        fontPath: _fontPath,
        fontSize: _fontSize,
        letterSpacing: _letterSpacing,
        horizontalPadding: _horizontalPadding,
      ),
    );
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
                labelText: AppI18n.t('highlight_rule_pattern'),
                suffixIcon: CodeFullscreenButton(
                  controller: _pattern,
                  title: AppI18n.t('highlight_rule_pattern'),
                ),
              ),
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
            // 下划线的粗细 / 距离（对应原项目 UnderlineEditDialog）
            // 上游是单独的下级对话框，这里内联在样式区：只有两个滑杆，
            // 多一层跳转没必要。范围与 HighlightUnderline 的 min/max 一致。
            if (_underlineKind != null) _buildUnderlineTune(),

            // 填充形状：决定背景色铺成什么样子（矩形/圆角/马克笔/半高/底衬/胶囊）
            _buildFillShapePicker(),
            // 胶囊边距只在胶囊形状下有意义，其余形状不显示以免误导
            if (_fillShape == HighlightFillShape.pill) _buildPillPadding(),
            // 阴影 / 发光（对应原项目 HighlightStyleDialog 的阴影通道）
            CheckboxListTile(
              title: Text(AppI18n.t('highlight_shadow')),
              value: _shadow,
              onChanged: (v) => setState(() => _shadow = v ?? false),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            if (_shadow) _buildShadowTune(),

            // 高亮字体（对应原项目 HighlightStyleDialog 的 FontSelectDialog）
            ListTile(
              title: Text(AppI18n.t('text_font')),
              subtitle: _fontPath.isEmpty
                  ? Text(AppI18n.t('no'))
                  : Text(
                      _fontPath.split(Platform.pathSeparator).last,
                      overflow: TextOverflow.ellipsis,
                    ),
              trailing: const Icon(Icons.chevron_right),
              dense: true,
              contentPadding: EdgeInsets.zero,
              onTap: _showFontSelect,
            ),

            // 字号（对应原项目 tvHighlightFontSize）
            _buildMetricTile(
              label: AppI18n.t('text_size'),
              value: _fontSize,
              format: (v) => v.round().toString(),
              onTap: _showFontSizePicker,
            ),
            // 字距（对应原项目 tvHighlightLetterSpacing）
            _buildMetricTile(
              label: AppI18n.t('text_letter_spacing'),
              value: _letterSpacing,
              format: (v) => '${(v * 100).round()}%',
              onTap: _showLetterSpacingPicker,
            ),
            _buildMetricTile(
              label: AppI18n.t('highlight_horizontal_padding'),
              value: _horizontalPadding,
              format: (v) => '${v.round()} dp',
              onTap: _showHorizontalPaddingPicker,
            ),

            // 填充预览：直接看效果，不用保存后进书里看
            _buildFillPreview(),

            Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    title: Text(AppI18n.t('highlight_box')),
                    value: _box,
                    onChanged: (v) => setState(() => _box = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                Expanded(
                  child: CheckboxListTile(
                    title: Text(AppI18n.t('highlight_emphasis')),
                    value: _emphasis,
                    onChanged: (v) => setState(() => _emphasis = v ?? false),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),

            const Divider(),
            TextField(
              controller: _scope,
              decoration: InputDecoration(
                labelText: AppI18n.t('highlight_rule_scope_hint'),
                suffixIcon: CodeFullscreenButton(
                  controller: _scope,
                  title: AppI18n.t('highlight_rule_scope_hint'),
                ),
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
        TextButton(onPressed: _save, child: Text(AppI18n.t('ok'))),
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
            if (allowNone) _swatch(0, selected, onPick, dashed: true),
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

  /// 填充形状选择（对应原项目 FillShape）
  ///
  /// 只有 6 个选项，**没有**额外的「未设置」项：`_fillShape` 为 null 表示用户
  /// 没设过，语义上等同矩形（见 [HighlightStyle.resolvedFillShape]），若也放
  /// 一个标签为「矩形」的 null 项，下拉里就会出现两个矩形。
  ///
  /// 因此这里把 null 归一成 rectangle 再交给 DropdownButton——它要求 value
  /// 必须是 items 之一，否则会抛断言错误。
  Widget _buildFillShapePicker() {
    return Row(
      children: [
        Text('${AppI18n.t('highlight_style')}：'),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButton<HighlightFillShape>(
            value: _fillShape ?? HighlightFillShape.rectangle,
            isExpanded: true,
            items: [
              for (final shape in HighlightFillShape.values)
                DropdownMenuItem<HighlightFillShape>(
                  value: shape,
                  child: Text(_fillShapeLabel(shape)),
                ),
            ],
            onChanged: (v) => setState(() => _fillShape = v),
          ),
        ),
      ],
    );
  }

  String _fillShapeLabel(HighlightFillShape shape) => switch (shape) {
    HighlightFillShape.rectangle => AppI18n.t('highlight_fill_rectangle'),
    HighlightFillShape.rounded => AppI18n.t('highlight_fill_rounded'),
    HighlightFillShape.marker => AppI18n.t('highlight_fill_marker'),
    HighlightFillShape.half => AppI18n.t('highlight_fill_half'),
    HighlightFillShape.baseline => AppI18n.t('highlight_fill_baseline'),
    HighlightFillShape.pill => AppI18n.t('highlight_fill_pill'),
  };

  /// 胶囊弧度边距（对应原项目 pillPaddingScale）
  ///
  /// 上游用百分比整数表示，这里换算成 0.25–2.0 的倍率；[HighlightStyle]
  /// 字号 / 字距这类"可以为默认值"的数值项
  ///
  /// [value] 为 null 表示跟随全局阅读设置，显示"默认"——对应上游
  /// `copy(fontSize = null)` 的"默认"按钮语义。
  Widget _buildMetricTile({
    required String label,
    required double? value,
    required String Function(double) format,
    required VoidCallback onTap,
  }) {
    return ListTile(
      title: Text(label),
      subtitle: Text(
        value == null ? AppI18n.t('btn_default_s') : format(value),
      ),
      trailing: const Icon(Icons.chevron_right),
      dense: true,
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
    );
  }

  /// 字号选择（对应原项目 tvHighlightFontSize Line 66-72）
  ///
  /// 上游范围 5–100；未设置（null）时跟随全局字号。
  void _showFontSizePicker() {
    final global = ReadBookConfig.durConfig.textSize.toDouble();
    NumberPickerDialog(context)
        .setMinValue(5)
        .setMaxValue(100)
        .setValue((_fontSize ?? global).round())
        .setCustomButton(AppI18n.t('btn_default_s'), () {
          setState(() => _fontSize = null);
        })
        .show((v) => setState(() => _fontSize = v.toDouble()));
  }

  /// 字距选择（对应原项目 tvHighlightLetterSpacing Line 73-80）
  ///
  /// 上游用 0–150 再 `it - 50` 映射成 -50%~100%；legava 的 NumberPickerDialog
  /// 不支持 setDisplayedValues，这里直接用 -50~100 的百分比值，等价且更直观。
  void _showLetterSpacingPicker() {
    final global = ReadBookConfig.durConfig.letterSpacing;
    NumberPickerDialog(context)
        .setMinValue(-50)
        .setMaxValue(100)
        .setValue(((_letterSpacing ?? global) * 100).round())
        .setCustomButton(AppI18n.t('btn_default_s'), () {
          setState(() => _letterSpacing = null);
        })
        .show((v) => setState(() => _letterSpacing = v / 100.0));
  }

  /// 独立左右边距（对应上游 tvHighlightHorizontalPadding）
  void _showHorizontalPaddingPicker() {
    NumberPickerDialog(context)
        .setMinValue(0)
        .setMaxValue(64)
        .setValue((_horizontalPadding ?? 0).round())
        .setCustomButton(AppI18n.t('btn_default_s'), () {
          setState(() => _horizontalPadding = null);
        })
        .show((v) => setState(() => _horizontalPadding = v.toDouble()));
  }

  /// 应用选中的字体（供 [_FontSelectCallback] 调用）
  ///
  /// 单独开一个公开方法，避免在类外访问 protected 的 [setState]。
  void applySelectedFont(String path) {
    setState(() => _fontPath = path);
  }

  /// 显示字体选择（对应原项目 HighlightStyleDialog 的 FontSelectDialog）
  void _showFontSelect() {
    unawaited(
      showModalBottomSheet(
        // 字体选择本身是 Dialog，不能用底部弹窗打开（否则 sheet 铺满全屏、
        // 点外部关不掉）；showDialog 默认点外部即可关闭
        context: context,
        builder: (_) => FontSelectDialog(callback: _FontSelectCallback(this)),
      ),
    );
  }

  /// 阴影的半径与偏移（对应原项目 ShadowEditDialog）
  ///
  /// 上游是单独的下级对话框，这里内联为三个滑杆。取值范围与
  /// [HighlightShadow.normalized] 的钳制一致（半径 0–10，横纵向 ±10）。
  Widget _buildShadowTune() {
    Widget slider(
      String label,
      double value,
      double min,
      double max,
      ValueChanged<double> onChanged,
    ) => Row(
      children: [
        SizedBox(width: 48, child: Text(label)),
        Expanded(
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: (max - min).round(),
            onChanged: onChanged,
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        slider(
          AppI18n.t('highlight_shadow_radius'),
          _shadowRadius,
          HighlightShadow.minRadius,
          HighlightShadow.maxRadius,
          (v) => setState(() => _shadowRadius = v),
        ),
        slider(
          AppI18n.t('highlight_shadow_offset_x'),
          _shadowDx,
          HighlightShadow.minOffset,
          HighlightShadow.maxOffset,
          (v) => setState(() => _shadowDx = v),
        ),
        slider(
          AppI18n.t('highlight_shadow_offset_y'),
          _shadowDy,
          HighlightShadow.minOffset,
          HighlightShadow.maxOffset,
          (v) => setState(() => _shadowDy = v),
        ),
      ],
    );
  }

  /// 下划线的粗细与距离（对应原项目 UnderlineEditDialog）
  ///
  /// 只在选中线型时出现 —— 没有下划线时这两个值无意义。
  Widget _buildUnderlineTune() {
    final widthKey = AppI18n.t('highlight_underline_width');
    final distanceKey = AppI18n.t('highlight_underline_distance');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${AppI18n.t('highlight_underline_adjust')}：'
          '$widthKey ${_underlineWidth.toStringAsFixed(1)}'
          ' · $distanceKey ${_underlineDistance.toStringAsFixed(1)}',
        ),
        Row(
          children: [
            SizedBox(width: 48, child: Text(widthKey)),
            Expanded(
              child: Slider(
                value: _underlineWidth,
                min: HighlightUnderline.minWidth,
                max: HighlightUnderline.maxWidth,
                divisions: 10,
                onChanged: (v) => setState(() => _underlineWidth = v),
              ),
            ),
          ],
        ),
        Row(
          children: [
            SizedBox(width: 48, child: Text(distanceKey)),
            Expanded(
              child: Slider(
                value: _underlineDistance,
                min: HighlightUnderline.minDistance,
                max: HighlightUnderline.maxDistance,
                divisions: 30,
                onChanged: (v) => setState(() => _underlineDistance = v),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 填充预览（对应原项目 HighlightFillPreviewDrawable）
  ///
  /// 用**真实绘制代码**（[HighlightFillPainter]）画出来：预览若另写一套形状 /
  /// 渐变 / 胶囊描边，迟早会和正文渲染漂移 —— 本项目已经在「排版预留 vs 绘制
  /// 位置」「波浪振幅 vs 预留」上踩过两次这种「两处各算一套」的坑，预览不该
  /// 成为第三处。
  ///
  /// 没有填充色时不显示（对应上游 `style.fill == 0` 时背景为 null）。
  Widget _buildFillPreview() {
    if (_fill == 0) return const SizedBox.shrink();
    // 预览必须带**完整**样式：此前只传了 fill/fillShape/pillPaddingScale，
    // 于是除了背景填充与文字色/粗体/斜体，其余样式（下划线、删除线、方框、
    // 着重号、阴影、字体、字号、字距）在预览里全都看不出效果。
    final style = HighlightStyle(
      fill: _fill,
      fillShape: _fillShape,
      pillPaddingScale: _pillPaddingScale,
      textColor: _textColor,
      bold: _bold,
      italic: _italic,
      underline: _underlineKind == null
          ? null
          : HighlightUnderline(
              kind: _underlineKind!,
              width: _underlineWidth,
              distance: _underlineDistance,
            ),
      strike: _strike ? const HighlightDeco() : null,
      box: _box ? const HighlightDeco() : null,
      emphasis: _emphasis ? const HighlightDeco() : null,
      shadow: _shadow
          ? HighlightShadow(radius: _shadowRadius, dx: _shadowDx, dy: _shadowDy)
          : null,
      horizontalPadding: _horizontalPadding,
      fontPath: _fontPath,
      fontSize: _fontSize,
      letterSpacing: _letterSpacing,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        height: 40,
        child: Stack(
          children: [
            // 必须单独给 CustomPaint 全尺寸：它一旦带 child，尺寸就以 child
            // （那行"示例"文字）为准，fillBand 按文字高度算出来只有一小条，
            // 填充画不满整行 —— 看起来就是"预览无效"。
            Positioned.fill(
              child: CustomPaint(painter: _FillPreviewPainter(style)),
            ),
            Center(
              child: Text(
                AppI18n.t('example'),
                // 与 painter 共用同一个样式函数：painter 按这同一份样式测量
                // 文字宽度来画填充与下划线，两边不一致会导致线画偏。
                style: previewTextStyleOf(style),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 内部已有同样的钳制，滑杆范围与之保持一致。
  Widget _buildPillPadding() {
    final percent = (_pillPaddingScale * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(I18nFmt.highlightPillPaddingValue(percent)),
        Slider(
          value: _pillPaddingScale,
          min: 0.25,
          max: 2,
          divisions: 7,
          onChanged: (v) => setState(() => _pillPaddingScale = v),
        ),
      ],
    );
  }

  String _underlineLabel(HighlightUnderlineKind kind) => switch (kind) {
    HighlightUnderlineKind.solid => AppI18n.t('highlight_underline_solid'),
    HighlightUnderlineKind.wavy => AppI18n.t('highlight_underline_wavy'),
    HighlightUnderlineKind.dashed => AppI18n.t('highlight_underline_dashed'),
    HighlightUnderlineKind.dotted => AppI18n.t('highlight_underline_dotted'),
    HighlightUnderlineKind.double => AppI18n.t('highlight_underline_double'),
    HighlightUnderlineKind.doubleDashed => AppI18n.t(
      'highlight_underline_double_dashed',
    ),
  };
}

/// 高亮字体选择回调（对应原项目 HighlightStyleDialog 实现
/// FontSelectDialog.CallBack）
class _FontSelectCallback implements FontSelectDialogCallback {
  final _HighlightRuleEditDialogState _dialog;

  _FontSelectCallback(this._dialog);

  @override
  String get curFontPath => _dialog._fontPath;

  @override
  void selectFont(String path) => _dialog.applySelectedFont(path);
}

/// 预览文字的样式
///
/// painter 与显示的 Text **共用这一个函数**：painter 要按文字实际宽度来画
/// 填充和下划线，两边样式若不一致，测量出的宽度就对不上，线会画偏。
///
/// 字距换算与正文 [_mergeStyle] 一致（比例 × 字号 = 逻辑像素），否则预览里
/// 的字距和书里一样看不出来。
TextStyle previewTextStyleOf(HighlightStyle style) => TextStyle(
  fontSize: style.resolvedFontSize ?? 16,
  color: style.textColor != 0 ? Color(style.textColor) : null,
  fontWeight: style.bold ? FontWeight.bold : null,
  fontStyle: style.italic ? FontStyle.italic : null,
  letterSpacing: style.resolvedLetterSpacing == null
      ? null
      : style.resolvedLetterSpacing! * (style.resolvedFontSize ?? 16),
  fontFamily: style.fontPath.isEmpty
      ? null
      : FontLoaderService().getFontFamily(style.fontPath),
  // 删除线：与正文渲染一致，走 Flutter 的 lineThrough
  decoration: style.strike != null ? TextDecoration.lineThrough : null,
  shadows: style.shadow == null
      ? null
      : [
          Shadow(
            color: Color(style.shadow!.color),
            blurRadius: style.shadow!.radius,
            offset: Offset(style.shadow!.dx, style.shadow!.dy),
          ),
        ],
);

/// 填充预览的绘制（对应原项目 HighlightFillPreviewDrawable）
///
/// 与正文渲染共用 [HighlightFillPainter]，所以预览里看到的形状、渐变、胶囊
/// 描边就是书里实际的效果，不会漂移。
class _FillPreviewPainter extends CustomPainter {
  const _FillPreviewPainter(this.style);

  final HighlightStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    // 量出"示例"文字的实际横向范围：填充与下划线都只覆盖文字本身，不贯穿
    // 整行 —— 与书里"只标注命中范围"的表现一致。
    final textStyle = previewTextStyleOf(style);
    final tp = TextPainter(
      text: TextSpan(text: AppI18n.t('example'), style: textStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final left = (size.width - tp.width) / 2;
    final right = left + tp.width;

    final textSize = textStyle.fontSize ?? 16;
    final height = size.height;
    // 对应原项目：baseline = height / 2 + GLYPH_BOX_CENTER_RATIO * textSize
    final baseline =
        height / 2 + HighlightGeometry.glyphBoxCenterRatio * textSize;

    if (style.fill != 0) {
      final shape = style.resolvedFillShape;
      final band = HighlightGeometry.fillBand(
        baseline,
        textSize,
        height,
        shape,
        1.0, // 预览尺寸本身就是逻辑像素，不需要 dp→px
      );
      HighlightFillPainter.drawFillRun(
        canvas,
        Paint()..style = PaintingStyle.fill,
        left: left,
        right: right,
        top: band.top,
        bottom: band.bottom,
        fill: style.fill,
        shape: shape,
        pillPaddingScale: style.resolvedPillPaddingScale,
        horizontalPadding: style.resolvedHorizontalPadding,
        density: 1.0,
        inkTop: baseline - textSize * 0.5,
        inkBottom: baseline + textSize * 0.5,
        // 预览没有逐字数据：整段当成一个「字」，端头半径不收缩
        charLefts: <double>[left],
        charRights: <double>[right],
        nonTextColumns: const [],
      );
    }

    // 下划线：与正文渲染**共用** HighlightUnderlinePainter —— 线型、波浪采样、
    // 双线居中都是同一份代码，预览里的波浪线就是书里的波浪线。
    final underline = style.underline;
    if (underline != null && underline.width > 0) {
      final geometry = ChapterProvider.underlineGeometryOf(underline);
      // TextPainter 拿不到字体度量，descent 用字号比例近似（典型字体约 0.25）
      final descent = textSize * 0.25;
      final y = baseline + descent + underline.distance + geometry.$1;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = underline.width
        ..color = Color(
          underline.color != 0
              ? underline.color
              : (style.textColor != 0 ? style.textColor : 0xFF000000),
        );
      HighlightUnderlinePainter.drawKind(
        canvas,
        paint,
        left: left,
        right: right,
        y: y,
        underline: underline,
        density: 1.0,
        amplitude: ChapterProvider.underlineAmplitudeOf(underline),
      );
    }

    // 方框（对应原项目 drawRun 的 box 部分）：1.5dp 描边矩形，围住字形盒。
    // 与正文共用 HighlightDecoPainter，线宽与内缩量一致。
    final box = style.box;
    if (box != null) {
      // 预览拿不到字体度量，字形盒用字号比例近似（ascent 为负）
      HighlightDecoPainter.drawBox(
        canvas,
        left: left,
        right: right,
        top: baseline - textSize * 0.8,
        bottom: baseline + textSize * 0.2,
        color: box.color != 0 ? box.color : 0xFF9E9E9E,
        density: 1.0,
      );
    }

    // 着重号（对应原项目 drawEmphasis）：逐字一个圆点，画在行底部
    final emphasis = style.emphasis;
    if (emphasis != null) {
      const radius = 1.6;
      final cy = height - radius - 0.5;
      final centers = <double>[];
      final text = AppI18n.t('example');
      for (var i = 0; i < text.length; i++) {
        for (final b in tp.getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1),
        )) {
          centers.add(left + (b.left + b.right) / 2);
        }
      }
      HighlightDecoPainter.drawEmphasis(
        canvas,
        centers: centers,
        cy: cy,
        radius: radius,
        color: emphasis.color != 0 ? emphasis.color : 0xFF9E9E9E,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FillPreviewPainter oldDelegate) =>
      oldDelegate.style != style;
}
