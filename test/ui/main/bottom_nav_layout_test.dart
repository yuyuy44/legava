import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('主页面 body 预留底栏高度，避免书架/订阅源底部列表被遮挡', () {
    final src = File('lib/ui/main/main_activity.dart').readAsStringSync();
    expect(src.contains('extendBody: true'), isTrue);
    expect(
      src.contains(
        'padding: EdgeInsets.only(bottom: _bottomNavHeight(context))',
      ),
      isTrue,
    );
    expect(src.contains('static double _bottomNavHeight('), isTrue);
  });

  test('底部导航栏在图标下方显示四个标签', () {
    final src = File('lib/ui/main/main_activity.dart').readAsStringSync();
    expect(src.contains('_navLabelHeight = 20.0'), isTrue);
    expect(src.contains('tab.labelKey.getString(context)'), isTrue);
    expect(src.contains('height: iconAreaHeight + _navLabelHeight'), isTrue);
    expect(
      src.contains('barHeight = iconAreaHeight + _navLabelHeight'),
      isTrue,
    );
  });

  test('黑底白字提示弹窗高度限制在屏幕 1/3 内', () {
    final src = File('lib/utils/app_toast.dart').readAsStringSync();
    expect(src.contains('MediaQuery.sizeOf(ctx).height / 3 - 48'), isTrue);
    expect(src.contains('ConstrainedBox('), isTrue);
    expect(src.contains('SingleChildScrollView('), isTrue);
  });
}
