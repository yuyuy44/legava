import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 上游用 Toast 浮层（不参与布局、不依赖 Scaffold），本端通过
/// toastification + 统一 AppToast 实现同样效果，替代会顶起底栏的 SnackBar。
void main() {
  test('AppToast 纯消息走浮层，不依赖 context/ScaffoldMessenger', () {
    final src = File('lib/utils/app_toast.dart').readAsStringSync();
    expect(
      src.contains('import \'package:toastification/toastification.dart\';'),
      isTrue,
    );
    expect(src.contains('toastification.show('), isTrue);
    expect(
      src.contains('Alignment.topCenter : Alignment.bottomCenter'),
      isTrue,
    );

    // show / showMessenger / showMessage 都转发到浮层
    // 三个纯消息入口都转发到 _showFloating（用下一个 static 方法作边界）
    for (final method in ['show(', 'showMessenger(', 'showMessage(']) {
      final start = src.indexOf('static void $method');
      expect(start, greaterThan(0), reason: '缺少 $method');
      final next = src.indexOf('static void ', start + 10);
      final end = next > 0 ? next : src.length;
      expect(
        src.substring(start, end).contains('_showFloating('),
        isTrue,
        reason: '$method 未走浮层',
      );
    }
  });

  test('带操作按钮的提示保留 floating SnackBar（需交互）', () {
    final src = File('lib/utils/app_toast.dart').readAsStringSync();
    expect(src.contains('SnackBarBehavior.floating'), isTrue);
    expect(src.contains('SnackBarAction('), isTrue);
  });

  test('ToastificationWrapper 已挂在应用根部', () {
    final src = File('lib/legava_app.dart').readAsStringSync();
    expect(src.contains('ToastificationWrapper('), isTrue);
  });

  test('脚本全局 toast 已切换到浮层，不再走 SnackBar', () {
    final src = File('lib/helpers/js_extensions.dart').readAsStringSync();
    final start = src.indexOf('void _showToast(');
    final end = src.indexOf('\n}', start);
    final method = src.substring(start, end);
    expect(method.contains('AppToast.showMessage('), isTrue);
    expect(method.contains('ScaffoldMessenger'), isFalse);
    expect(method.contains('addPostFrameCallback'), isFalse);
  });
}
