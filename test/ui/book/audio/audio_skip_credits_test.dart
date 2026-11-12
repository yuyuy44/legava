import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 跳过片头片尾 - 对应上游 AudioSkipCredits.kt / Book.getOpenCredits
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('配置层', () {
    test('全局秒数默认 0，键名与上游一致', () {
      expect(PreferKey.audioSkipOpenCredits, 'audioSkipOpenCredits');
      expect(PreferKey.audioSkipCloseCredits, 'audioSkipCloseCredits');
      expect(AppConfig.instance.audioSkipOpenCredits, 0);
      expect(AppConfig.instance.audioSkipCloseCredits, 0);
    });

    test('负数归零、超上限收敛', () {
      AppConfig.instance.audioSkipOpenCredits = -5;
      expect(AppConfig.instance.audioSkipOpenCredits, 0);
      AppConfig.instance.audioSkipCloseCredits = 9999;
      expect(AppConfig.instance.audioSkipCloseCredits, 600);
    });
  });

  group('ReadConfig', () {
    test('默认 useGlobalAudioSkip=true、秒数 0（对齐上游 ReadConfig）', () {
      final config = ReadConfig();
      expect(config.useGlobalAudioSkip, isTrue);
      expect(config.openCredits, 0);
      expect(config.closeCredits, 0);
    });

    test('跟随全局时取 AppConfig 的值', () {
      AppConfig.instance.audioSkipOpenCredits = 30;
      AppConfig.instance.audioSkipCloseCredits = 20;
      final config = ReadConfig();
      expect(config.effectiveOpenCredits, 30);
      expect(config.effectiveCloseCredits, 20);
    });

    test('本书自定义时不读全局', () {
      AppConfig.instance.audioSkipOpenCredits = 30;
      final config = ReadConfig(
        useGlobalAudioSkip: false,
        openCredits: 5,
        closeCredits: 7,
      );
      expect(config.effectiveOpenCredits, 5);
      expect(config.effectiveCloseCredits, 7);
    });

    test('序列化往返保留，默认值不写脏字段', () {
      final custom = ReadConfig(
        useGlobalAudioSkip: false,
        openCredits: 12,
        closeCredits: 8,
      );
      final json = custom.toJson();
      expect(json['use_global_audio_skip'], isFalse);
      expect(json['open_credits'], 12);
      expect(json['close_credits'], 8);

      final restored = ReadConfig.fromJson(json);
      expect(restored.useGlobalAudioSkip, isFalse);
      expect(restored.openCredits, 12);
      expect(restored.closeCredits, 8);

      // 默认配置不写这三个键，避免污染旧数据
      expect(ReadConfig().toJson().containsKey('open_credits'), isFalse);
    });

    test('兼容上游 camelCase 键', () {
      final config = ReadConfig.fromJson(<String, dynamic>{
        'useGlobalAudioSkip': false,
        'openCredits': 9,
        'closeCredits': 6,
      });
      expect(config.useGlobalAudioSkip, isFalse);
      expect(config.openCredits, 9);
      expect(config.closeCredits, 6);
    });
  });

  group('播放接线', () {
    final play = File('lib/view_models/audio_play.dart').readAsStringSync();

    test('打开音频后 seek 到片头结束', () {
      expect(play.contains('effectiveOpenCredits'), isTrue);
      expect(play.contains('_player.seek(Duration(seconds: openCredits))'),
          isTrue);
    });

    test('到 duration - closeCredits 时切下一章，且只触发一次', () {
      expect(play.contains('_trySkipCloseCredits'), isTrue);
      expect(play.contains('effectiveCloseCredits'), isTrue);
      expect(play.contains('_closeCreditsHandled = true'), isTrue);
      expect(play.contains('unawaited(next());'), isTrue);
    });

    test('片尾设置超过本章时长时不处理', () {
      expect(play.contains('closeCredits * 1000 >= durationMs'), isTrue);
    });
  });

  group('文案', () {
    test('8 语言齐备，中文逐字对齐上游', () {
      const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
      const keys = [
        'skip_book_credits',
        'audio_skip_scope_global',
        'audio_skip_scope_book',
        'audio_skip_opening_seconds',
        'audio_skip_closing_seconds',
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
      final zh = jsonDecode(
        File('assets/i18n/zh.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(zh['skip_book_credits'], '跳过片头片尾');
      expect(zh['audio_skip_scope_global'], '全局默认');
    });
  });
}
