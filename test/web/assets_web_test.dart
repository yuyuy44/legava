import 'dart:convert' show utf8;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/web/utils/assets_web.dart';

/// 静态资源服务（对应原项目 web/utils/AssetsWeb.kt）
///
/// 锁死两条上游行为：
/// 1. **只从 assets 读**，不做文件系统/文档目录查找
///    （此前本端多加的「文档目录优先」会让旧副本盖住 assets 里的新版本，
///      修好的 WiFi 传书页在真机上不生效就是这个原因）；
/// 2. 未知后缀按 text/html 返回（对应原项目 getMimeType 的 else 分支）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMessageHandler('flutter/assets', null);
  });

  /// 只让 [wantedKey] 能读到，其它 key 一律「不存在」
  void mockAsset(String wantedKey, String content) {
    messenger.setMockMessageHandler('flutter/assets', (ByteData? message) async {
      if (message == null) return null;
      // PlatformAssetBundle 把 key 以 UTF-8 字节放在 flutter/assets 消息里
      final key = utf8.decode(
        message.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes),
      );
      if (key != wantedKey) return null;
      final bytes = Uint8List.fromList(content.codeUnits);
      return ByteData.sublistView(bytes);
    });
  }

  test('只从 assets 读取：命中时返回内容与正确的 MIME', () async {
    mockAsset('assets/web/uploadBook/index.html', '<html>ok</html>');

    final response = await AssetsWeb().getResponse('/uploadBook/index.html');
    expect(response.statusCode, 200);
    expect(response.headers['content-type'], contains('text/html'));
    expect(await response.readAsString(), '<html>ok</html>');
    // 上游不带头缓存；这里显式禁缓存，保证改完 Web 页面立刻生效
    expect(response.headers['cache-control'], contains('no-store'));
  });

  test('assets 里不存在时返回 404（不再回落文件系统）', () async {
    mockAsset('assets/web/other.html', 'x');

    final response = await AssetsWeb().getResponse('/not-exist.html');
    expect(response.statusCode, 404);
  });

  test('MIME：js/css/woff2/json，未知后缀按 text/html', () async {
    for (final entry in const {
      '/a.js': 'text/javascript',
      '/a.css': 'text/css',
      '/a.woff2': 'font/woff2',
      '/a.json': 'application/json',
      '/a.unknown': 'text/html',
    }.entries) {
      mockAsset('assets/web${entry.key}', 'x');
      final response = await AssetsWeb().getResponse(entry.key);
      expect(
        response.headers['content-type'],
        entry.value,
        reason: '${entry.key} 的 MIME 应为 ${entry.value}',
      );
    }
  });
}
