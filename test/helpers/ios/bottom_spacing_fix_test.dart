import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS 底部空白一致性：主页底栏、阅读菜单、SnackBar 三处
/// 都使用「部分安全区 + 背景铺满 / 浮层不占布局」策略。
void main() {
  test('阅读菜单底部只用部分安全区，背景铺满', () {
    final src = File('lib/ui/book/read/read_menu.dart').readAsStringSync();
    final start = src.indexOf('Widget _buildBottomBar(');
    final end = src.indexOf('/// 构建浮动按钮栏', start);
    final bar = src.substring(start, end);

    expect(bar.contains('ColoredBox('), isTrue);
    // 安全区计算已收口到 DisplaySafety（与主页底栏同源）
    expect(
      bar.contains('DisplaySafety.bottomContentInsetOf(context)'),
      isTrue,
    );
    // 不应再有 SafeArea 吃掉完整安全区
    expect(bar.contains('SafeArea('), isFalse);
  });

  test('SnackBar 使用 floating 浮层，不因底栏留白', () {
    final src = File('lib/ui/theme_adapter.dart').readAsStringSync();
    final start = src.indexOf('snackBarTheme:');
    final theme = src.substring(start, start + 600);
    expect(theme.contains('SnackBarBehavior.floating'), isTrue);
  });

  test('换图标失败原因透传，不再吞异常', () {
    final src = File('lib/helpers/launcher_icon_help.dart').readAsStringSync();
    expect(src.contains('String? lastError;'), isTrue);
    // changeIcon 方法体不能再用 catch (_) 吞掉真实错误
    final start = src.indexOf('Future<bool> changeIcon(');
    final end = src.indexOf('Future<bool> _restoreDefault', start);
    final method = src.substring(start, end);
    expect(method.contains('} catch (_) {'), isFalse);
    expect(src.contains("lastError = '换图标失败: \$e'"), isTrue);

    final ui = File('lib/ui/config/theme_config_fragment_parts.dart')
        .readAsStringSync();
    expect(ui.contains('helper.lastError'), isTrue);
  });
}
