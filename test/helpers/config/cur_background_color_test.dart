import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 当前主题背景色（日夜切换）
///
/// 背景：书籍详情页的「书名/作者/信息行」文字色来自 ColorScheme.onSurface，
/// 它由 *背景色亮度* 决定（夜间背景暗 → 白字）；而信息面板的背景色如果直接
/// 读 `AppConfig.colorBackground`（只有日间值），夜间就会变成
/// 「浅色面板 + 白色文字」——文字与背景融为一体看不见。
void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('日间：取日间背景色', () {
    AppConfig.instance.themeMode = '1'; // 日间
    AppConfig.instance.colorBackground = 0xFFF5F5F5;
    AppConfig.instance.colorBackgroundNight = 0xFF212121;

    expect(AppConfig.instance.curBackgroundColor, 0xFFF5F5F5);
    // 背景亮 → 主文字色为深色，与浅色面板配套
    expect(
      ColorUtils.isColorLight(Color(AppConfig.instance.curBackgroundColor)),
      isTrue,
    );
  });

  test('夜间：取夜间背景色（修复前会拿到日间的浅色）', () {
    AppConfig.instance.themeMode = '2'; // 夜间
    AppConfig.instance.colorBackground = 0xFFF5F5F5;
    AppConfig.instance.colorBackgroundNight = 0xFF212121;

    expect(AppConfig.instance.curBackgroundColor, 0xFF212121);
    // 背景暗 → 主文字色为白色，与深色面板配套
    expect(
      ColorUtils.isColorLight(Color(AppConfig.instance.curBackgroundColor)),
      isFalse,
    );
  });

  test('底部栏背景色同样随日夜切换', () {
    AppConfig.instance.colorBottomBackground = 0xFFF5F5F5;
    AppConfig.instance.colorBottomBackgroundNight = 0xFF000000;

    AppConfig.instance.themeMode = '1';
    expect(AppConfig.instance.curBottomBackgroundColor, 0xFFF5F5F5);

    AppConfig.instance.themeMode = '2';
    expect(AppConfig.instance.curBottomBackgroundColor, 0xFF000000);
  });

  test('EInk：背景派生为白，不改用户保存的日/夜配色', () {
    AppConfig.instance.colorBackground = 0xFFF5F5F5;
    AppConfig.instance.colorBackgroundNight = 0xFF212121;
    AppConfig.instance.colorBottomBackground = 0xFFEEEEEE;
    AppConfig.instance.colorBottomBackgroundNight = 0xFF000000;

    AppConfig.instance.themeMode = '3'; // EInk
    expect(AppConfig.instance.curBackgroundColor, 0xFFFFFFFF);
    expect(AppConfig.instance.curBottomBackgroundColor, 0xFFFFFFFF);
    expect(AppConfig.instance.curPrimaryColor, 0xFFFFFFFF);
    // 用户配色保持不变：切回浅色/夜间仍能拿回原值
    expect(AppConfig.instance.colorBackground, 0xFFF5F5F5);
    expect(AppConfig.instance.colorBackgroundNight, 0xFF212121);

    AppConfig.instance.themeMode = '1';
    expect(AppConfig.instance.curBackgroundColor, 0xFFF5F5F5);
    AppConfig.instance.themeMode = '2';
    expect(AppConfig.instance.curBackgroundColor, 0xFF212121);
  });
}
