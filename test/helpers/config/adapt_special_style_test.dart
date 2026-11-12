import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 上游 PreferKey.adaptSpecialStyle / AppConfig.kt:77 / pref_config_read.xml:132
void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('默认 true（对齐上游 android:defaultValue="true"）', () {
    expect(AppConfig.instance.adaptSpecialStyle, isTrue);
  });

  test('键名与上游一致，读写生效', () {
    expect(PreferKey.adaptSpecialStyle, 'adaptSpecialStyle');
    AppConfig.instance.adaptSpecialStyle = false;
    expect(AppConfig.instance.adaptSpecialStyle, isFalse);
    AppConfig.instance.adaptSpecialStyle = true;
    expect(AppConfig.instance.adaptSpecialStyle, isTrue);
  });

  test('8 语言文案齐备且非空', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final value = map['adapt_special_style'];
      expect(value, isA<String>(), reason: '$locale 缺 adapt_special_style');
      expect((value as String).trim().isNotEmpty, isTrue);
    }
    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    // 上游 values/strings.xml:1663 逐字一致
    expect(zh['adapt_special_style'], '适配特殊样式');
  });

  test('正文净化消费开关，且变更发 UP_CONFIG[5]', () {
    final content =
        File('lib/models/web_book/book_content.dart').readAsStringSync();
    expect(content.contains('if (AppConfig.instance.adaptSpecialStyle)'), isTrue);
    expect(content.contains('AppPattern.useHtmlRegex'), isTrue);

    final dialog = File('lib/ui/book/read/config/more_config_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains("'adapt_special_style'.getString(context)"), isTrue);
    expect(dialog.contains('AppConfig.instance.adaptSpecialStyle = value'),
        isTrue);
    expect(dialog.contains('postEvent(EventBus.upConfig, [5])'), isTrue);
  });
}
