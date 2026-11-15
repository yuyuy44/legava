import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_i18n.dart';

/// 登录窗口标题对齐上游 getString(R.string.login_source, source.getTag())。
void main() {
  const locales = ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

  Map<String, dynamic> strings(String locale) => jsonDecode(
    File('assets/i18n/$locale.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test('8 语言 login_source 都是可格式化模板', () {
    for (final locale in locales) {
      final template = strings(locale)['login_source'];
      expect(template, isA<String>(), reason: '$locale 缺少 login_source');
      expect(
        (template as String).contains('%s'),
        isTrue,
        reason: '$locale 的 login_source 必须保留 %s 占位符',
      );
    }
  });

  test('格式化后标题含源名且不再出现 %s', () {
    expect(AppI18n.format('登录 %s', ['测试源']), '登录 测试源');
    expect(AppI18n.format('Login%s', ['测试源']), 'Login测试源');
    for (final locale in locales) {
      final title = AppI18n.format(
        strings(locale)['login_source'] as String,
        ['测试源'],
      );
      expect(title.contains('%s'), isFalse, reason: '$locale: $title');
      expect(title.contains('测试源'), isTrue, reason: '$locale: $title');
    }
  });

  test('5 处登录标题都走 tFormat，不再直接取原文', () {
    final expected = <String, int>{
      'lib/ui/login/source_login_activity.dart': 2,
      'lib/ui/login/source_login_dialog.dart': 1,
      'lib/ui/login/source_login_v2_dialog.dart': 1,
      'lib/ui/login/web_view_login_widget.dart': 1,
    };
    for (final entry in expected.entries) {
      final src = File(entry.key).readAsStringSync();
      expect(
        "AppI18n.tFormat('login_source', [source.getTag()])"
            .allMatches(src)
            .length,
        entry.value,
        reason: entry.key,
      );
      expect(src.contains("'login_source'.getString(context)"), isFalse);
      expect(src.contains(r'${source.getTag()}'), isFalse);
    }
  });

  test('无源名的错误态与音频菜单用不带占位符的 login', () {
    final v2 = File(
      'lib/ui/login/source_login_v2_dialog.dart',
    ).readAsStringSync();
    expect(v2.contains("AppBar(title: Text(AppI18n.t('login')))"), isTrue);
    final audio = File(
      'lib/ui/book/audio/audio_play_activity.dart',
    ).readAsStringSync();
    expect(audio.contains("Text('login'.getString(context))"), isTrue);
    expect(audio.contains("'login_source'.getString(context)"), isFalse);
  });

  test('订阅源登录复用 SourceLoginActivity，同批标题修复同时生效', () {
    for (final path in const [
      'lib/ui/rss/read/read_rss_activity.dart',
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
      'lib/ui/rss/article/rss_sort_activity.dart',
    ]) {
      expect(
        File(path).readAsStringSync().contains('SourceLoginActivity('),
        isTrue,
        reason: path,
      );
    }
  });
}
