import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 底部栏安全区护栏：禁止写死屏幕尺寸、禁止 body 内栏重复留白
void main() {
  test('DisplaySafety 提供统一的动态底部规则', () {
    final src = File('lib/helpers/ui/display_safety.dart').readAsStringSync();
    expect(src.contains('static double bottomInsetOf('), isTrue);
    expect(src.contains('static double bottomContentInsetOf('), isTrue);
    // 留白必须是完整动态安全区（iOS 原生 TabBar 行为），不能写死数值
    final m = src.substring(src.indexOf('bottomContentInsetOf'));
    expect(m.contains('bottomInsetOf(context)'), isTrue);
    expect(m.contains('* 0.4'), isFalse,
        reason: '底部栏不应只留部分安全区，图标会压进手势条');
  });

  test('SelectActionBar 不再重复计算底部安全区', () {
    final src = File('lib/ui/widget/select_action_bar.dart')
        .readAsStringSync();
    expect(src.contains('MediaQuery.of(context)'), isFalse,
        reason: 'body 内栏不应读 MediaQuery 重复留白');
    expect(src.contains('padding: const EdgeInsets.fromLTRB(16, 8, 16, 8)'),
        isTrue);
  });

  test('body 内底部栏不得写死 bottom inset', () {
    // 这些页面都是 Scaffold.body Column 末尾，框架已避让安全区
    const bodyBarPages = [
      'lib/ui/book/toc/rule/txt_toc_rule_activity.dart',
      'lib/ui/highlight/highlight_rule_page.dart',
      'lib/ui/replace/replace_rule_activity.dart',
    ];
    for (final path in bodyBarPages) {
      final src = File(path).readAsStringSync();
      expect(src.contains('padding.bottom'), isFalse,
          reason: '$path 的 body 内栏不应再加 padding.bottom');
      expect(src.contains('viewPaddingOf'), isFalse,
          reason: '$path 的 body 内栏不应重复读 viewPadding');
    }
  });

  test('延伸到物理底的栏统一调用 DisplaySafety 比例', () {
    for (final path in [
      'lib/ui/main/main_activity.dart',
      'lib/ui/book/read/read_menu.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains('DisplaySafety.bottomContentInsetOf(context)'),
          isTrue, reason: '$path 未使用统一比例方法');
      expect(RegExp(r'\*\s*0\.4').hasMatch(src), isFalse,
          reason: '$path 仍有写死的 0.4 倍率');
    }
  });
}
