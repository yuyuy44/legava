import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 「我的」页面自定义入口的文案对齐
///
/// 上游 MyFragment.kt Line 127-136 把两处文案分开：
/// - `customize_my` 是菜单项 / Preference 自身标题（Preference 不可见）
/// - `my_more_items` 是弹出多选对话框的 dialogTitle
///
/// 本端曾把弹窗标题也写成 `customize_my`，导致「勾选 = 移入更多页」
/// 这条语义完全没有提示。这里锁定两个 key 各自的位置与 8 语言文案。
void main() {
  const locales = ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

  Map<String, dynamic> load(String locale) =>
      jsonDecode(File('assets/i18n/$locale.json').readAsStringSync())
          as Map<String, dynamic>;

  test('8 语言都提供 customize_my 与 my_more_items，且不是同一个值', () {
    for (final locale in locales) {
      final strings = load(locale);
      final menuTitle = strings['customize_my'];
      final dialogTitle = strings['my_more_items'];
      expect(menuTitle, isA<String>(), reason: '$locale 缺 customize_my');
      expect(dialogTitle, isA<String>(), reason: '$locale 缺 my_more_items');
      expect(
        (dialogTitle as String).trim().isNotEmpty,
        isTrue,
        reason: '$locale 的 my_more_items 为空',
      );
      expect(dialogTitle, isNot(menuTitle), reason: '$locale 两处文案被复用');
    }
  });

  test('上游提供译文的 4 个语言逐字对齐 strings.xml', () {
    // 上游 values / values-zh / values-zh-rTW / values-zh-rHK
    expect(load('zh')['my_more_items'], '将选中的功能放入更多');
    expect(load('zh_TW')['my_more_items'], '將選取的功能移至更多');
    expect(load('zh_HK')['my_more_items'], '將選取的功能移至更多');
    expect(load('en')['my_more_items'], 'Move selected items to More');
    expect(load('zh')['customize_my'], '自定义我的页面');
    expect(load('zh_TW')['customize_my'], '自訂我的頁面');
    expect(load('zh_HK')['customize_my'], '自訂我的頁面');
    expect(load('en')['customize_my'], 'Customize my page');
  });

  test('按钮 tooltip 与弹窗标题使用不同 key', () {
    final source =
        File('lib/ui/main/my/my_page.dart').readAsStringSync();
    expect(source.contains("tooltip: 'customize_my'.getString(context)"), isTrue);
    expect(source.contains("title: Text('my_more_items'.getString(dialogContext))"),
        isTrue);
    // 弹窗标题不得再退回按钮文案
    expect(
      source.contains("title: Text('customize_my'.getString(dialogContext))"),
      isFalse,
    );
  });

  test('默认值对齐上游 setDefaultValue(check_update, check_beta_update)', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    expect(
      AppConfig.instance.myMoreItems,
      <String>{'check_update', 'check_beta_update'},
    );
  });
}
