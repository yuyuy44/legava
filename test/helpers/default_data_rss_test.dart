import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rss_source.dart';

/// 内置默认订阅源（对齐上游 DefaultData.rssSources）
///
/// 背景：legava 曾把默认订阅源改为「仅网络索引」且索引地址为空，
/// 新用户 RSS 页冷启动为空；上游则始终随包内置
/// `app/src/main/assets/defaultData/rssSources.json`。本测试锁定：
/// 1. 资源文件随包存在且可被 RssSource.fromJson 正确解析（camelCase 上游格式）；
/// 2. 字段与上游语义一致（singleUrl/enableJs/分组等），避免后续改动丢失。
///
/// 刻意使用 dart:io 读取而非 rootBundle：纯 Dart 测试更稳定（与
/// i18n_test_helper.dart 同一约定）。
void main() {
  group('内置默认订阅源 assets/defaultData/rssSources.json', () {
    late List<dynamic> raw;

    setUpAll(() {
      final file = File('assets/defaultData/rssSources.json');
      expect(
        file.existsSync(),
        isTrue,
        reason: '缺失内置默认源文件（应与上游 defaultData/rssSources.json 一致）',
      );
      raw = jsonDecode(file.readAsStringSync()) as List<dynamic>;
    });

    test('数量与上游一致，且每条均为单URL源', () {
      expect(raw, hasLength(4));
      final sources = raw
          .map((e) => RssSource.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      for (final source in sources) {
        expect(source.sourceUrl, isNotEmpty);
        expect(source.sourceName, isNotEmpty);
        expect(source.sourceGroup, 'legado');
        expect(source.singleUrl, isTrue, reason: '上游 4 条默认源均为 singleUrl');
        expect(source.enabled, isTrue);
        expect(source.enableJs, isTrue);
      }
      expect(
        sources.map((s) => s.sourceName),
        containsAll(<String>['使用说明', '小说拾遗', 'Meow云', '烏雲净化']),
      );
    });

    test('上游 camelCase 键名可被 fromJson 解析（不依赖 export 格式）', () {
      final first = raw.first as Map<String, dynamic>;
      // 上游 GSON/camelCase 键名
      expect(first.keys, contains('sourceUrl'));
      expect(first.keys, contains('sourceName'));
      expect(first.keys, contains('singleUrl'));
      final source = RssSource.fromJson(first);
      expect(source.sourceUrl, first['sourceUrl']);
      expect(source.sourceName, first['sourceName']);
      expect(source.singleUrl, first['singleUrl']);
      expect(source.enableJs, first['enableJs']);
    });
  });
}
