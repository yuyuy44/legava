import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P2-C 护栏：编辑器格式/语法检查/替换、WebView JS 接口、RSS Tab 登录
void main() {
  test('独立代码编辑页有语法检查与格式化入口', () {
    final src = File('lib/ui/code/code_edit_page.dart').readAsStringSync();
    expect(src.contains('Future<void> _checkJsSyntax()'), isTrue);
    expect(src.contains('Future<void> _formatCode()'), isTrue);
    expect(src.contains('JsSyntaxChecker.check('), isTrue);
    expect(src.contains("'check_js_syntax'"), isTrue);
    expect(src.contains("'format_code'"), isTrue);
  });

  test('查找条有替换/全部替换', () {
    final src = File('lib/ui/widget/code/code_view.dart').readAsStringSync();
    expect(src.contains('replaceInputController'), isTrue);
    expect(src.contains('controller.replace()'), isTrue);
    expect(src.contains('controller.replaceAll()'), isTrue);
    expect(src.contains("'replace_with'"), isTrue);
  });

  test('WebView 有 lockOrientation/onCloseRequested 通道', () {
    final src = File('lib/ui/browser/web_view_activity.dart')
        .readAsStringSync();
    expect(src.contains("'LockOrientation'"), isTrue);
    expect(src.contains("'CloseRequested'"), isTrue);
    expect(src.contains('Future<void> _lockWebOrientation('), isTrue);
    expect(src.contains('SystemChrome.setPreferredOrientations('), isTrue);
  });

  test('RSS Tab 长按菜单有登录项', () {
    final src = File('lib/ui/main/rss/rss_page.dart').readAsStringSync();
    expect(src.contains("value: 'login'"), isTrue);
    expect(src.contains('source.loginUrl'), isTrue);
    expect(src.contains("sourceType: 'rssSource'"), isTrue);
  });

  test('8 语言含编辑器/WebView 新文案', () {
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      for (final key in [
        'check_js_syntax',
        'format_code',
        'javascript_syntax_correct',
        'javascript_syntax_error_arg',
        'format_code_nochange',
        'replace_with',
        'replace_all',
      ]) {
        expect(s.contains('"$key"'), isTrue, reason: '$lang 缺 $key');
      }
    }
  });
}
