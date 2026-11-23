import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS 换图标必须把备选图标作为独立 PNG 放进 app bundle——
/// 不能放 Assets.xcassets/*.appiconset（系统不会把它复制成 bundle 根资源，
/// setAlternateIconName 会静默失败）。
void main() {
  test('备选图标 PNG 存在于 AlternateIcons 并注册进 Xcode 工程', () {
    for (var i = 1; i <= 6; i++) {
      for (final scale in ['2x', '3x']) {
        final png = File('ios/Runner/AlternateIcons/Launcher$i@$scale.png');
        expect(png.existsSync(), isTrue, reason: '缺少 ${png.path}');
        expect(png.lengthSync(), greaterThan(0));
      }
    }

    final pbx = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();
    // 6 个图标 × 2 scale，每个有 BuildFile/FileRef/Group/Resources 4 处
    for (var i = 1; i <= 6; i++) {
      for (final scale in ['2x', '3x']) {
        expect(
          pbx.contains('Launcher$i@$scale.png in Resources'),
          isTrue,
          reason: 'Launcher$i@$scale 未注册到 Copy Bundle Resources',
        );
        expect(
          pbx.contains('path = "AlternateIcons/Launcher$i@$scale.png"'),
          isTrue,
          reason: 'Launcher$i@$scale 的 FileReference 路径不对',
        );
      }
    }
  });

  test('Info.plist 声明 6 个备选图标且带 UIPrerenderedIcon', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist.contains('<key>CFBundleAlternateIcons</key>'), isTrue);
    for (var i = 1; i <= 6; i++) {
      expect(
        plist.contains('<key>Launcher$i</key>'),
        isTrue,
        reason: '缺少 Launcher$i 声明',
      );
    }
    expect(
      plist.split('<key>UIPrerenderedIcon</key>').length - 1,
      6,
      reason: '每个备选图标都应有 UIPrerenderedIcon=false',
    );
  });
}
