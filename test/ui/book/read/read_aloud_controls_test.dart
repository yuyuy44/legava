import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 朗读悬浮控件 4 项 - 对应上游 ReadAloudControls.kt / pref_config_aloud_controls.xml
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('配置', () {
    test('dock 默认 false，阈值默认 100 且限制在 10..500', () {
      expect(PreferKey.readAloudControlsDock, 'readAloudControlsDock');
      expect(
        PreferKey.readAloudControlsThreshold,
        'readAloudControlsThreshold',
      );
      expect(AppConfig.instance.readAloudControlsDock, isFalse);
      expect(AppConfig.instance.readAloudControlsThreshold, 100);

      AppConfig.instance.readAloudControlsThreshold = 1;
      expect(AppConfig.instance.readAloudControlsThreshold, 10);
      AppConfig.instance.readAloudControlsThreshold = 9999;
      expect(AppConfig.instance.readAloudControlsThreshold, 500);
    });
  });

  group('状态机', () {
    final activity = File(
      'lib/ui/book/read/read_book_activity.dart',
    ).readAsStringSync();

    test('累计滚动超阈值才隐藏，不再是「开 autoHide 就常隐」', () {
      expect(activity.contains('_aloudControlsHidden = true'), isTrue);
      expect(activity.contains('_aloudControlsMovement +='), isTrue);
      expect(
        activity.contains('_aloudControlsMovement >=\n            AppConfig.instance.readAloudControlsThreshold') ||
            activity.contains('AppConfig.instance.readAloudControlsThreshold'),
        isTrue,
      );
      // 旧的「开启即 return null」必须已去掉
      expect(
        activity.contains(
          'if (AppConfig.instance.readAloudControlsAutoHide) return null;',
        ),
        isFalse,
        reason: 'autoHide 现在只在超阈值后隐藏',
      );
    });

    test('翻一页累计 100（对齐上游 onMovement(100f)）', () {
      expect(activity.contains('(next - previous).abs() * 100.0'), isTrue);
    });

    test('reveal 复位 movement；reset 清掉保存位置', () {
      expect(activity.contains('void _revealAloudControls('), isTrue);
      expect(activity.contains('_aloudControlsMovement = 0'), isTrue);
      expect(activity.contains('ReadAloudControls.clearSavedPosition()'), isTrue);
    });

    test('dock 时按左右半屏贴边', () {
      expect(activity.contains('AppConfig.instance.readAloudControlsDock'),
          isTrue);
      expect(activity.contains('screen.width - width - ReadAloudControls.margin'),
          isTrue);
    });

    test('EventBus 事件驱动 reveal / reset', () {
      expect(
        EventBus.readAloudControlsReveal,
        'readAloudControlsReveal',
      );
      final parts = File(
        'lib/ui/book/read/read_book_activity_parts.dart',
      ).readAsStringSync();
      expect(parts.contains('EventBus.readAloudControlsReveal'), isTrue);
      expect(parts.contains('resetPosition: data == 1'), isTrue);
    });
  });

  group('设置页', () {
    final dialog = File(
      'lib/ui/book/read/config/read_aloud_config_dialog.dart',
    ).readAsStringSync();

    test('四项都接上了', () {
      expect(dialog.contains("'read_aloud_controls_dock'.getString"), isTrue);
      expect(dialog.contains("'read_aloud_controls_threshold'.getString"), isTrue);
      expect(dialog.contains("'read_aloud_controls_reveal'.getString"), isTrue);
      expect(dialog.contains("'read_aloud_controls_reset'.getString"), isTrue);
      expect(dialog.contains('_showThresholdPicker'), isTrue);
      expect(dialog.contains('postEvent(EventBus.readAloudControlsReveal, 0)'),
          isTrue);
      expect(dialog.contains('postEvent(EventBus.readAloudControlsReveal, 1)'),
          isTrue);
    });
  });

  test('8 语言文案齐备', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    const keys = [
      'read_aloud_controls_dock',
      'read_aloud_controls_threshold',
      'read_aloud_controls_threshold_value',
      'read_aloud_controls_reveal',
      'read_aloud_controls_reveal_summary',
      'read_aloud_controls_reset',
      'read_aloud_controls_reset_summary',
    ];
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(map[key], isA<String>(), reason: '$locale 缺 $key');
        expect((map[key] as String).trim(), isNotEmpty);
      }
    }
  });
}
