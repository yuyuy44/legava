/// 替换预览对话框 - ReplaceEditActivity 的替换预览
///
/// 左侧输入样例文本，右侧实时展示替换结果；同时显示规则的生效范围
/// （标题/正文）与"未启用"提示，便于保存前确认。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'package:legava/data/entities/replace_rule.dart';
import 'package:legava/helpers/config/replace_preview_config.dart';
import 'package:legava/models/replace/replace_preview.dart';
import 'package:legava/utils/app_i18n.dart';

/// 替换预览对话框
class ReplacePreviewDialog extends StatefulWidget {
  /// 待预览的规则（使用编辑页当前输入，不必已保存）
  final ReplaceRule rule;

  const ReplacePreviewDialog({super.key, required this.rule});

  @override
  State<ReplacePreviewDialog> createState() => _ReplacePreviewDialogState();
}

class _ReplacePreviewDialogState extends State<ReplacePreviewDialog> {
  final TextEditingController _sampleController = TextEditingController();

  String? _result;
  String? _errorKey;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    // 优先恢复上次编辑的示例（对应ReplacePreviewConfig.sample），
    // 没有才用默认样例，降低试跑门槛。
    unawaited(_loadSample());
  }

  Future<void> _loadSample() async {
    final saved = widget.rule.id > 0
        ? await ReplacePreviewConfig.sample(widget.rule.id)
        : '';
    if (!mounted) return;
    _sampleController.text = saved.isNotEmpty
        ? saved
        : AppI18n.t('replace_preview_sample_default');
    unawaited(_run());
  }

  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    // 预览对话框里输入的样例就是该规则的持久示例
    // 退出时保存，备份/恢复才能带上。
    if (widget.rule.id > 0) {
      unawaited(
        ReplacePreviewConfig.saveSample(widget.rule.id, _sampleController.text),
      );
    }
    _sampleController.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _errorKey = null;
    });
    try {
      final result = await ReplacePreview.apply(
        widget.rule,
        _sampleController.text,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _running = false;
      });
    } on ReplacePreviewException catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _errorKey = switch (e.reason) {
          ReplacePreviewError.invalidRegex => 'replace_preview_invalid_regex',
          ReplacePreviewError.timeout => 'replace_preview_timeout',
          ReplacePreviewError.contextUnavailable =>
            'replace_preview_context_unavailable',
          ReplacePreviewError.jsEvaluation => 'replace_preview_js_error',
        };
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _errorKey = 'replace_preview_failed';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scopeText = ReplacePreview.scopeLabels(widget.rule)
        .map((key) => AppI18n.t(key))
        .join(' / ');
    return AlertDialog(
      title: Text(AppI18n.t('replace_preview')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 生效范围 + 启用状态
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(
                      '${AppI18n.t('replace_scope')}: $scopeText',
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    label: Text(
                      widget.rule.isRegex
                          ? AppI18n.t('replace_mode_regex')
                          : AppI18n.t('replace_mode_plain'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (!widget.rule.isEnabled)
                    Chip(
                      label: Text(
                        AppI18n.t('replace_preview_disabled_hint'),
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _sampleController,
                minLines: 3,
                maxLines: 6,
                decoration: InputDecoration(
                  labelText: AppI18n.t('replace_preview_sample'),
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.play_arrow),
                    tooltip: AppI18n.t('replace_preview_run'),
                    onPressed: _running ? null : () => unawaited(_run()),
                  ),
                ),
                onChanged: (_) {
                  _debounceTimer?.cancel();
                  _debounceTimer = Timer(const Duration(milliseconds: 250), () {
                    if (mounted) unawaited(_run());
                  });
                },
              ),
              const SizedBox(height: 12),
              Text(
                AppI18n.t('replace_preview_result'),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 4),
              Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 72),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.4,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: _buildResult(theme),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(AppI18n.t('confirm')),
        ),
      ],
    );
  }

  Widget _buildResult(ThemeData theme) {
    if (_errorKey != null) {
      return Text(
        AppI18n.t(_errorKey!),
        style: TextStyle(fontSize: 13, color: theme.colorScheme.error),
      );
    }
    if (_running) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final result = _result ?? '';
    return SelectableText(
      result.isEmpty ? AppI18n.t('replace_preview_empty') : result,
      style: const TextStyle(fontSize: 13, height: 1.5),
    );
  }
}
