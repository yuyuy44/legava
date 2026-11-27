/// 编辑替换规则页面 - 对应原 Android 项目的 ReplaceEditActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';
import 'package:legava/ui/widget/keyboard/keyboard_tool_pop.dart';
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'replace_edit_view_model.dart';
import 'replace_preview_dialog.dart'; // ReplacePreviewDialog

import 'package:legava/utils/app_toast.dart';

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

class _ReplaceEditActivityState extends ConsumerState<ReplaceEditActivity>
    implements KeyboardToolCallback {
  final _formKey = GlobalKey<FormState>();
  final FocusNode _currentFocusNode = FocusNode();
  String? _activeFieldKey;
  late TextEditingController _nameController;
  late TextEditingController _groupController;
  late TextEditingController _patternController;
  late TextEditingController _replacementController;
  late TextEditingController _scopeController;
  late TextEditingController _excludeScopeController;
  late TextEditingController _timeoutController;

  bool _isRegex = false;
  bool _scopeTitle = false;

  /// 作用域：书源（对应原项目 `cb_scope_source`，默认 false）
  ///
  /// 导入书源时只有它为 true 的规则才会被应用（见
  /// `BookSourceImport` 的 `matchesSourceImport`）。
  bool _scopeSource = false;
  bool _scopeContent = true; // 对应原项目布局 checked="true"

  /// 最近一次填表所用的规则实例，避免重复覆盖用户输入
  ReplaceRule? _lastLoadedRule;

  /// 填表完成后的初始快照，用于判断是否有未保存改动
  String? _initialName;
  String? _initialGroup;
  String? _initialPattern;
  String? _initialReplacement;
  String? _initialScope;
  String? _initialExcludeScope;
  String? _initialTimeout;
  bool? _initialIsRegex;
  bool? _initialScopeTitle;
  bool? _initialScopeSource;
  bool? _initialScopeContent;

  /// 是否存在未保存的改动
  bool get _hasChanges {
    // 规则尚未加载完成时无从比较，视为无改动
    if (_initialName == null) return false;
    return _nameController.text != _initialName ||
        _groupController.text != _initialGroup ||
        _patternController.text != _initialPattern ||
        _replacementController.text != _initialReplacement ||
        _scopeController.text != _initialScope ||
        _excludeScopeController.text != _initialExcludeScope ||
        _timeoutController.text != _initialTimeout ||
        _isRegex != _initialIsRegex ||
        _scopeTitle != _initialScopeTitle ||
        _scopeSource != _initialScopeSource ||
        _scopeContent != _initialScopeContent;
  }

  /// 作用域复选框（勾选框 + 文案，点文字也能切换）
  Widget _scopeCheckbox(
    BuildContext context, {
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
          Text(label.getString(context)),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _groupController = TextEditingController();
    _patternController = CodeHighlightController(
      applyLegadoPattern: true,
      applyJsPattern: true,
    );
    _replacementController = CodeHighlightController(
      applyLegadoPattern: true,
      applyJsPattern: true,
    );
    _scopeController = CodeHighlightController(applyLegadoPattern: true);
    _excludeScopeController = CodeHighlightController(applyLegadoPattern: true);
    _timeoutController = TextEditingController(text: '3000');

    // 加载数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref
            .read(replaceEditViewModelProvider(widget.id).notifier)
            .initData(
              pattern: widget.pattern,
              isRegex: widget.isRegex,
              scope: widget.scope,
            ),
      );
    });
  }

  @override
  void dispose() {
    _currentFocusNode.dispose();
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
    final state = ref.watch(replaceEditViewModelProvider(widget.id));

    // 监听规则变化并更新表单
    //
    // 原先此处没有「是否已初始化」的守卫，每次 rebuild 都会把各 TextField
    // 重置回 rule 的当前值 —— 任何触发重建的操作（例如切换「正则」开关）
    // 都会静默丢弃用户尚未保存的输入。改为仅当 rule 实例真正变化时才填充。
    if (state.rule != null && !identical(_lastLoadedRule, state.rule)) {
      final rule = state.rule!;
      _lastLoadedRule = rule;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _updateForm(rule);
      });
    }

    return PopScope(
      // 有未保存改动时先拦截返回，避免误触丢失编辑内容
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          unawaited(_showExitConfirmDialog());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('replace_rule_edit'.getString(context)),
          actions: [
            // 预览（手动替换）：样例文本试跑规则（对应上游 ReplacePreview）
            IconButton(
              icon: const Icon(Icons.play_circle_outline),
              tooltip: 'replace_preview'.getString(context),
              onPressed: () => unawaited(_showPreviewDialog()),
            ),
            // 保存按钮（对应原项目 menu_save, showAsAction="always"）
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: () => _saveRule(),
            ),
            PopupMenuButton<String>(
              onSelected: _onMenuSelected,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'copy',
                  child: Text('copy_rule_label'.getString(context)),
                ), // 对应原项目 menu_copy_rule
                PopupMenuItem(
                  value: 'paste',
                  child: Text('paste_rule'.getString(context)),
                ), // 对应原项目 menu_paste_rule
              ],
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TextFormField(
                      controller: _nameController,
                      onTap: () => _activeFieldKey = 'name',
                      decoration: InputDecoration(
                        labelText: 'replace_rule_summary_label'.getString(
                          context,
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'please_input_name'.getString(context);
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _groupController,
                      onTap: () => _activeFieldKey = 'group',
                      decoration: InputDecoration(
                        labelText: 'group'.getString(context),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _patternController,
                      onTap: () => _activeFieldKey = 'pattern',
                      decoration: InputDecoration(
                        labelText: 'replace_rule'.getString(context),
                        suffixIcon: CodeFullscreenButton(
                          controller: _patternController,
                          title: 'replace_rule'.getString(context),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'please_input_replace_rule'.getString(context);
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    // 对应原项目：cb_use_regex + iv_help 同一行
                    Row(
                      children: [
                        Checkbox(
                          value: _isRegex,
                          onChanged: (value) {
                            setState(() {
                              _isRegex = value ?? false;
                            });
                          },
                        ),
                        Text('use_regex'.getString(context)),
                        const SizedBox(width: 8),
                        // 对应原项目 iv_help 帮助图标
                        IconButton(
                          icon: const Icon(Icons.help_outline, size: 20),
                          tooltip: 'regex_help'.getString(context),
                          onPressed: () => _showRegexHelp(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _replacementController,
                      onTap: () => _activeFieldKey = 'replacement',
                      decoration: InputDecoration(
                        labelText: 'replace_to'.getString(context),
                        suffixIcon: CodeFullscreenButton(
                          controller: _replacementController,
                          title: 'replace_to'.getString(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // 对应原项目 cb_scope_title / cb_scope_source /
                    // cb_scope_content 三个复选框（顺序也照抄）。
                    // 用 Wrap 而不是 Row：三项加文字在窄屏上会溢出。
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _scopeCheckbox(
                          context,
                          label: 'scope_title',
                          value: _scopeTitle,
                          onChanged: (value) {
                            setState(() {
                              _scopeTitle = value;
                            });
                          },
                        ),
                        _scopeCheckbox(
                          context,
                          label: 'scope_source',
                          value: _scopeSource,
                          onChanged: (value) {
                            setState(() {
                              _scopeSource = value;
                            });
                          },
                        ),
                        _scopeCheckbox(
                          context,
                          label: 'scope_content',
                          value: _scopeContent,
                          onChanged: (value) {
                            setState(() {
                              _scopeContent = value;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _scopeController,
                      onTap: () => _activeFieldKey = 'scope',
                      decoration: InputDecoration(
                        labelText: 'replace_scope'.getString(context),
                        suffixIcon: CodeFullscreenButton(
                          controller: _scopeController,
                          title: 'replace_scope'.getString(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _excludeScopeController,
                      onTap: () => _activeFieldKey = 'excludeScope',
                      decoration: InputDecoration(
                        labelText: 'replace_exclude_scope'.getString(context),
                        suffixIcon: CodeFullscreenButton(
                          controller: _excludeScopeController,
                          title: 'replace_exclude_scope'.getString(context),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _timeoutController,
                      onTap: () => _activeFieldKey = 'timeout',
                      decoration: InputDecoration(
                        labelText: 'timeout_millisecond'.getString(context),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                    if (state.error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        state.error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
              // 软键盘辅助工具（对应原项目 softKeyboardTool）
              KeyboardToolPop(callback: this),
            ],
          ),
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
    _scopeSource = rule.scopeSource;
    _scopeContent = rule.scopeContent;

    // 记录初始快照，供返回时判断是否有未保存改动
    _initialName = _nameController.text;
    _initialGroup = _groupController.text;
    _initialPattern = _patternController.text;
    _initialReplacement = _replacementController.text;
    _initialScope = _scopeController.text;
    _initialExcludeScope = _excludeScopeController.text;
    _initialTimeout = _timeoutController.text;
    _initialIsRegex = _isRegex;
    _initialScopeTitle = _scopeTitle;
    _initialScopeSource = _scopeSource;
    _initialScopeContent = _scopeContent;
  }

  /// 有未保存改动时返回键的确认（与书源编辑页行为一致）
  Future<void> _showExitConfirmDialog() async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('exit')),
        content: Text(AppI18n.t('exit_no_save')),
        actions: [
          // "否" - 退出页面
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(AppI18n.t('no')),
          ),
          // "是" - 留下继续编辑
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(AppI18n.t('yes')),
          ),
        ],
      ),
    );

    if (shouldExit == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 保存规则
  Future<void> _saveRule() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final rule =
        ref.read(replaceEditViewModelProvider(widget.id)).rule ?? ReplaceRule();
    rule.name = _nameController.text;
    rule.group = _groupController.text;
    rule.pattern = _patternController.text;
    rule.isRegex = _isRegex;
    rule.replacement = _replacementController.text;
    rule.scopeTitle = _scopeTitle;
    rule.scopeSource = _scopeSource;
    rule.scopeContent = _scopeContent;
    rule.scope = _scopeController.text;
    rule.excludeScope = _excludeScopeController.text;
    rule.timeoutMillisecond = int.tryParse(_timeoutController.text) ?? 3000;

    final success = await ref
        .read(replaceEditViewModelProvider(widget.id).notifier)
        .save(rule);

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  /// 预览对话框（手动替换，对应上游 ReplacePreview）
  ///
  /// 用当前编辑中的规则试跑样例文本，展示替换前/后；
  /// 规则未启用时给出提示（与自动替换开关联动：预览不影响已保存状态）。
  Future<void> _showPreviewDialog() async {
    final rule = ReplaceRule(
      pattern: _patternController.text,
      replacement: _replacementController.text,
      isRegex: _isRegex,
      scopeTitle: _scopeTitle,
      scopeSource: _scopeSource,
      scopeContent: _scopeContent,
      isEnabled:
          ref.read(replaceEditViewModelProvider(widget.id)).rule?.isEnabled ??
          true,
      timeoutMillisecond: int.tryParse(_timeoutController.text) ?? 3000,
    );
    if (rule.pattern.isEmpty) {
      AppToast.showMessage('please_input_replace_rule'.getString(context));
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => ReplacePreviewDialog(rule: rule),
    );
  }

  /// 菜单选择处理（对应原项目 ReplaceEditActivity.onCompatOptionsItemSelected Line 70-83）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'copy':
        // 复制规则到剪贴板（对应原项目 Line 77）
        final rule = ref.read(replaceEditViewModelProvider(widget.id)).rule;
        if (rule == null) {
          if (!mounted) return;
          AppToast.showMessage('no_rule_to_copy'.getString(context));
          return;
        }

        // 序列化为 JSON（对应原项目 GSON.toJson）
        final jsonStr = jsonEncode(rule.toJson());
        await Clipboard.setData(ClipboardData(text: jsonStr));

        if (!mounted) return;
        AppToast.showMessage('copy_success'.getString(context));
        break;

      case 'paste':
        // 从剪贴板粘贴规则（对应原项目 Line 78-80）
        final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
        final clipboardText = clipboardData?.text?.trim();

        if (!mounted) return;

        if (clipboardText == null || clipboardText.isEmpty) {
          AppToast.showMessage('clipboard_empty'.getString(context));
          return;
        }

        // 调用 ViewModel 的 pasteRule 方法
        await ref
            .read(replaceEditViewModelProvider(widget.id).notifier)
            .pasteRule(clipboardText);

        if (!mounted) return;

        // 检查是否成功
        final state = ref.read(replaceEditViewModelProvider(widget.id));
        if (state.error != null) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.error!)));
        } else {
          AppToast.showMessage('paste_success'.getString(context));
        }
        break;
    }
  }

  /// 显示正则帮助（对应原项目 ReplaceEditActivity.helpActions 中的"正则教程"）
  void _showRegexHelp() {
    try {
      unawaited(
        rootBundle.loadString('assets/web/help/md/regexHelp.md').then((mdText) {
          if (!mounted) return;
          unawaited(
            showDialog(
              context: context,
              builder: (context) => TextDialog(
                title: 'regex_help'.getString(context),
                content: mdText,
                mode: TextDialogMode.md,
              ),
            ),
          );
        }),
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.loadHelpFailed(e));
    }
  }

  // ==================== KeyboardToolCallback 实现 ====================

  /// 帮助动作列表（对应原项目 ReplaceEditActivity.helpActions）
  @override
  List<KeyboardHelpAction> helpActions() {
    return [
      KeyboardHelpAction(
        label: 'help_action_regex_tutorial'.getString(context),
        value: 'regexHelp',
      ),
    ];
  }

  /// 帮助动作选择回调（对应原项目 ReplaceEditActivity.onHelpActionSelect）
  @override
  void onHelpActionSelect(String action) {
    switch (action) {
      case 'regexHelp':
        _showRegexHelp();
    }
  }

  /// 在当前焦点输入框光标位置插入文本（对应原项目 ReplaceEditActivity.sendText）
  @override
  void sendText(String text) {
    if (text.isEmpty) return;
    final activeKey = _activeFieldKey;
    if (activeKey == null) return;

    final controller = _getControllerByKey(activeKey);
    if (controller != null) {
      final selection = controller.selection;
      final currentText = controller.text;
      if (selection.isValid) {
        final newText = currentText.replaceRange(
          selection.start,
          selection.end,
          text,
        );
        controller.text = newText;
        controller.selection = TextSelection.collapsed(
          offset: selection.start + text.length,
        );
      } else {
        controller.text = currentText + text;
        controller.selection = TextSelection.collapsed(
          offset: controller.text.length,
        );
      }
    }
  }

  /// 根据字段 key 获取对应的 TextEditingController
  TextEditingController? _getControllerByKey(String key) {
    switch (key) {
      case 'name':
        return _nameController;
      case 'group':
        return _groupController;
      case 'pattern':
        return _patternController;
      case 'replacement':
        return _replacementController;
      case 'scope':
        return _scopeController;
      case 'excludeScope':
        return _excludeScopeController;
      case 'timeout':
        return _timeoutController;
      default:
        return null;
    }
  }
}
