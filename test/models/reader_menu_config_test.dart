import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/reader_menu_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 阅读菜单配置 - 对应上游 ReaderMenuConfig.kt / ReaderMenuItem.kt
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('动作定义', () {
    test('19 个动作，key 与上游 ReaderMenuItem 一致', () {
      expect(ReaderMenuConfig.allKeys, <String>[
        'bookmark',
        'highlightRule',
        'editContent',
        'pageAnim',
        'getProgress',
        'coverProgress',
        'reverseContent',
        'simulatedReading',
        'replace',
        'sameTitleRemoved',
        'reSegment',
        'delRubyTag',
        'delHTag',
        'imageStyle',
        'reimportSource',
        'updateToc',
        'effectiveReplaces',
        'log',
        'help',
      ]);
    });

    test('replace 展开成两个菜单项，与上游 menuIds 对应', () {
      final replace = ReaderMenuConfig.byKey['replace']!;
      expect(replace.values, <String>['toggle_replace', 'manual_replace_rule']);
      expect(replace.checkable, isTrue);
    });
  });

  group('normalized', () {
    test('默认全部在一级', () {
      final config = ReaderMenuConfig.defaultConfig().normalized();
      expect(config.primary, ReaderMenuConfig.allKeys);
      expect(config.more, isEmpty);
    });

    test('去重、剔除未知键、缺失键补到一级末尾', () {
      final config = const ReaderMenuConfig(
        primary: ['help', 'help', 'notExist', 'bookmark'],
        more: ['log', 'help'],
      ).normalized();
      // 前两个保留顺序并去重，未知键丢弃
      expect(config.primary.take(2), <String>['help', 'bookmark']);
      expect(config.more, <String>['log']);
      // 其余已知键补到一级末尾；log 已在 more，不再进 primary
      expect(
        config.primary.length,
        ReaderMenuConfig.allKeys.length - config.more.length,
      );
      expect(config.primary.contains('log'), isFalse);
      expect(config.primary.toSet().length, config.primary.length);
    });
  });

  group('resolve', () {
    test('按可见性过滤', () {
      final config = ReaderMenuConfig.defaultConfig();
      final online = config.resolve((item) => item.key != 'delRubyTag');
      expect(
        online.primary.map((item) => item.key),
        isNot(contains('delRubyTag')),
      );
      expect(online.primary.length, ReaderMenuConfig.allKeys.length - 1);

      final none = config.resolve((item) => false);
      expect(none.primary, isEmpty);
      expect(none.more, isEmpty);
    });

    test('more 里的动作渲染到子菜单', () {
      // 把 log/help 收进更多（其余保持一级）
      final config = ReaderMenuConfig(
        primary: [
          for (final key in ReaderMenuConfig.allKeys)
            if (key != 'log' && key != 'help') key,
        ],
        more: ['log', 'help'],
      );
      final resolved = config.resolve((item) => true);
      expect(resolved.more.map((item) => item.key), <String>['log', 'help']);
      expect(resolved.primary.map((item) => item.key), isNot(contains('log')));
    });
  });

  group('序列化', () {
    test('JSON 往返保留 more 分区', () {
      final config = ReaderMenuConfig(
        primary: [
          for (final key in ReaderMenuConfig.allKeys)
            if (key != 'log') key,
        ],
        more: ['log'],
      );
      final restored = ReaderMenuConfig.fromJson(config.toJsonString());
      expect(restored.more, <String>['log']);
      expect(restored.primary, config.primary);
    });

    test('空串/非法 JSON 回落默认', () {
      expect(
        ReaderMenuConfig.fromJson('').primary,
        ReaderMenuConfig.allKeys,
      );
      expect(
        ReaderMenuConfig.fromJson('{bad json').primary,
        ReaderMenuConfig.allKeys,
      );
    });

    test('fromOrdered 按当前顺序拆分 primary/more', () {
      final all = List<String>.from(ReaderMenuConfig.allKeys);
      final config = ReaderMenuConfig.fromOrdered(
        orderedKeys: all,
        primaryKeys: all.where((key) => key != 'bookmark').toSet(),
      );
      expect(config.more, <String>['bookmark']);
      expect(config.primary.length, all.length - 1);
      expect(config.primary.contains('bookmark'), isFalse);
    });
  });

  group('AppConfig 读写', () {
    test('键名与上游一致，默认全部一级', () {
      expect(PreferKey.readerMenuConfig, 'readerMenuConfig');
      expect(
        AppConfig.instance.readerMenuConfig.primary,
        ReaderMenuConfig.allKeys,
      );
    });

    test('写入后能被读回（存的是 JSON 字符串）', () {
      AppConfig.instance.readerMenuConfig = const ReaderMenuConfig(
        primary: ['bookmark'],
        more: ['help'],
      );
      final restored = AppConfig.instance.readerMenuConfig;
      expect(restored.primary.first, 'bookmark');
      expect(restored.more, contains('help'));
    });
  });

  group('接线护栏', () {
    test('阅读菜单按配置渲染并支持更多子菜单', () {
      final menu = File(
        'lib/ui/book/read/read_menu.dart',
      ).readAsStringSync();
      expect(menu.contains('AppConfig.instance.readerMenuConfig.resolve'),
          isTrue);
      expect(menu.contains('_moreMenuValue'), isTrue);
      expect(menu.contains("'more_options'.getString(context)"), isTrue);
      expect(menu.contains('_isMenuItemVisible'), isTrue);
    });

    test('更多设置里有入口，对话框可勾选与拖动', () {
      final more = File(
        'lib/ui/book/read/config/more_config_dialog.dart',
      ).readAsStringSync();
      expect(more.contains("'reader_menu_config'.getString(context)"), isTrue);
      expect(more.contains('showReaderMenuConfigDialog(context)'), isTrue);

      final dialog = File(
        'lib/ui/book/read/config/reader_menu_config_dialog.dart',
      ).readAsStringSync();
      expect(dialog.contains('ReorderableListView'), isTrue);
      expect(dialog.contains('CheckboxListTile'), isTrue);
      expect(dialog.contains('ReaderMenuConfig.fromOrdered'), isTrue);
    });

    test('8 语言文案齐备，简中逐字对齐上游', () {
      const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
      for (final locale in locales) {
        final map = jsonDecode(
          File('assets/i18n/$locale.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        expect(map['reader_menu_config'], isA<String>(), reason: '$locale 缺失');
        expect((map['reader_menu_config'] as String).trim(), isNotEmpty);
      }
      final zh = jsonDecode(
        File('assets/i18n/zh.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(zh['reader_menu_config'], '自定义阅读菜单');
    });
  });
}
