import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/import_url_cache.dart';

void main() {
  setUp(() async {
    // ImportUrlCache 通过 AppConfig.instance.prefs 访问 SharedPreferences，
    // 测试中用内存实现替代平台通道
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
  });

  // 每个用例使用独立 key，避免相互干扰
  const key = 'testUrlCacheKey';

  group('ImportUrlCache', () {
    test('无缓存时返回空列表', () {
      expect(ImportUrlCache.getUrls(key), isEmpty);
    });

    test('addUrl 插入到列表头部', () {
      ImportUrlCache.addUrl(key, 'a');
      ImportUrlCache.addUrl(key, 'b');

      // 后添加的在前
      expect(ImportUrlCache.getUrls(key), ['b', 'a']);
    });

    test('addUrl 去重并把已有项移到头部', () {
      ImportUrlCache.addUrl(key, 'a');
      ImportUrlCache.addUrl(key, 'b');
      ImportUrlCache.addUrl(key, 'a'); // 重复添加

      expect(ImportUrlCache.getUrls(key), ['a', 'b']);
    });

    test('最多保留 20 条', () {
      for (var i = 0; i < 25; i++) {
        ImportUrlCache.addUrl(key, 'url$i');
      }

      final urls = ImportUrlCache.getUrls(key);
      expect(urls.length, 20);
      // 最新添加的应在最前
      expect(urls.first, 'url24');
    });

    test('空 URL 不会被加入', () {
      ImportUrlCache.addUrl(key, '');
      expect(ImportUrlCache.getUrls(key), isEmpty);
    });

    test('removeUrl 移除指定项', () {
      ImportUrlCache.addUrl(key, 'a');
      ImportUrlCache.addUrl(key, 'b');
      ImportUrlCache.removeUrl(key, 'a');

      expect(ImportUrlCache.getUrls(key), ['b']);
    });

    test('getUrls 会过滤空白项', () {
      // 直接写入含空白片段的数据，验证解析时过滤
      unawaited(AppConfig.instance.prefs.setString(key, 'a,,  ,b'));
      expect(ImportUrlCache.getUrls(key), ['a', 'b']);
    });

    test('默认记录搜索历史', () {
      expect(AppConfig.instance.recordSearchHistory, isTrue);
    });

    test('关闭记录后不再写入新 URL，但已有历史仍可读', () {
      ImportUrlCache.addUrl(key, 'old');
      AppConfig.instance.recordSearchHistory = false;

      ImportUrlCache.addUrl(key, 'new');

      expect(ImportUrlCache.getUrls(key), ['old']);
    });

    test('显示开关与记录开关相互独立', () {
      AppConfig.instance.showSearchHistory = false;
      expect(AppConfig.instance.recordSearchHistory, isTrue);
      AppConfig.instance.recordSearchHistory = false;
      expect(AppConfig.instance.showSearchHistory, isFalse);
    });
  });
}
