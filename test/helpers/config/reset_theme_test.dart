import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('重置后配色/模式回到 AppConfig 默认值', () async {
    final config = AppConfig.instance;
    config.themeMode = '3';
    config.colorPrimary = 0xFF112233;
    config.colorAccent = 0xFF000000;
    config.colorBackground = 0xFF000000;
    config.colorBottomBackground = 0xFF000000;
    config.colorPrimaryNight = 0xFF112233;
    config.colorAccentNight = 0xFF000000;
    config.colorBackgroundNight = 0xFF000000;
    config.colorBottomBackgroundNight = 0xFF000000;
    config.bgImage = '/tmp/bg.png';
    config.bgImageN = '/tmp/bgn.png';
    config.bgImageBlurring = 10;
    config.bgImageNBlurring = 10;

    await ThemeConfig.resetToDefault();

    expect(config.themeMode, '0');
    expect(config.colorPrimary, 0xFF795548);
    expect(config.colorAccent, 0xFFE53935);
    expect(config.colorBackground, 0xFFF5F5F5);
    expect(config.colorBottomBackground, 0xFFF5F5F5);
    expect(config.colorPrimaryNight, 0xFF546E7A);
    expect(config.colorAccentNight, 0xFFD84315);
    expect(config.colorBackgroundNight, 0xFF212121);
    expect(config.colorBottomBackgroundNight, 0xFF212121);
    expect(config.bgImage, isNull);
    expect(config.bgImageN, isNull);
    expect(config.bgImageBlurring, 0);
    expect(config.bgImageNBlurring, 0);
  });

  test('重置不碰独立功能配置（图标/字体缩放/底部皮肤等）', () async {
    final prefs = AppConfig.instance.prefs;
    await prefs.setString(PreferKey.launcherIcon, 'Launcher1');
    await prefs.setInt(PreferKey.fontScale, 15);
    await prefs.setInt(PreferKey.barElevation, 8);
    await prefs.setBool(PreferKey.hideStatusBar, true);

    await ThemeConfig.resetToDefault();

    expect(prefs.getString(PreferKey.launcherIcon), 'Launcher1');
    expect(prefs.getInt(PreferKey.fontScale), 15);
    expect(prefs.getInt(PreferKey.barElevation), 8);
    expect(prefs.getBool(PreferKey.hideStatusBar), isTrue);
  });

  test('入口位于主题设置页末尾并已登记搜索索引', () {
    final page = File('lib/ui/config/theme_config_fragment.dart')
        .readAsStringSync();
    expect(page.contains("title: Text('restore_default_theme'"), isTrue);
    expect(page.contains('_confirmResetTheme'), isTrue);
    expect(page.contains('ThemeConfig.resetToDefault()'), isTrue);
    // 入口在「保存夜间主题」之后（列表最下方）
    expect(
      page.indexOf('restore_default_theme') >
          page.indexOf("onTap: () => _alertSaveTheme(true)"),
      isTrue,
    );

    final index = File('lib/ui/config/settings_search_index.dart')
        .readAsStringSync();
    expect(index.contains("titleKey: 'restore_default_theme'"), isTrue);
    expect(
      index.contains('subtitleKey: \'restore_default_theme_summary\''),
      isTrue,
    );
  });
}
