// 状态栏隐藏持久化 + 预览跟随回归
//
// 1) upLayoutInDisplayCutoutMode 曾无条件显示状态栏，覆盖持久化的隐藏设置
// 2) 预览是独立路由，需自行施加方向/系统栏/图标亮度，与真实页一致
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('刘海屏适配后立即按持久化设置重设系统栏可见性', () {
    final src = read('lib/ui/book/read/base_read_book_activity.dart');
    final start = src.indexOf('void upLayoutInDisplayCutoutMode()');
    final body = src.substring(start, start + 700);
    expect(
      body.contains('upSystemUiVisibility();'),
      isTrue,
      reason: '设完 cutout 模式必须重设，否则隐藏状态栏被覆盖',
    );
    // edgeToEdge 不能再写死 overlays:[top,bottom]
    expect(body.contains('overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom]'), isFalse);
  });

  test('阅读页 onResume 重设系统栏可见性', () {
    final src = read('lib/ui/book/read/read_book_activity.dart');
    final start = src.indexOf('AppLifecycleState.resumed');
    final body = src.substring(start, start + 1600);
    expect(body.contains('upSystemUiVisibility();'), isTrue);
  });

  test('预览页跟随状态栏/方向/图标亮度设置', () {
    final src = read('lib/ui/book/read/config/read_style_preview.dart');
    expect(src.contains('_applyPreviewSystemUi();'), isTrue);
    expect(src.contains('applyReaderOrientation();'), isTrue);
    // 图标亮度与真实页同源 AppConfig.isNightTheme，不用 durConfig.darkStatusIcon
    expect(src.contains('AppConfig.instance.isNightTheme'), isTrue);
    expect(src.contains('AnnotatedRegion<SystemUiOverlayStyle>'), isTrue);
    expect(src.contains('_restorePreviewSystemUi();'), isTrue);
  });

  test('屏幕方向与真实阅读页共用同一实现', () {
    final base = read('lib/ui/book/read/base_read_book_activity.dart');
    final helper = read('lib/helpers/ui/reader_orientation.dart');
    expect(base.contains('void setOrientation() => applyReaderOrientation();'), isTrue);
    for (final orientation in ['portraitUp', 'landscapeLeft', 'portraitDown']) {
      expect(helper.contains(orientation), isTrue, reason: orientation);
    }
  });
}
