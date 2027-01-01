/// 定时任务编辑页 - 对应原项目 ui/autoTask/AutoTaskEditActivity.kt
///
/// 功能（对齐上游）：
/// - 名称 / Cron（校验）/ 注释 / 动作脚本
/// - 登录字段（loginUrl/loginUi/loginCheckJs，默认折叠）
/// - 脚本全屏编辑
/// - 未保存退出提示（对应上游退出确认）
library;

import 'package:legava/ui/widget/safe_fab_location.dart';

import 'dart:async';

import 'package:code_forge/code_forge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:legava/utils/json_extensions.dart';

import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/models/auto_task/auto_task.dart';
import 'package:legava/models/auto_task/cron_schedule.dart';
import 'package:legava/ui/widget/code/code_view.dart';
import 'package:legava/ui/widget/code/code_highlight_controller.dart';
import 'package:legava/ui/widget/code/code_fullscreen_button.dart';
import 'package:legava/utils/app_i18n.dart';

import 'auto_task_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 定时任务编辑页
class AutoTaskEditPage extends ConsumerStatefulWidget {
  /// 编辑的任务；null 表示新建
  final AutoTaskRule? task;

  const AutoTaskEditPage({super.key, this.task});

  @override
  ConsumerState<AutoTaskEditPage> createState() => _AutoTaskEditPageState();
}

class _AutoTaskEditPageState extends ConsumerState<AutoTaskEditPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _cronController = TextEditingController();
  final _commentController = TextEditingController();
  final _headerController = TextEditingController();
  final _jsLibController = TextEditingController();
  final _concurrentRateController = TextEditingController();
  final _loginUrlController = TextEditingController();
  final _loginUiController = CodeHighlightController(
    applyJsonPattern: true,
    applyJsPattern: true,
  );
  final _loginCheckJsController = CodeHighlightController(
    applyLegadoPattern: true,
    applyJsPattern: true,
  );

  /// 脚本编辑器
  final _scriptKey = GlobalKey<CodeViewState>();
  final CodeForgeController _scriptController = CodeForgeController();

  /// 全屏编辑回填的脚本（优先于编辑器内部文本）
  String? _scriptOverride;

  /// 回填时使用的新 GlobalKey（强制重建 CodeView 以加载新文本）
  GlobalKey<CodeViewState>? _scriptOverrideKey;
  String _initialScript = '';
  bool _saving = false;
  bool _enabledCookieJar = true;

  bool get _isNew => widget.task == null;

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _nameController.text = task?.name ?? '';
    _cronController.text = task?.cron ?? AutoTask.defaultCron;
    _commentController.text = task?.comment ?? '';
    _headerController.text = task?.header ?? '';
    _jsLibController.text = task?.jsLib ?? '';
    _concurrentRateController.text = task?.concurrentRate ?? '';
    _enabledCookieJar = task?.enabledCookieJar ?? true;
    _loginUrlController.text = task?.loginUrl ?? '';
    _loginUiController.text = task?.loginUi ?? '';
    _loginCheckJsController.text = task?.loginCheckJs ?? '';
    _initialScript = task?.script ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cronController.dispose();
    _commentController.dispose();
    _headerController.dispose();
    _jsLibController.dispose();
    _concurrentRateController.dispose();
    _loginUrlController.dispose();
    _loginUiController.dispose();
    _loginCheckJsController.dispose();
    _scriptController.dispose();
    super.dispose();
  }

  String get _currentScript =>
      _scriptOverride ?? _scriptKey.currentState?.getText() ?? _initialScript;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasUnsavedChanges(),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        unawaited(_confirmExit());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _isNew ? AppI18n.t('auto_task_add') : AppI18n.t('auto_task_edit'),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.fullscreen),
              tooltip: AppI18n.t('auto_task_fullscreen_edit'),
              onPressed: _openFullscreenScriptEditor,
            ),
            // 上游 menu_copy_rule / menu_paste_rule
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: AppI18n.t('more_options'),
              onSelected: (value) =>
                  unawaited(value == 'copy' ? _copyRule() : _pasteRule()),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'copy',
                  child: Text(AppI18n.t('copy_rule')),
                ),
                PopupMenuItem(
                  value: 'paste',
                  child: Text(AppI18n.t('paste_rule')),
                ),
              ],
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: AppI18n.t('name'),
                  hintText: AppI18n.t('auto_task_name_hint'),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cronController,
                decoration: InputDecoration(
                  labelText: AppI18n.t('auto_task_cron'),
                  hintText: AppI18n.t('auto_task_cron_hint'),
                  helperText: AppI18n.t('auto_task_cron_helper'),
                  errorText: _cronError(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _commentController,
                decoration: InputDecoration(labelText: AppI18n.t('comment')),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              Text(
                AppI18n.t('auto_task_script'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 220,
                child: CodeView(
                  key: _scriptOverrideKey ?? _scriptKey,
                  text: _scriptOverride ?? _initialScript,
                  controller: _scriptController,
                  enableSyntaxHighlight: true,
                  enableAutoIndent: true,
                ),
              ),
              const SizedBox(height: 8),
              // 上游 AutoTaskEditActivity 的请求头/共享 JS 库/并发率/CookieJar
              ExpansionTile(
                title: Text(AppI18n.t('auto_task_advanced')),
                initiallyExpanded: _hasAdvancedFields(),
                children: [
                  TextFormField(
                    controller: _headerController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('auto_task_header'),
                    ),
                    maxLines: 2,
                  ),
                  TextFormField(
                    controller: _jsLibController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('auto_task_js_lib'),
                    ),
                  ),
                  TextFormField(
                    controller: _concurrentRateController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('auto_task_concurrent_rate'),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(AppI18n.t('auto_task_cookie_jar')),
                    value: _enabledCookieJar,
                    onChanged: (value) =>
                        setState(() => _enabledCookieJar = value),
                  ),
                ],
              ),
              ExpansionTile(
                title: Text(AppI18n.t('login')),
                initiallyExpanded: _isNew ? false : _hasLoginFields(),
                children: [
                  TextFormField(
                    controller: _loginUrlController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('login_url'),
                    ),
                  ),
                  TextFormField(
                    controller: _loginUiController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('login_ui'),
                      suffixIcon: CodeFullscreenButton(
                        controller: _loginUiController,
                        title: AppI18n.t('login_ui'),
                      ),
                    ),
                    maxLines: 3,
                  ),
                  TextFormField(
                    controller: _loginCheckJsController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('login_check_js'),
                      suffixIcon: CodeFullscreenButton(
                        controller: _loginCheckJsController,
                        title: AppI18n.t('login_check_js'),
                      ),
                    ),
                    maxLines: 3,
                  ),
                ],
              ),
            ],
          ),
        ),
        floatingActionButtonLocation: const SafeFabLocation(),
        floatingActionButton: FloatingActionButton(
          onPressed: _saving ? null : () => unawaited(_save()),
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check),
        ),
      ),
    );
  }

  bool _hasAdvancedFields() {
    final task = widget.task;
    if (task == null) return false;
    return (task.header ?? '').isNotEmpty ||
        (task.jsLib ?? '').isNotEmpty ||
        (task.concurrentRate ?? '').isNotEmpty ||
        task.enabledCookieJar != true;
  }

  bool _hasLoginFields() {
    final task = widget.task;
    if (task == null) return false;
    return (task.loginUrl ?? '').isNotEmpty ||
        (task.loginUi ?? '').isNotEmpty ||
        (task.loginCheckJs ?? '').isNotEmpty;
  }

  String? _cronError() {
    final cron = _cronController.text.trim();
    if (cron.isEmpty) return AppI18n.t('auto_task_cron_empty');
    if (CronSchedule.parse(cron) == null) {
      return AppI18n.t('auto_task_cron_invalid');
    }
    return null;
  }

  bool _hasUnsavedChanges() {
    final task = widget.task;
    return _nameController.text != (task?.name ?? '') ||
        _cronController.text.trim() != (task?.cron ?? AutoTask.defaultCron) ||
        _commentController.text != (task?.comment ?? '') ||
        _headerController.text != (task?.header ?? '') ||
        _jsLibController.text != (task?.jsLib ?? '') ||
        _concurrentRateController.text != (task?.concurrentRate ?? '') ||
        _enabledCookieJar != (task?.enabledCookieJar ?? true) ||
        _currentScript.trim() != _initialScript.trim() ||
        _loginUrlController.text != (task?.loginUrl ?? '') ||
        _loginUiController.text != (task?.loginUi ?? '') ||
        _loginCheckJsController.text != (task?.loginCheckJs ?? '');
  }

  Future<void> _confirmExit() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('auto_task_unsaved_title')),
        content: Text(AppI18n.t('auto_task_unsaved_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    if (result == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 当前编辑框内容构成的规则草稿（保存/复制共用）
  AutoTaskRule _buildDraftRule() => AutoTaskRule(
    id: widget.task?.id,
    name: _nameController.text.trim(),
    enable: widget.task?.enable ?? true,
    cron: _cronController.text.trim(),
    loginUrl: _emptyToNull(_loginUrlController.text),
    loginUi: _emptyToNull(_loginUiController.text),
    loginCheckJs: _emptyToNull(_loginCheckJsController.text),
    comment: _emptyToNull(_commentController.text),
    header: _emptyToNull(_headerController.text),
    jsLib: _emptyToNull(_jsLibController.text),
    concurrentRate: _emptyToNull(_concurrentRateController.text),
    enabledCookieJar: _enabledCookieJar,
    script: _currentScript.trim(),
  );

  /// 复制规则为 JSON 到剪贴板（对应上游 AutoTaskEditActivity.copyRule）
  Future<void> _copyRule() async {
    if (_isNew) {
      if (mounted) AppToast.showMessage(AppI18n.t('loading'));
      return;
    }
    try {
      await Clipboard.setData(
        ClipboardData(text: AutoTask.exportJson([_buildDraftRule()])),
      );
      if (mounted) AppToast.showMessage(AppI18n.t('copy_complete'));
    } catch (e) {
      if (mounted) AppToast.showMessage('${AppI18n.t('error')}: $e');
    }
  }

  /// 从剪贴板粘贴规则（对应上游 AutoTaskEditActivity.pasteRule）
  Future<void> _pasteRule() async {
    if (_isNew) {
      if (mounted) AppToast.showMessage(AppI18n.t('loading'));
      return;
    }
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text == null || text.isEmpty) {
        if (mounted) AppToast.showMessage(AppI18n.t('wrong_format'));
        return;
      }
      final decoded = await JsonExtensions.decodeInIsolate(text);
      Map<String, dynamic>? map;
      if (decoded is Map<String, dynamic>) {
        map = decoded;
      } else if (decoded is List && decoded.length == 1) {
        map = decoded.first is Map<String, dynamic>
            ? decoded.first as Map<String, dynamic>
            : null;
      }
      if (map == null) {
        if (mounted) AppToast.showMessage(AppI18n.t('wrong_format'));
        return;
      }
      final pasted = AutoTaskRule.fromJson(map);
      if (!mounted) return;
      setState(() {
        _nameController.text = pasted.name;
        _cronController.text = pasted.cron ?? AutoTask.defaultCron;
        _commentController.text = pasted.comment ?? '';
        _headerController.text = pasted.header ?? '';
        _jsLibController.text = pasted.jsLib ?? '';
        _concurrentRateController.text = pasted.concurrentRate ?? '';
        _enabledCookieJar = pasted.enabledCookieJar;
        _loginUrlController.text = pasted.loginUrl ?? '';
        _loginUiController.text = pasted.loginUi ?? '';
        _loginCheckJsController.text = pasted.loginCheckJs ?? '';
        _scriptController.text = pasted.script;
        _scriptOverride = pasted.script;
        _scriptOverrideKey = GlobalKey<CodeViewState>();
      });
    } catch (e) {
      if (mounted) AppToast.showMessage(AppI18n.t('wrong_format'));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    final cron = _cronController.text.trim();
    if (cron.isEmpty || CronSchedule.parse(cron) == null) {
      AppToast.showMessage(AppI18n.t('auto_task_cron_invalid'));
      return;
    }
    setState(() => _saving = true);
    try {
      final rule = _buildDraftRule();
      await ref.read(autoTaskManageProvider.notifier).save(rule);
      if (!mounted) return;
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _emptyToNull(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// 全屏脚本编辑（对应上游全屏编辑器）
  Future<void> _openFullscreenScriptEditor() async {
    final controller = CodeHighlightController(
      text: _currentScript,
      applyLegadoPattern: true,
      applyJsPattern: true,
    );
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Scaffold(
        appBar: AppBar(
          title: Text(AppI18n.t('auto_task_script')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text),
              child: Text(AppI18n.t('ok')),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(8),
          child: CodeView(
            text: controller.text,
            enableSyntaxHighlight: true,
            enableAutoIndent: true,
          ),
        ),
      ),
    );
    controller.dispose();
    if (result == null || !mounted) return;
    // 全屏编辑结果回填（新 GlobalKey 强制重建 CodeView 加载新文本）
    _scriptOverride = result;
    _scriptOverrideKey = GlobalKey<CodeViewState>();
    setState(() {});
  }
}
