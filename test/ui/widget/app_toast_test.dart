import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 上游用 Toast 浮层（不参与布局、不依赖 Scaffold），本端通过
/// toastification + AppToast 实现同样效果，替代会顶起底栏的 SnackBar。
void main() {
  test('AppToast 用 toastification 浮层，底部对齐不推挤布局', () {
    final src = File('lib/ui/widget/toast/app_toast.dart').readAsStringSync();
    expect(src.contains('toastification.show('), isTrue);
    expect(src.contains('alignment: Alignment.bottomCenter'), isTrue);
    expect(src.contains('showProgressBar: false'), isTrue);
    // 不依赖 BuildContext / ScaffoldMessenger（检查代码，注释里会提到）
    final sig = src.substring(
      src.indexOf('void showAppToast('),
      src.indexOf('void showAppToast(') + 200,
    );
    expect(sig.contains('BuildContext'), isFalse);
    expect(src.contains('ScaffoldMessenger'), isFalse);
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
    expect(method.contains('showAppToast('), isTrue);
    expect(method.contains('ScaffoldMessenger'), isFalse);
    expect(method.contains('addPostFrameCallback'), isFalse);
  });
}
