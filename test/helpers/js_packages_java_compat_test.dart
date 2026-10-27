import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import 'test_setup.dart'; // setupDllPath（QuickJS 原生库）

/// `Packages.java.*` 兼容层回归
///
/// 疫苗来源：番茄系书源的 jsLib
/// ```
/// var HG_CS=Packages.java.nio.charset.Charset.forName('ISO-8859-1');
/// function HG_jb(u8){...return new Packages.java.lang.String(s).getBytes(HG_CS);}
/// function HG_md5(u8){var d=Packages.java.security.MessageDigest.getInstance('MD5');
///                     d.update(HG_jb(u8));return HG_j2u(d.digest());}
/// ```
/// 之前缺 `Charset` / `MessageDigest.update` / `BigInteger` /
/// `ByteArrayOutputStream`，jsLib 顶层就抛错，后面的函数全部未定义，
/// 调 `HG_md5` 时表现为 `TypeError: not a function`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late JavascriptRuntimeHolder holder;

  setUpAll(() async {
    holder = await JavascriptRuntimeHolder.create();
  });

  tearDownAll(() {
    holder.dispose();
  });

  test('Charset + latin1 getBytes + MessageDigest.update 与 Java 一致', () {
    // 期望：MD5('abc') = 900150983cd24fb0d6963f7d28e17f72
    final result = holder.engine.evaluate('''
      var CS = Packages.java.nio.charset.Charset.forName('ISO-8859-1');
      function jb(u8){
        var s = '';
        for (var i = 0; i < u8.length; i++) s += String.fromCharCode(u8[i] & 0xff);
        return new Packages.java.lang.String(s).getBytes(CS);
      }
      var d = Packages.java.security.MessageDigest.getInstance('MD5');
      d.update(jb([0x61, 0x62, 0x63]));
      var bytes = d.digest();
      var out = '';
      for (var i = 0; i < bytes.length; i++) {
        var b = bytes[i] & 0xff;
        out += (b < 16 ? '0' : '') + b.toString(16);
      }
      out;
    ''');

    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '900150983cd24fb0d6963f7d28e17f72');
  });

  test('latin1 编码不按 UTF-8 扩展字节（>0x7f 一比一）', () {
    final result = holder.engine.evaluate('''
      var CS = Packages.java.nio.charset.Charset.forName('ISO-8859-1');
      var b = new Packages.java.lang.String('\\u00ffA').getBytes(CS);
      b.length + ':' + (b[0] & 0xff) + ':' + (b[1] & 0xff);
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '2:255:65');
  });

  test('BigInteger 十六进制 ↔ 字节数组', () {
    final result = holder.engine.evaluate('''
      var bi = new Packages.java.math.BigInteger('00ff10', 16);
      var arr = bi.toByteArray();
      var hex = new Packages.java.math.BigInteger(1, arr).toString(16);
      arr.length + ':' + hex;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 0xff10 最高位为 1 → 需要补 0x00 保持正号
    expect(result.stringResult, '3:ff10');
  });

  test('未实现的 Java 类：调用时抛出带类名的错误（不再静默 undefined）', () {
    final result = holder.engine.evaluate('''
      var msg = '';
      try {
        Packages.java.zzz.MissingClass.someMethod(1);
      } catch (e) {
        msg = String(e);
      }
      msg;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 修复前：Packages.java.zzz 是 undefined → 调用处只报
    // "TypeError: not a function"，看不出缺哪个类
    expect(result.stringResult, contains('java.zzz.MissingClass'));
    expect(result.stringResult, contains('未实现'));
  });

  test('未实现的类仍可被 typeof 探测（书源常用写法不炸在探测阶段）', () {
    final result = holder.engine.evaluate('''
      var B = Packages.android.util.Base64;
      typeof B.encodeToString;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'function');
  });

  test('ByteArrayOutputStream.write / toByteArray', () {
    final result = holder.engine.evaluate('''
      var bos = new Packages.java.io.ByteArrayOutputStream();
      bos.write(1);
      bos.write([2, 3], 0, 2);
      bos.toByteArray().join(',');
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '1,2,3');
  });
}

/// 复用一个 QuickJS 运行时（创建成本高）
class JavascriptRuntimeHolder {
  JavascriptRuntimeHolder._(this.engine);

  final dynamic engine;

  static Future<JavascriptRuntimeHolder> create() async {
    final engine = JsEngineManager.createRuntime();
    final bridge = JsBridge(engine);
    JsPackages.registerTo(bridge);
    engine.evaluate(JsPackages.jsSource);
    return JavascriptRuntimeHolder._(engine);
  }

  void dispose() {
    try {
      (engine as dynamic).dispose();
    } catch (_) {
      // 忽略
    }
  }
}
