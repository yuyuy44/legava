import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/a_cache.dart';

const MethodChannel _pathProviderChannel =
    MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('acache_test');
    // ACache 通过 path_provider 获取基目录，这里把平台通道指向临时目录。
    // 使用 defaultBinaryMessenger 而非已废弃的 channel.setMockMethodCallHandler。
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
      if (call.method == 'getTemporaryDirectory' ||
          call.method == 'getApplicationDocumentsDirectory') {
        return tempDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ACache 基本读写', () {
    test('put / getAsString 往返', () async {
      final cache = await ACache.get(cacheName: 'basic_put');
      await cache.put('k', 'hello');

      expect(await cache.getAsString('k'), 'hello');
    });

    test('未命中的键返回 null', () async {
      final cache = await ACache.get(cacheName: 'basic_miss');
      expect(await cache.getAsString('missing'), isNull);
    });

    test('putBytes / getAsBytes 往返', () async {
      final cache = await ACache.get(cacheName: 'basic_bytes');
      final data = Uint8List.fromList([1, 2, 3, 4]);
      await cache.putBytes('b', data);

      expect(await cache.getAsBytes('b'), data);
    });

    test('同一 cacheName 复用同一实例', () async {
      final a = await ACache.get(cacheName: 'same');
      final b = await ACache.get(cacheName: 'same');
      expect(a, same(b));
    });
  });

  group('ACache 过期', () {
    test('saveTime 为 0 时不过期', () async {
      final cache = await ACache.get(cacheName: 'expire_zero');
      await cache.put('k', 'v'); // saveTime 默认 0 —— 永久

      expect(await cache.getAsString('k'), 'v');
    });

    test('超过 saveTime 后读取返回 null', () async {
      final cache = await ACache.get(cacheName: 'expire_one');
      await cache.put('k', 'v', saveTime: 1); // 1 秒后过期

      expect(await cache.getAsString('k'), 'v', reason: '未到期应可读');

      await Future<void>.delayed(const Duration(seconds: 2));

      expect(await cache.getAsString('k'), isNull, reason: '到期后应视为失效');
    });
  });

  group('ACache 删除', () {
    test('remove 删除已有键返回 true', () async {
      final cache = await ACache.get(cacheName: 'del_hit');
      await cache.put('k', 'v');

      expect(await cache.remove('k'), isTrue);
      expect(await cache.getAsString('k'), isNull);
    });

    test('remove 不存在的键返回 false', () async {
      final cache = await ACache.get(cacheName: 'del_miss');
      expect(await cache.remove('nope'), isFalse);
    });

    test('clear 清空所有键', () async {
      final cache = await ACache.get(cacheName: 'clear_all');
      await cache.put('a', '1');
      await cache.put('b', '2');

      await cache.clear();

      expect(await cache.getAsString('a'), isNull);
      expect(await cache.getAsString('b'), isNull);
    });
  });
}
