// iOS 分享文件落 inbox：保留原名并用序号消歧
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('inbox 文件不加 UUID 前缀', () {
    final src = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(src.contains('UUID().uuidString'), isFalse);
    expect(src.contains('var index = 1'), isTrue);
    expect(src.contains('appendingPathComponent(name)'), isTrue);
  });

  test('冷启动 Scene 转发文件 URL 且只清理系统 Inbox 原件', () {
    final scene = File('ios/Runner/SceneDelegate.swift').readAsStringSync();
    expect(scene.contains('willConnectTo'), isTrue);
    expect(scene.contains('connectionOptions.urlContexts'), isTrue);
    final app = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    expect(app.contains('seenIncomingFiles'), isTrue);
    expect(app.contains('url.path.contains("/Inbox/")'), isTrue);
    expect(app.contains('removeItem(at: url)'), isTrue);
  });
}
