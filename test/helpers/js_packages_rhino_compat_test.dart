// Rhino 语法兼容 + 常见 Java/Android 类回归
//
// 疫苗来源：`🏷阅文集团` 书源的 jsLib 顶层就这么写：
// ```js
// var ji = new JavaImporter()
// ji.importPackage(Packages.okhttp3)
// with(ji) {
//   function getBytes(url, headers) {
//     let client = new OkHttpClient()
//     let request = new Request.Builder().url(url).get().addHeader(k, v).build()
//     return client.newCall(request).execute().body().bytes()
//   }
// }
// let sVar = JSON.parse(!Packages.android.text.TextUtils.isEmpty(v) ? v : "{}")
// ```
// 之前 `JavaImporter` 完全没实现，jsLib 第一句就抛错 → 后面所有函数都没定义，
// 整本书源静默失效（表现为「规则返回空」而不是明确报错）。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late dynamic engine;

  setUpAll(() {
    engine = JsEngineManager.createRuntime();
    final bridge = JsBridge(engine);
    JsPackages.registerTo(bridge);
    engine.evaluate(JsPackages.jsSource);
  });

  tearDownAll(() {
    try {
      (engine as dynamic).dispose();
    } catch (_) {
      // 忽略
    }
  });

  String eval(String script) {
    final result = engine.evaluate(script) as dynamic;
    return '${result.stringResult}';
  }

  test('JavaImporter + importPackage + with 能解析短类名', () {
    final out = eval('''
      var ji = new JavaImporter();
      ji.importPackage(Packages.okhttp3);
      var ok = false;
      with (ji) {
        ok = typeof OkHttpClient === 'function' &&
             typeof Request === 'function';
      }
      String(ok);
    ''');
    expect(out, 'true');
  });

  test('importPackage 作为全局函数可用', () {
    final out = eval('''
      var ji = importPackage(Packages.okhttp3);
      String(typeof ji.OkHttpClient);
    ''');
    expect(out, 'function');
  });

  test('okhttp3 Request.Builder 链式构建', () {
    final out = eval('''
      var req = new Packages.okhttp3.Request.Builder()
        .url('https://example.com/a')
        .get()
        .addHeader('X-Test', '1')
        .build();
      JSON.stringify({u: req._url, m: req._method, h: req._headers});
    ''');
    expect(out, contains('https://example.com/a'));
    expect(out, contains('"m":"GET"'));
    expect(out, contains('"X-Test":"1"'));
  });

  test('okhttp3 POST 带 body 时方法为 POST 且 body 转 base64', () {
    final out = eval('''
      var body = Packages.okhttp3.RequestBody.create(
        Packages.okhttp3.MediaType.parse('application/json'),
        '{"a":1}'
      );
      var req = new Packages.okhttp3.Request.Builder()
        .url('https://example.com/p').post(body).build();
      JSON.stringify({m: req._method, hasBody: req._bodyB64.length > 0});
    ''');
    expect(out, contains('"m":"POST"'));
    expect(out, contains('"hasBody":true'));
  });

  test('android.text.TextUtils.isEmpty', () {
    expect(eval("String(Packages.android.text.TextUtils.isEmpty(''))"), 'true');
    expect(eval("String(Packages.android.text.TextUtils.isEmpty('a'))"), 'false');
    expect(
      eval('String(Packages.android.text.TextUtils.isEmpty(null))'),
      'true',
    );
  });

  test('LockSupport.parkNanos 不抛错（微秒级不真睡）', () {
    final out = eval('''
      Packages.java.util.concurrent.locks.LockSupport.parkNanos(1000);
      'ok';
    ''');
    expect(out, 'ok');
  });

  test('LockSupport.parkNanos 真的会等待', () {
    final sw = Stopwatch()..start();
    eval('Packages.java.util.concurrent.locks.LockSupport.parkNanos(50000000);');
    sw.stop();
    expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(30));
  });

  test('未实现的 Packages 类仍抛带类名的错误', () {
    // flutter_qjs 不抛异常，错误放在结果对象的 isError / stringResult 里
    final result = engine.evaluate('Packages.com.example.Unknown.foo();') as dynamic;
    final text = '${result.stringResult}';
    expect(result.isError == true || text.contains('未实现'), isTrue,
        reason: '实际返回: $text');
  });

  test('jsSource 里没有语法错误（能被引擎完整求值）', () {
    // 求值失败时 evaluate 会返回 isError，这里用一个已知类做冒烟
    expect(eval('String(typeof Packages.java.util.Arrays)'), 'object');
  });
}
