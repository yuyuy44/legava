import 'package:flutter_test/flutter_test.dart';

import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  setUpAll(setupDllPath);

  test('全局桥把 java.refreshExplore 转成刷新事件', () async {
    final manager = JsEngineManager.createSync();
    final engine = manager.createEngine('refresh_explore_bridge');

    final source = BookSource();
    source.bookSourceUrl = 'https://example.com';
    source.bookSourceName = '示例源';
    // 与 evalJS / 发现页一致：让 JsExtensions 知道当前书源
    source.source = source;
    final bridge = JsBridge(engine, jsExt: source);
    bridge.registerAllSync();

    dynamic received = 'NOT_CALLED';
    final dispose = observeEvent(EventBus.refreshExplore, (dynamic e) {
      received = e;
    });

    final r = engine.evaluate('javaRefreshExplore();');
    expect(r.isError, false);
    expect(r.stringResult, 'true');
    // broadcast StreamController 的 add 异步派发，等一个微任务
    await Future<void>.delayed(Duration.zero);
    expect(received, 'https://example.com');
    dispose();
  });
}
