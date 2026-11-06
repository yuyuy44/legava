import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:legava/helpers/cache_js_binding.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

const _mockBridges = '''
  var __calls = [];
  function cacheGet(k, o) { __calls.push(['get', k, o]); return 'v_' + k; }
  function cachePut(k, v, t) { __calls.push(['put', k, v, t]); return true; }
  function cacheGetFile(k) { __calls.push(['getFile', k]); return 'f_' + k; }
  function cachePutFile(k, v, t) { __calls.push(['putFile', k, v, t]); return true; }
  function cacheDelete(k) { __calls.push(['delete', k]); return true; }
  function cacheGetFromMemory(k) { __calls.push(['getFromMemory', k]); return 'm_' + k; }
  function cachePutMemory(k, v) { __calls.push(['putMemory', k, v]); return true; }
  function cacheDeleteMemory(k) { __calls.push(['deleteMemory', k]); return true; }
''';

void main() {
  setUpAll(setupDllPath);

  test('八个方法齐全且按散参转发', () {
    final engine = JsEngineManager.createSync().createEngine('cache_binding');
    engine.evaluate(_mockBridges);
    engine.evaluate(cacheObjectScript);

    final raw = engine.evaluate('''
      JSON.stringify({
        methods: ['get','put','getFile','putFile','delete','getFromMemory',
                  'putMemory','deleteMemory'].map(function(n) {
          return typeof cache[n];
        }),
        got: cache.get('k', true),
        put: cache.put('k2', 'val'),
        file: cache.getFile('k3'),
        putFile: cache.putFile('k4', 'data'),
        del: cache.delete('k5'),
        fromMem: cache.getFromMemory('k6'),
        putMem: cache.putMemory('k7', 'data'),
        delMem: cache.deleteMemory('k8'),
        calls: __calls
      });
    ''').stringResult;
    final v = jsonDecode(raw) as Map<String, dynamic>;
    expect((v['methods'] as List).every((e) => e == 'function'), true);
    expect(v['got'], 'v_k');
    expect(v['delMem'], true);
    expect((v['calls'] as List).last, ['deleteMemory', 'k8']);
    expect((v['calls'] as List)[0], ['get', 'k', true]);
    // saveTime 省略时补 0，与 Dart 桥参数约定一致
    expect((v['calls'] as List)[1], ['put', 'k2', 'val', 0]);
  });
}
