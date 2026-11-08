import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/wake_lock_policy.dart';

/// 平台功能规则：只支持 Android 的功能要么补全到 iOS/全平台，要么删除，
/// 不允许留「置灰 + 不支持提示」的入口。
///
/// 同时锁住唤醒锁已补全为全平台、配置链不再断。
void main() {
  String read(String path) => File(path).readAsStringSync();

  group('唤醒锁补全为全平台', () {
    test('两条配置来源取并集', () {
      expect(
        shouldEnableWakeLock(
          configUseWakeLock: false,
          appConfigEnabled: false,
        ),
        isFalse,
      );
      expect(
        shouldEnableWakeLock(
          configUseWakeLock: true,
          appConfigEnabled: false,
        ),
        isTrue,
      );
      expect(
        shouldEnableWakeLock(
          configUseWakeLock: false,
          appConfigEnabled: true,
        ),
        isTrue,
      );
    });

    test('Web 服务代码不再把唤醒锁限定为 Android', () {
      final source = read('lib/services/web_service.dart');
      expect(source.contains('config.useWakeLock && Platform.isAndroid'), isFalse);
      expect(source.contains('if (Platform.isAndroid) {\n      try {\n        await WakelockPlus.enable()'),
          isFalse);
      expect(source, contains('applyWakeLockSetting'));
    });
  });

  group('Android 专属功能入口已删除', () {
    test('设置页不再有置灰提示与被删开关', () {
      for (final path in [
        'lib/ui/config/other_config_fragment.dart',
        'lib/ui/config/theme_config_fragment.dart',
      ]) {
        final source = read(path);
        expect(source, isNot(contains("platform_not_supported")));
        expect(source, isNot(contains('add_to_text_context_menu_t')));
        expect(source, isNot(contains('immersive_navigation_bar')));
        expect(source, isNot(contains('immersive_status_bar')));
      }
    });

    test('关于页不再有仅 Android 的堆转储入口', () {
      final source = read('lib/ui/about/about_activity.dart');
      expect(source, isNot(contains("title: 'create_heap_dump'")));
      expect(source, isNot(contains("only_support_android")));
    });

    test('朗读设置不再有仅 Android 的系统 TTS 设置入口', () {
      final source = read('lib/ui/book/read/config/read_aloud_config_dialog.dart');
      expect(source, isNot(contains('sys_tts_settings')));
      expect(source, isNot(contains('_openSystemTtsSettings')));
    });

    test('换图标入口仅在 Android/iOS 显示', () {
      final source = read('lib/ui/config/theme_config_fragment.dart');
      expect(
        source,
        contains('if (Platform.isAndroid || Platform.isIOS)'),
      );
    });
  });

  test('配置常量与索引已同步清理', () {
    final keys = read('lib/constants/prefer_key.dart');
    expect(keys, isNot(contains("const String processText")));
    expect(keys, isNot(contains('const String immNavigationBar')));
    expect(keys, isNot(contains('const String transparentStatusBar')));

    final index = read('lib/ui/config/settings_search_index.dart');
    for (final key in [
      'add_to_text_context_menu_t',
      'immersive_status_bar',
      'immersive_navigation_bar',
    ]) {
      expect(index, isNot(contains("titleKey: '$key'")));
    }
  });
}
