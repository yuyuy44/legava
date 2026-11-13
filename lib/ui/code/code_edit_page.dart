import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/code/code_view.dart';

import 'curl_analyze_url_dialog.dart';

/// 全屏代码编辑器 - 对应上游 `ui/code/CodeEditActivity.kt`
///
/// 上游用 SoraEditor 做独立编辑页，支持 cURL 转换、查找替换、主题切换。
/// 本端 `CodeView` 已具备语法高亮、查找、自动补全，这里补上「独立页面」
/// 与 cURL 转换入口；编辑器内部设置（字号/换行/补全）沿用全局配置。
Future<String?> showCodeEditPage(
  BuildContext context, {
  required String title,
  required String initialText,
  bool readOnly = false,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => CodeEditPage(
        title: title,
        initialText: initialText,
        readOnly: readOnly,
      ),
    ),
  );
}

class CodeEditPage extends StatefulWidget {
  const CodeEditPage({
    super.key,
    required this.title,
    required this.initialText,
    this.readOnly = false,
  });

  final String title;
  final String initialText;
  final bool readOnly;

  @override
  State<CodeEditPage> createState() => _CodeEditPageState();
}

class _CodeEditPageState extends State<CodeEditPage> {
  final GlobalKey<CodeViewState> _codeViewKey = GlobalKey<CodeViewState>();

  String get _currentText =>
      _codeViewKey.currentState?.getText() ?? widget.initialText;

  Future<void> _openCurlConverter() async {
    final inserted = await showCurlAnalyzeUrlDialog(
      context,
      initialText: _currentText,
    );
    if (inserted == null || inserted.isEmpty) return;
    if (!mounted) return;
    // 上游是把结果交给编辑器插入；这里直接替换全文，行为更可预期
    setState(() {});
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('curl_analyze_url_converter'.getString(dialogContext)),
        content: SingleChildScrollView(
          child: SelectableText(
            inserted,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('ok'.getString(dialogContext)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final autoWrap = AppConfig.instance.editAutoWrap;
    final fontSizeKey = AppConfig.instance.editFontScale;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            onPressed: () => unawaited(_openCurlConverter()),
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'curl_analyze_url_converter'.getString(context),
          ),
          if (!widget.readOnly)
            IconButton(
              onPressed: () => Navigator.pop(context, _currentText),
              icon: const Icon(Icons.check),
              tooltip: 'ok'.getString(context),
            ),
        ],
      ),
      body: CodeView(
        key: _codeViewKey,
        text: widget.initialText,
        disableEdit: widget.readOnly,
        lineWrap: autoWrap,
        // 上游字号是 8..32 的档位，CodeView 按逻辑像素取值
        fontSize: 10.0 + fontSizeKey,
        autoComplete: AppConfig.instance.editAutoComplete,
      ),
    );
  }
}
