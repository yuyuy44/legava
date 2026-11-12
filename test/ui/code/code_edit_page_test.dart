import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 全屏代码编辑器 + cURL 转换接线护栏
/// 对应上游 CodeEditActivity.kt / CurlAnalyzeUrlDialog.kt
void main() {
  test('全屏编辑页：标题、只读、保存返回、cURL 入口', () {
    final page = File('lib/ui/code/code_edit_page.dart').readAsStringSync();
    expect(page.contains('class CodeEditPage'), isTrue);
    expect(page.contains('disableEdit: widget.readOnly'), isTrue);
    expect(page.contains('Navigator.pop(context, _currentText)'), isTrue);
    expect(page.contains('showCurlAnalyzeUrlDialog'), isTrue);
    // 沿用全局编辑器设置而非另建一套
    expect(page.contains('AppConfig.instance.editAutoWrap'), isTrue);
    expect(page.contains('AppConfig.instance.editAutoComplete'), isTrue);
    expect(page.contains('AppConfig.instance.editFontScale'), isTrue);
  });

  test('cURL 对话框：双向切换、复制/转换/插入/取消', () {
    final dialog = File(
      'lib/ui/code/curl_analyze_url_dialog.dart',
    ).readAsStringSync();
    expect(dialog.contains('curlToAnalyzeUrl'), isTrue);
    expect(dialog.contains('analyzeUrlToCurl'), isTrue);
    expect(dialog.contains("'curl_converter_failed'"), isTrue);
    expect(dialog.contains("'convert'.getString(context)"), isTrue);
    expect(dialog.contains("'insert'.getString(context)"), isTrue);
    expect(dialog.contains("'copy'.getString(context)"), isTrue);
    // 输入不像 curl 时默认切到「地址 → curl」
    expect(dialog.contains('looksLikeCurl'), isTrue);
  });

  test('JS 源编辑页有全屏入口，返回后用 controller 回写', () {
    final page = File(
      'lib/ui/book/source/edit/js_source_edit_page.dart',
    ).readAsStringSync();
    expect(page.contains('showCodeEditPage'), isTrue);
    expect(page.contains("AppI18n.t('full_screen')"), isTrue);
    expect(page.contains('_controller.text = edited'), isTrue);
  });

  test('8 语言都补齐 cURL 相关文案', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    const keys = [
      'curl_analyze_url_converter',
      'curl_input_hint',
      'analyze_url_input_hint',
      'curl_output_hint',
      'analyze_url_output_hint',
      'curl_converter_failed',
      'curl',
      'analyze_url',
      'convert',
      'insert',
    ];
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(map[key], isA<String>(), reason: '$locale 缺 $key');
        expect((map[key] as String).trim(), isNotEmpty);
      }
    }
    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(zh['curl_analyze_url_converter'], 'cURL / AnalyzeUrl 转换');
    expect(zh['curl_converter_failed'], '转换失败');
  });
}
