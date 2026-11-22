import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 更换图标功能的一致性护栏：
/// - Android alias 必须指向各自 @mipmap/launcherN（资源已齐备，旧 TODO 过时）
/// - Dart 层要用 deferUntilBackground + applyPendingIcon 避免 OEM 踢回桌面
/// - 预览色写在 IconInfo 里，UI 不再硬编码一长串 if/else
void main() {
  test('Android activity-alias 指向各自的 launcherN 图标', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    for (var i = 1; i <= 6; i++) {
      final aliasBlock = RegExp(
        '<activity-alias\\s+android:name="Launcher$i"[\\s\\S]*?</activity-alias>',
      ).firstMatch(manifest);
      expect(aliasBlock, isNotNull, reason: '缺少 Launcher$i alias');
      expect(
        aliasBlock!.group(0)!.contains('@mipmap/launcher$i'),
        isTrue,
        reason: 'Launcher$i 应指向 @mipmap/launcher$i 而非默认图标',
      );
    }
    expect(manifest.contains('资源文件缺失'), isFalse, reason: '过时 TODO 应删除');
  });

  test('mipmap launcher1~6 资源齐备', () {
    const dir = 'android/app/src/main/res/mipmap-anydpi-v26';
    for (var i = 1; i <= 6; i++) {
      expect(
        File('$dir/launcher$i.xml').existsSync(),
        isTrue,
        reason: '缺少 launcher$i.xml',
      );
    }
  });

  test('Dart 层用后台延迟切换并在 paused 时应用', () {
    final help = File('lib/helpers/launcher_icon_help.dart').readAsStringSync();
    expect(help.contains('deferUntilBackground: Platform.isAndroid'), isTrue);
    expect(
      help.contains('DynamicAppIconFlutterPlus.applyPendingIcon()'),
      isTrue,
    );
    expect(
      help.contains('DynamicAppIconFlutterPlus.getAvailableIcons'),
      isFalse,
      reason: '图标列表以静态 availableIcons 为准，含默认项与预览色',
    );

    final lifecycle = File('lib/helpers/lifecycle_help.dart')
        .readAsStringSync();
    final paused = RegExp(
      'AppLifecycleState.paused[\\s\\S]{0,200}applyPendingIcon',
    ).hasMatch(lifecycle);
    expect(paused, isTrue, reason: 'paused 时应应用待生效的图标切换');
  });

  test('六个备选图标预览色与默认图标定义齐备', () {
    final help = File('lib/helpers/launcher_icon_help.dart').readAsStringSync();
    expect(help.contains('key: defaultIconKey'), isTrue);
    for (final key in [
      'Launcher1',
      'Launcher2',
      'Launcher3',
      'Launcher4',
      'Launcher5',
      'Launcher6',
    ]) {
      expect(help.contains("key: '$key'"), isTrue, reason: key);
    }
    final previewCount = RegExp(r'previewColor: 0xFF').allMatches(help).length;
    expect(previewCount, 7);
  });
}
