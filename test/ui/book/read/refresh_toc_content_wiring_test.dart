import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源 java.refreshBookToc() / java.refreshContent() 断线补齐
void main() {
  String read(String path) => File(path).readAsStringSync();
  late String parts;
  late String activity;
  setUp(() {
    parts = read('lib/ui/book/read/read_book_activity_parts.dart');
    activity = read('lib/ui/book/read/read_book_activity.dart');
  });

  test('阅读页监听两个刷新事件，并调用对应的加载方法', () {
    final start = parts.indexOf('bool matchesCurrentSource(dynamic data)');
    expect(start, greaterThan(0));
    final body = parts.substring(start, start + 1400);
    expect(body.contains('EventBus.refreshBookToc'), isTrue);
    expect(body.contains('EventBus.refreshContent'), isTrue);
    expect(body.contains('loadChapterList(book.bookUrl)'), isTrue);
    expect(body.contains('loadContentAwait('), isTrue);
    expect(body.contains('forceReload: true'), isTrue);
  });

  test('按 sourceKey 过滤，空键按当前书处理', () {
    final body = parts.substring(
      parts.indexOf('bool matchesCurrentSource(dynamic data)'),
    );
    expect(body.contains('key == book.origin'), isTrue);
    expect(body.contains('key.isEmpty ||'), isTrue);
  });

  test('dispose 时取消两个订阅', () {
    expect(activity.contains('_cancelRefreshBookTocListener?.call()'), isTrue);
    expect(activity.contains('_cancelRefreshContentListener?.call()'), isTrue);
  });

  test('桥层两个 post 入口仍在', () {
    final bridge = read('lib/helpers/js_bridge.dart');
    expect(bridge.contains('postRefresh(EventBus.refreshBookToc)'), isTrue);
    expect(bridge.contains('postRefresh(EventBus.refreshContent)'), isTrue);
  });
}
