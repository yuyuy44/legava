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

  test('getThemeConfig：严格对齐上游 toMap() 的 9 键', () {
    final json = jsThemeConfigJson();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded['themeName'], isNotNull);
    expect(decoded['isNightTheme'], isA<bool>());
    expect(decoded['primaryColor'], isA<String>());
    expect(decoded['accentColor'], isA<String>());
    expect(decoded['backgroundColor'], isA<String>());
    expect(decoded['bottomBackground'], isA<String>());
    expect(decoded['transparentNavBar'], isA<bool>());
    // 可空字段也必须存在，否则 JS 侧拿到 undefined 而不是 null
    expect(decoded.containsKey('backgroundImgPath'), true);
    expect(decoded.containsKey('backgroundImgBlur'), true);
  });
}
