import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 编辑器主题跟随日夜 - 对应上游 PreferKey.editTemeAuto
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('键名照搬上游拼写，默认 false', () {
    expect(PreferKey.editTemeAuto, 'editTemeAuto');
    expect(AppConfig.instance.editTemeAuto, isFalse);
    AppConfig.instance.editTemeAuto = true;
    expect(AppConfig.instance.editTemeAuto, isTrue);
  });

  test('CodeView 按开关决定是否跟随应用日夜', () {
    final source = File(
      'lib/ui/widget/code/code_view.dart',
    ).readAsStringSync();
    expect(
      source.contains('AppConfig.instance.editTemeAuto &&'),
      isTrue,
      reason: '关闭时应固定用亮色主题（对齐上游 isDarkTheme 判断）',
    );
    expect(source.contains('Brightness.dark'), isTrue);
  });

  test('暗色滚动条 thumb 对齐上游色值', () {
    final source = File(
      'lib/ui/widget/code/code_view.dart',
    ).readAsStringSync();
    expect(
      source.contains('thumbColor: isDark ? const Color(0xFF27292A) : null'),
      isTrue,
      reason: '上游 TextMateColorScheme2 暗色 SCROLL_BAR_THUMB',
    );
    expect(source.contains('showLineNumberIndicator: false'), isTrue);
    // code_forge 没有按下态字段，不要凭空传不存在的参数。
    expect(source.contains('thumbPressedColor'), isFalse);
  });

  test('设置页有开关且文案 8 语言齐备', () {
    final settings = File(
      'lib/ui/config/other_config_fragment.dart',
    ).readAsStringSync();
    expect(settings.contains("'edit_theme_auto'.getString(context)"), isTrue);
    expect(settings.contains('AppConfig.instance.editTemeAuto = value'), isTrue);

    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in ['edit_theme_auto', 'edit_theme_auto_summary']) {
        expect(map[key], isA<String>(), reason: '$locale 缺 $key');
        expect((map[key] as String).trim(), isNotEmpty);
      }
    }
  });
}
