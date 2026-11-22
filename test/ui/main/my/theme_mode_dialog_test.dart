import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 主题模式弹窗选中态必须与弹窗自身主题一致：
/// 之前用外部 context 的 colorScheme.primary 硬编码着色，iOS 上新 Route
/// 的配色不同，导致选中项文字/图标/勾选同时不可见（Windows 无此问题）。
void main() {
  late String src;

  setUpAll(() {
    src = File('lib/ui/main/my/my_page.dart').readAsStringSync();
  });

  test('选中态不硬编码外部 context 的主色', () {
    final start = src.indexOf('void _showThemeModeDialog()');
    expect(start, greaterThan(0));
    final end = src.indexOf('/// 切换主题模式', start);
    final dialog = src.substring(start, end);

    expect(dialog.contains('colorScheme.primary'), isFalse);
    expect(dialog.contains('primaryColor'), isFalse);
    // 勾选图标走主题默认前景色（与项目其它选择弹窗一致）
    expect(dialog.contains('const Icon(Icons.check, size: 20)'), isTrue);
    expect(dialog.contains('Icon(Icons.check, color:'), isFalse);
  });

  test('选中态用加粗区分，四项主题选项仍在', () {
    final start = src.indexOf('void _showThemeModeDialog()');
    final end = src.indexOf('/// 切换主题模式', start);
    final dialog = src.substring(start, end);

    expect(dialog.contains('FontWeight.bold'), isTrue);
    for (final key in ['flow_sys', 'theme_light', 'theme_dark', 'e_ink_mode']) {
      expect(src.contains("labelKey: '$key'"), isTrue, reason: key);
    }
  });

  test('弹窗内文案用 dialogContext 而非外部 context', () {
    final start = src.indexOf('void _showThemeModeDialog()');
    final end = src.indexOf('/// 切换主题模式', start);
    final dialog = src.substring(start, end);

    expect(dialog.contains("'theme_mode'.getString(dialogContext)"), isTrue);
    expect(dialog.contains("option.labelKey.getString(dialogContext)"), isTrue);
  });
}
