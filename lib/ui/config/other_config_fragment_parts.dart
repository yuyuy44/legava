part of 'other_config_fragment.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 OtherConfigFragment 中的内联 showDialog/AlertDialog/StatefulBuilder 块，
// 抽成同一 library 的顶层私有函数 (part of)，减少母文件行数。
// 约定：统一命名参数 (required BuildContext context, required _OtherConfigFragmentState state)，
// 可变 TextEditingController 内置并在 finally 中 dispose；跨 await 的 context 改用
// state.context / state.mounted 以规避 use_build_context_synchronously；
// 对话框自身的 StatefulBuilder 局部状态内置。

/// 显示 UserAgent 编辑对话框
Future<void> _showUserAgentDialogImpl({
  required BuildContext context,
  required _OtherConfigFragmentState state,
}) async {
  final controller = TextEditingController(text: AppConfig.instance.userAgent);
  try {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('user_agent'.getString(context)),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'UserAgent'),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) {
                unawaited(AppConfig.instance.prefs.remove('userAgent'));
              } else {
                AppConfig.instance.userAgent = value;
              }
              Navigator.pop(context);
              state._requestRebuild();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 显示 Web 与 MCP 访问令牌编辑对话框
/// （对应原项目 OtherConfigFragment EditTextPreference jsSourceApiToken）
Future<void> _showWebServiceTokenDialogImpl({
  required BuildContext context,
  required _OtherConfigFragmentState state,
}) async {
  final controller = TextEditingController(
    text: AppConfig.instance.jsSourceApiToken ?? '',
  );
  try {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('web_service_token'.getString(context)),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'web_service_token_summary'.getString(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              // 空值表示删除令牌（对应原项目 normalizeJsSourceApiToken 后 remove）
              AppConfig.instance.jsSourceApiToken = controller.text;
              Navigator.pop(context);
              state._requestRebuild();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 显示书籍存储目录对话框
Future<void> _showBookTreeUriDialogImpl({
  required BuildContext context,
  required _OtherConfigFragmentState state,
}) async {
  final controller = TextEditingController(
    text: AppConfig.instance.defaultBookTreeUri ?? '',
  );
  try {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('book_tree_uri_t'.getString(context)),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'input_directory_path'.getString(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              AppConfig.instance.defaultBookTreeUri = value.isEmpty
                  ? null
                  : value;
              Navigator.pop(context);
              state._requestRebuild();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 显示数字选择对话框（对应原项目 NumberPickerDialog）
void _showNumberPickerDialogImpl({
  required BuildContext context,
  required String title,
  required int currentValue,
  required int minValue,
  required int maxValue,
  required ValueChanged<int> onSave,
}) {
  int selectedValue = currentValue;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        if (selectedValue > minValue) {
                          setDialogState(() => selectedValue--);
                        }
                      },
                    ),
                    Container(
                      width: 80,
                      alignment: Alignment.center,
                      child: Text(
                        '$selectedValue',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        if (selectedValue < maxValue) {
                          setDialogState(() => selectedValue++);
                        }
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              onSave(selectedValue);
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示清除缓存对话框
void _showClearCacheDialogImpl({
  required BuildContext context,
  required ConfigViewModel viewModel,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('clear_cache'.getString(context)),
        content: Text('confirm_clear_cache'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              unawaited(viewModel.clearCache());
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示清除 WebView 数据对话框
void _showClearWebViewDataDialogImpl({
  required BuildContext context,
  required ConfigViewModel viewModel,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('clear_webview_data'.getString(context)),
        content: Text('confirm_clear_webview_data'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              unawaited(viewModel.clearWebViewData());
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示压缩数据库对话框
void _showShrinkDatabaseDialogImpl({
  required BuildContext context,
  required ConfigViewModel viewModel,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('shrink_database'.getString(context)),
        content: Text('confirm_shrink_database'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              unawaited(viewModel.shrinkDatabase());
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示直链上传规则配置对话框（对应原项目 DirectLinkUploadConfig.kt）
Future<void> _showDirectLinkUploadConfigImpl({
  required BuildContext context,
  required _OtherConfigFragmentState state,
}) async {
  final currentConfig = await DirectLinkUpload.getConfig();
  final defaultRules = await DirectLinkUpload.defaultRules;
  final currentRule = currentConfig != null
      ? UploadRule.fromJson(currentConfig)
      : defaultRules.first;

  final uploadUrlController = TextEditingController(
    text: currentRule.uploadUrl,
  );
  final downloadUrlRuleController = TextEditingController(
    text: currentRule.downloadUrlRule,
  );
  final summaryController = TextEditingController(text: currentRule.summary);
  bool compress = currentRule.compress;

  try {
    if (!state.mounted) return;

    await showDialog(
      context: state.context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              Text('direct_link_upload_rule'.getString(context)),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (value) async {
                  switch (value) {
                    case 'import_default':
                      await state._importDefaultRule(ctx, (rule) {
                        uploadUrlController.text = rule.uploadUrl;
                        downloadUrlRuleController.text = rule.downloadUrlRule;
                        summaryController.text = rule.summary;
                        setDialogState(() => compress = rule.compress);
                      });
                      break;
                    case 'copy_rule':
                      await state._copyRuleToClipboard(ctx);
                      break;
                    case 'paste_rule':
                      await state._pasteRuleFromClipboard(ctx, (rule) {
                        uploadUrlController.text = rule.uploadUrl;
                        downloadUrlRuleController.text = rule.downloadUrlRule;
                        summaryController.text = rule.summary;
                        setDialogState(() => compress = rule.compress);
                      });
                      break;
                  }
                },
                itemBuilder: (ctx) => [
                  PopupMenuItem(
                    value: 'import_default',
                    child: Text('import_default_rule'.getString(ctx)),
                  ),
                  PopupMenuItem(
                    value: 'copy_rule',
                    child: Text('copy_rule_to_clipboard'.getString(ctx)),
                  ),
                  PopupMenuItem(
                    value: 'paste_rule',
                    child: Text('paste_rule_from_clipboard'.getString(ctx)),
                  ),
                ],
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: uploadUrlController,
                  decoration: InputDecoration(
                    labelText: 'upload_url_label'.getString(context),
                    hintText: 'input_upload_url'.getString(context),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: downloadUrlRuleController,
                  decoration: InputDecoration(
                    labelText: 'download_url_rule_label'.getString(context),
                    hintText: 'input_download_url_rule'.getString(context),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: summaryController,
                  decoration: InputDecoration(
                    labelText: 'remark_label'.getString(context),
                    hintText: 'input_remark'.getString(context),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  title: Text('compress'.getString(context)),
                  value: compress,
                  onChanged: (value) {
                    setDialogState(() => compress = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => state._testUploadRule(ctx),
              child: Text('test'.getString(ctx)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('cancel'.getString(ctx)),
            ),
            TextButton(
              onPressed: () async {
                final uploadUrl = uploadUrlController.text.trim();
                final downloadUrlRule = downloadUrlRuleController.text.trim();
                final summary = summaryController.text.trim();

                if (uploadUrl.isEmpty) {
                  AppToast.showMessage(AppI18n.t('upload_url_can_not_be_empty'));
                  return;
                }
                if (downloadUrlRule.isEmpty) {
                  AppToast.showMessage(AppI18n.t('download_url_rule_can_not_be_empty'),);
                  return;
                }
                if (summary.isEmpty) {
                  AppToast.showMessage(AppI18n.t('summary_can_not_be_empty'));
                  return;
                }

                final rule = UploadRule(
                  uploadUrl: uploadUrl,
                  downloadUrlRule: downloadUrlRule,
                  summary: summary,
                  compress: compress,
                );
                await DirectLinkUpload.putConfig(rule);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!state.mounted) return;
                AppToast.showMessage(AppI18n.t('direct_link_upload_rule_saved'));
              },
              child: Text('confirm'.getString(ctx)),
            ),
          ],
        ),
      ),
    );
  } finally {
    uploadUrlController.dispose();
    downloadUrlRuleController.dispose();
    summaryController.dispose();
  }
}

/// 显示测试结果对话框（对应原项目 DirectLinkUploadConfig.alertTestResult）
void _showTestResultDialogImpl({
  required BuildContext context,
  required String result,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('test_result'.getString(ctx)),
        content: SelectableText(result),
        actions: [
          TextButton(
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: result)));
              AppToast.showMessage(AppI18n.t('copied_to_clipboard'));
            },
            child: Text('copy_label'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    ),
  );
}

/// 底部栏高度描述：自动 或 自定义数值
String bottomBarHeightModeName(double value, BuildContext context) {
  if (value <= 0) return 'bottom_bar_height_auto'.getString(context);
  return "${'custom_label'.getString(context)} ${value.round()}";
}

/// 底部栏高度无极调节对话框（本端增强，返回设置值：<=0 自动，>0 自定义）
Future<double?> showBottomBarHeightDialog(BuildContext context) {
  return showDialog<double>(
    context: context,
    builder: (dialogContext) => _BottomBarHeightDialog(
      initial: AppConfig.instance.bottomBarHeightValue,
    ),
  );
}

/// 底部栏高度对话框：自动/自定义开关 + 滑块 + 精确输入
class _BottomBarHeightDialog extends StatefulWidget {
  const _BottomBarHeightDialog({required this.initial});

  final double initial;

  @override
  State<_BottomBarHeightDialog> createState() => _BottomBarHeightDialogState();
}

class _BottomBarHeightDialogState extends State<_BottomBarHeightDialog> {
  late bool _auto = widget.initial <= 0;
  late double _value = _auto ? 49 : widget.initial;

  @override
  Widget build(BuildContext context) {
    const min = AppConfig.minBottomBarHeight;
    const max = AppConfig.maxBottomBarHeight;
    return AlertDialog(
      title: Text('bottom_bar_height'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 自动 [开关] 自定义：左侧自动、右侧自定义
          Row(
            children: [
              Text(
                'bottom_bar_height_auto'.getString(context),
                style: TextStyle(
                  color: _auto
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
              Switch(
                value: !_auto,
                onChanged: (value) => setState(() {
                  _auto = !value;
                  // 自动档位值为 0，切到自定义时必须落到合法区间，
                  // 否则 Slider(value: 0) 会断言越界
                  if (value && (_value < min || _value > max)) {
                    _value = 49;
                  }
                }),
              ),
              Text(
                'custom_label'.getString(context),
                style: TextStyle(
                  color: !_auto
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
            ],
          ),
          if (!_auto) ...[
            const SizedBox(height: 8),
            // 点击数值弹出输入框，可精确输入
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => _editValue(context, min, max),
                child: Text(
                  '${_value.round()}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            Slider(
              // clamp 兜底：任何路径传入区间外的值都不让 Slider 断言崩溃
              value: _value.clamp(min, max),
              min: min,
              max: max,
              divisions: (max - min).round(),
              label: '${_value.round()}',
              onChanged: (value) => setState(() => _value = value),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          // DialogRoute<double>：自动档返回 0.0，不能用 int 0
          onPressed: () => Navigator.pop(context, _auto ? 0.0 : _value),
          child: Text('ok'.getString(context)),
        ),
      ],
    );
  }

  /// 精确输入：弹窗输入数值，确认后夹到 [min, max] 并回到主对话框
  Future<void> _editValue(BuildContext context, double min, double max) async {
    final controller = TextEditingController(text: '${_value.round()}');
    try {
      final entered = await showDialog<double>(
        context: context,
        builder: (editContext) => AlertDialog(
          title: Text('bottom_bar_height'.getString(editContext)),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'px'),
            onSubmitted: (_) =>
                Navigator.pop(editContext, double.tryParse(controller.text)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(editContext),
              child: Text('cancel'.getString(editContext)),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(editContext, double.tryParse(controller.text)),
              child: Text('ok'.getString(editContext)),
            ),
          ],
        ),
      );
      if (entered != null && mounted) {
        setState(() => _value = entered.clamp(min, max));
      }
    } finally {
      controller.dispose();
    }
  }
}

/// 自定义 Hosts 编辑（对应上游 OtherConfigFragment.showCustomHostsDialog）
///
/// 上游用 `isJsonObject()` 校验：不是 JSON 对象就 removePref 清除配置。
/// 本端同样只接受 JSON 对象，并把结果立刻同步给 Rust 的进程级状态，
/// 避免「保存了但要等下次请求才生效」。
Future<void> _showCustomHostsDialogImpl({
  required BuildContext context,
  required _OtherConfigFragmentState state,
}) async {
  final controller = TextEditingController(
    text: AppConfig.instance.customHosts,
  );
  String? errorText;
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => AlertDialog(
          title: Text('custom_hosts'.getString(dialogContext)),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: TextField(
                controller: controller,
                maxLines: 8,
                decoration: InputDecoration(
                  hintText: 'custom_hosts_hint'.getString(dialogContext),
                  errorText: errorText,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) {
                  if (!isValidCustomHosts(value)) {
                    setState(
                      () => errorText = AppI18n.t('custom_hosts_invalid'),
                    );
                    return;
                  }
                  AppConfig.instance.customHosts = value;
                } else {
                  // 清空 = 回到系统 DNS（上游 removePref 的语义）
                  unawaited(
                    AppConfig.instance.prefs.remove(PreferKey.customHosts),
                  );
                }
                RustSyncHttp.setCustomHosts(AppConfig.instance.customHosts);
                Navigator.pop(dialogContext);
                state._requestRebuild();
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 底部栏图标大小对话框
Future<double?> showBottomBarIconSizeDialog(BuildContext context) {
  var value = AppConfig.instance.bottomBarIconSize;
  return showDialog<double>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('bottom_bar_icon_size'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Slider(
              value: value,
              min: AppConfig.minBottomBarIconSize,
              max: AppConfig.maxBottomBarIconSize,
              divisions: (AppConfig.maxBottomBarIconSize -
                      AppConfig.minBottomBarIconSize)
                  .toInt(),
              label: value.toStringAsFixed(0),
              onChanged: (v) => setState(() => value = v),
            ),
            Text('${value.toStringAsFixed(0)} dp'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, value),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}
