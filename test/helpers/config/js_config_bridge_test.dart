import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/js_config_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// JS 读取本端配置（对应上游 JsExtensions 的 @JavascriptInterface 方法）
///
/// 上游三个方法都返回**字符串**，JS 侧自行 JSON.parse：
/// - `getReadBookConfig()` = GSON.toJson(ReadBookConfig.durConfig)
/// - `getThemeMode()`      = AppConfig.themeMode ?: "0"
/// - `getThemeConfig()`    = GSON.toJson(ThemeConfig.getDurConfig())
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('getThemeMode：默认 "0"（跟随系统）', () {
    expect(jsThemeMode(), '0');
  });

  test('getThemeMode：跟随 AppConfig.themeMode', () async {
    AppConfig.instance.themeMode = '2';
    await Future<void>.delayed(Duration.zero);
    expect(jsThemeMode(), '2');
  });

  test('getReadBookConfig：返回合法 JSON 对象', () {
    final json = jsReadBookConfigJson();
    final decoded = jsonDecode(json);
    expect(decoded, isA<Map<String, dynamic>>());
  });

  test('getThemeConfig：返回合法 JSON 且含当前主题信息', () {
    final json = jsThemeConfigJson();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['theme'], isNotNull);
    expect(decoded['isDarkTheme'], isA<bool>());
  });
}
