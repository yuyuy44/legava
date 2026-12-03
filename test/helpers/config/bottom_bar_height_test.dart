import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 底部栏高度模式（本端增强）
void main() {
  group('AppConfig.resolveBottomBarHeight（无极调节）', () {
    test('自动：iOS 49（原生 tab bar），其他平台 56', () {
      expect(AppConfig.resolveBottomBarHeight(0, isIOS: true), 49);
      expect(AppConfig.resolveBottomBarHeight(0, isIOS: false), 56);
      expect(AppConfig.resolveBottomBarHeight(-5, isIOS: true), 49);
    });

    test('自定义值原样使用（不分平台）', () {
      expect(AppConfig.resolveBottomBarHeight(48, isIOS: true), 48);
      expect(AppConfig.resolveBottomBarHeight(52.5, isIOS: true), 52.5);
      expect(AppConfig.resolveBottomBarHeight(52.5, isIOS: false), 52.5);
      expect(AppConfig.resolveBottomBarHeight(72, isIOS: false), 72);
    });

    test('超出范围夹到 40~80', () {
      expect(AppConfig.resolveBottomBarHeight(10, isIOS: true), 40);
      expect(AppConfig.resolveBottomBarHeight(120, isIOS: true), 80);
    });

    test('旧版 int 档位映射到高度值（升级兼容）', () {
      expect(AppConfig.legacyBottomBarHeightMode(0), 0);
      expect(AppConfig.legacyBottomBarHeightMode(1), 48);
      expect(AppConfig.legacyBottomBarHeightMode(2), 56);
      expect(AppConfig.legacyBottomBarHeightMode(3), 64);
    });
  });

  test('自定义值 49 不会被误判成旧档位（类型歧义防护）', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    final config = AppConfig.instance;

    // 设成 49（旧逻辑读回 int 49 会被当未知档位→自动）
    config.bottomBarHeightValue = 49;
    expect(config.bottomBarHeightValue, 49);
    expect(config.bottomBarHeight, 49);

    // 旧版 int 档位仍能识别
    await config.prefs.setInt(PreferKey.bottomBarHeight, 2);
    expect(
      AppConfig.legacyBottomBarHeightMode(
        config.prefs.getInt(PreferKey.bottomBarHeight)!,
      ),
      56,
    );
  });

  test('设置页使用无极 Slider 而非固定档位', () {
    // 底部栏对话框已拆到独立文件（原 other_config_fragment_parts.dart）
    final dialog = File('lib/ui/config/bottom_bar_dialogs.dart')
        .readAsStringSync();

    // 布局：自动 [开关] 自定义（左自动、右自定义）
    // 文件顶部有 _describeValue helper 也用了这两个文案键，
    // 从 Switch 之后开始找 UI 里的标签位置。
    final switchPos = dialog.indexOf('Switch(');
    final autoLabel = dialog.substring(0, switchPos).lastIndexOf(
      "'bottom_bar_height_auto'.getString(context)",
    );
    final customLabel = dialog.indexOf(
      "'custom_label'.getString(context)",
      switchPos,
    );
    expect(autoLabel, greaterThan(0));
    expect(switchPos, greaterThan(autoLabel));
    expect(customLabel, greaterThan(switchPos));
    expect(dialog.contains('value: !_auto'), isTrue);
    expect(dialog.contains('SwitchListTile('), isFalse);
    // 自定义时才显示滑块 + 数值
    expect(dialog.contains('if (!_auto) ...['), isTrue);
    expect(dialog.contains('Slider('), isTrue);
    // Slider 必须 clamp 兜底，避免自动档 0.0 触发断言崩溃
    expect(dialog.contains('value: _value.clamp(min, max)'), isTrue);
    // 点击数值弹精确输入框
    expect(
      dialog.contains('onTap: () => _editValue(context, min, max)'),
      isTrue,
    );
    expect(dialog.contains('Future<void> _editValue('), isTrue);
    expect(
      dialog.contains('TextInputType.numberWithOptions(decimal: true)'),
      isTrue,
    );
    expect(dialog.contains('double.tryParse(controller.text)'), isTrue);
    // DialogRoute<double> 必须返回 double，不能是 int 0
    expect(
      dialog.contains('_auto ? 0.0 : _value'),
      isTrue,
      reason: '自动档返回 int 0 会抛 DialogRoute<double> 类型错误',
    );
    expect(dialog.contains('SimpleDialogOption('), isFalse);

    // 底部栏设置入口已从「其它」页移到「主题」页
    final setting = File('lib/ui/config/theme_config_fragment.dart')
        .readAsStringSync();
    expect(setting.contains('showBottomBarHeightDialog'), isTrue);
  });

  test('iOS 底栏 extendBody + 无二次 SafeArea，图标不再被挤扁', _safeAreaGuard);
}

/// iOS 底部栏：Scaffold 必须 extendBody，栏内部不能再套 SafeArea
/// （会二次吃掉 34pt 把图标挤扁），改用底部 padding 让图标避开
/// Home Indicator，背景由 DecoratedBox 画满含安全区的整块高度。
void _safeAreaGuard() {
  const path = 'lib/ui/main/main_activity.dart';
  final src = File(path).readAsStringSync();

  expect(src.contains('extendBody: true'), isTrue);

  final start = src.indexOf('Widget _buildBottomNav(');
  final nav = src.substring(start);
  // 栏总高 = 图标区 + 底部安全区
  expect(
    nav.contains('final barHeight = iconAreaHeight + bottomSafeArea'),
    isTrue,
  );
  expect(nav.contains('MediaQuery.viewPaddingOf(context).bottom'), isTrue);
  // 不能有内部 SafeArea（之前二次吃安全区导致图标被压扁）
  expect(nav.contains('child: SafeArea('), isFalse);
  // 用部分安全区 padding 让图标避让并填充空白，背景仍画满
  expect(
    nav.contains('padding: EdgeInsets.only(\n              bottom: DisplaySafety.bottomContentInsetOf(context),'),
    isTrue,
  );
  expect(nav.contains('height: barHeight'), isTrue);
  // 图标区必须定高，否则 Row 被拉伸到 barHeight-padding 显得过高
  expect(nav.contains('height: iconAreaHeight'), isTrue);
}
