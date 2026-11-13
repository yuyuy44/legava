import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/models/curl_analyze_url_converter.dart';
import 'package:legava/utils/app_i18n.dart';

/// cURL ↔ 书源 URL 规则转换 - 对应上游 `ui/code/CurlAnalyzeUrlDialog.kt`
///
/// 两种方向由单选框切换；转换结果可复制，也可回插到调用方（代码编辑器）。
///
/// 下面 4 处 ignore：material_ui 尚未提供 RadioGroup，SDK 的跨包不生效；
/// 待依赖跟进后改用 RadioGroup 包裹并删除这些 ignore。
Future<String?> showCurlAnalyzeUrlDialog(
  BuildContext context, {
  String initialText = '',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => CurlAnalyzeUrlDialog(initialText: initialText),
  );
}

class CurlAnalyzeUrlDialog extends StatefulWidget {
  const CurlAnalyzeUrlDialog({super.key, this.initialText = ''});

  final String initialText;

  @override
  State<CurlAnalyzeUrlDialog> createState() => _CurlAnalyzeUrlDialogState();
}

class _CurlAnalyzeUrlDialogState extends State<CurlAnalyzeUrlDialog> {
  late final TextEditingController _input;
  final TextEditingController _output = TextEditingController();
  late bool _curlToAnalyze;

  @override
  void initState() {
    super.initState();
    _input = TextEditingController(text: widget.initialText);
    // 上游：输入不像 curl 时默认切到「地址 → curl」
    _curlToAnalyze =
        widget.initialText.trim().isEmpty ||
        CurlAnalyzeUrlConverter.looksLikeCurl(widget.initialText);
  }

  @override
  void dispose() {
    _input.dispose();
    _output.dispose();
    super.dispose();
  }

  void _convert() {
    try {
      final result = _curlToAnalyze
          ? CurlAnalyzeUrlConverter.curlToAnalyzeUrl(_input.text)
          : CurlAnalyzeUrlConverter.analyzeUrlToCurl(_input.text);
      setState(() => _output.text = result);
    } on CurlConvertException catch (error) {
      setState(() => _output.text = '');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppI18n.t('curl_converter_failed')}（${_reasonText(error)}）',
          ),
        ),
      );
    }
  }

  String _reasonText(CurlConvertException error) {
    final suffix = error.detail.isEmpty ? '' : ': ${error.detail}';
    switch (error.reason) {
      case CurlConvertErrorReason.emptyInput:
        return 'empty input$suffix';
      case CurlConvertErrorReason.invalidCurl:
        return 'invalid curl$suffix';
      case CurlConvertErrorReason.missingUrl:
        return 'missing url$suffix';
      case CurlConvertErrorReason.invalidAnalyzeUrl:
        return 'invalid analyze url$suffix';
      case CurlConvertErrorReason.unsupportedMethod:
        return 'unsupported method$suffix';
      case CurlConvertErrorReason.unsupportedOption:
        return 'unsupported option$suffix';
    }
  }

  Future<void> _copy() async {
    final text = _output.text;
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('copied_to_clipboard'.getString(context))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text('curl_analyze_url_converter'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: RadioListTile<bool>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    // ignore: deprecated_member_use
                    groupValue: _curlToAnalyze,
                    // ignore: deprecated_member_use
                    onChanged: (value) =>
                        setState(() => _curlToAnalyze = value ?? true),
                    title: Text(
                      'curl'.getString(context),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
                Expanded(
                  child: RadioListTile<bool>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: false,
                    // ignore: deprecated_member_use
                    groupValue: _curlToAnalyze,
                    // ignore: deprecated_member_use
                    onChanged: (value) =>
                        setState(() => _curlToAnalyze = value ?? false),
                    title: Text(
                      'analyze_url'.getString(context),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: TextField(
                controller: _input,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText:
                      (_curlToAnalyze
                              ? 'curl_input_hint'
                              : 'analyze_url_input_hint')
                          .getString(context),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: TextField(
                controller: _output,
                readOnly: true,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText:
                      (_curlToAnalyze
                              ? 'analyze_url_output_hint'
                              : 'curl_output_hint')
                          .getString(context),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _copy, child: Text('copy'.getString(context))),
        TextButton(
          onPressed: _convert,
          child: Text('convert'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _output.text),
          child: Text('insert'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
      ],
    );
  }
}
