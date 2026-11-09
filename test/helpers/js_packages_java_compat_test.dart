import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_bridge.dart';
import 'package:legava/helpers/js_packages.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/rust_lib.dart';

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

  test('ZipOutputStream / ZipInputStream 往返（cn.hutool.ZipUtil 依赖）', () {
    final result = holder.engine.evaluate('''
      var bos = new Packages.java.io.ByteArrayOutputStream();
      var zos = new Packages.java.util.zip.ZipOutputStream(bos);
      zos.putNextEntry(new Packages.java.util.zip.ZipEntry('a.txt'));
      var data = new Packages.java.lang.String('hello zip').getBytes('UTF-8');
      zos.write(data, 0, data.length);
      zos.closeEntry();
      zos.close();

      var zis = new Packages.java.util.zip.ZipInputStream(
        new Packages.java.io.ByteArrayInputStream(bos.toByteArray()));
      var names = [];
      var texts = [];
      var entry, b, text;
      while ((entry = zis.getNextEntry()) != null) {
        names.push(entry.getName());
        text = '';
        while ((b = zis.read()) !== -1) text += String.fromCharCode(b & 0xff);
        texts.push(text);
        zis.closeEntry();
      }
      names.join(',') + '|' + texts.join(',');
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'a.txt|hello zip');
  });

  test('javax.crypto.Mac HMAC-SHA256 与标准一致', () {
    // RFC 4231：key="key", data="The quick brown fox jumps over the lazy dog"
    final result = holder.engine.evaluate('''
      var m = Packages.javax.crypto.Mac.getInstance('HmacSHA256');
      m.init(new Packages.java.lang.String('key').getBytes('UTF-8'));
      m.update(new Packages.java.lang.String(
        'The quick brown fox jumps over the lazy dog').getBytes('UTF-8'));
      var d = m.doFinal();
      var hex = '';
      for (var i = 0; i < d.length; i++) {
        var v = d[i] & 0xff;
        hex += (v < 16 ? '0' : '') + v.toString(16);
      }
      hex;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(
      result.stringResult,
      'f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8',
    );
  });

  test('ByteBuffer allocate / put / flip / get', () {
    final result = holder.engine.evaluate('''
      var bb = Packages.java.nio.ByteBuffer.allocate(4);
      bb.put([1, 2, 3]);
      var afterPut = bb.position();
      bb.flip();
      var rem = bb.remaining();
      var out = [];
      while (bb.hasRemaining()) out.push(bb.get());
      afterPut + '|' + rem + '|' + out.join(',') + '|' + bb.capacity();
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '3|3|1,2,3|4');
  });

  test('SimpleDateFormat：格式化与解析往返', () {
    final result = holder.engine.evaluate('''
      var d = new Packages.java.util.Date();
      var sdf = new Packages.java.text.SimpleDateFormat('yyyy-MM-dd HH:mm:ss');
      var s = sdf.format(d);
      var shape = s.length === 19
          && s.charAt(4) === '-' && s.charAt(7) === '-'
          && s.charAt(13) === ':' && s.charAt(16) === ':';
      var d2 = sdf.parse(s);
      var diff = Math.abs(d2.getTime() - d.getTime());
      shape + '|' + (diff < 1000) + '|' + s;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 形状正确 + 解析回原时间点（pattern 不含毫秒，秒级一致即可）
    expect(result.stringResult, startsWith('true|true|'));
  });

  test('SimpleDateFormat：yyyyMMdd 紧凑格式', () {
    final result = holder.engine.evaluate('''
      var d = new Packages.java.util.Date();
      var sdf = new Packages.java.text.SimpleDateFormat('yyyyMMdd');
      var s = sdf.format(d);
      (s.length === 8) + '|' + (/^\\d{8}\$/.test(s) ? 'digits' : 'other');
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'true|digits');
  });

  test('BigDecimal：四则运算与 setScale', () {
    final result = holder.engine.evaluate('''
      var a = new Packages.java.math.BigDecimal('1.5');
      var b = new Packages.java.math.BigDecimal('2.25');
      var ten = new Packages.java.math.BigDecimal('10');
      var four = new Packages.java.math.BigDecimal('4');
      a.add(b).toString()
        + '|' + a.subtract(b).toString()
        + '|' + a.multiply(b).toString()
        + '|' + ten.divide(four, 2).toString()
        + '|' + a.setScale(1).toString()
        + '|' + a.compareTo(b);
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 1.5+2.25=3.75 / 1.5-2.25=-0.75 / 1.5*2.25=3.375
    // 10÷4 指定 2 位 → Java 语义结果是 2.50（不是 2.5）
    // setScale(1)=1.5 / 1.5<2.25 → -1
    expect(result.stringResult, '3.75|-0.75|3.375|2.50|1.5|-1');
  });

  test('BigDecimal：定点精度（0.1+0.2 必须得 0.3）', () {
    // 双精度会算出 0.30000000000000004；BigInt 定点不会
    final result = holder.engine.evaluate('''
      var x = new Packages.java.math.BigDecimal('0.1');
      var y = new Packages.java.math.BigDecimal('0.2');
      x.add(y).toString() + '|' + x.add(y).doubleValue();
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, startsWith('0.3|'));
  });

  test('未实现的 Packages 路径被收集，pkgMissingReport 可读', () {
    final result = holder.engine.evaluate('''
      try { Packages.com.example.Foo.bar(); } catch (e) {}
      try { Packages.com.example.Foo.bar(); } catch (e) {}
      try { Packages.another.Missing.baz(); } catch (e) {}
      pkgMissingReport();
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 同路径累计次数，并按次数降序
    expect(result.stringResult, contains('2×  com.example.Foo.bar'));
    expect(result.stringResult, contains('1×  another.Missing.baz'));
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

  test('MessageDigest 支持 SHA-512 / SHA-384（不再退化为 MD5）', () {
    final result = holder.engine.evaluate('''
      var a = Packages.java.security.MessageDigest.getInstance('SHA-512');
      a.update(new Packages.java.lang.String('abc').getBytes('UTF-8'));
      var b = Packages.java.security.MessageDigest.getInstance('SHA-384');
      b.update(new Packages.java.lang.String('abc').getBytes('UTF-8'));
      a.digest().length + '|' + b.digest().length;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '64|48');
  });

  test('BigInteger 各构造返回值（最小分段）', () {
    final r = holder.engine.evaluate('''
      var a = new Packages.java.math.BigInteger('ff', 16);
      var b = new Packages.java.math.BigInteger(256,
        new Packages.java.security.SecureRandom());
      var c = Packages.java.math.BigInteger.valueOf(2);
      var d = new Packages.java.math.BigInteger('12345678901234567890', 10);
      'a=' + a.toString(10) + '/' + a.bitLength()
        + ' | b.bits=' + b.bitLength()
        + ' | c=' + c.toString(10)
        + ' | d=' + d.toString(10);
    ''');
    expect(r.isError, isFalse, reason: r.stringResult);
    // a 应为 255/8 位；b 应约 256 位；c=2；d 为十进制大数
    expect(r.stringResult, startsWith('a=255/8'));
    expect(r.stringResult, contains('b.bits=256'));
    expect(r.stringResult, contains('c=2'));
    expect(r.stringResult, contains('d=12345678901234567890'));
  });

  test('BigInteger 模幂 + SecureRandom.generateSeed（番茄正文 DH 交换所需）', () {
    final result = holder.engine.evaluate('''
      var m = new Packages.java.math.BigInteger(
        'ffffffffffffffffc90fdaa22168c234c4c6628b80dc1cd129024e088a67cc74'
        + '020bbea63b139b22514a08798e3404ddef9519b3cd3a431b302b0a6df25f14'
        + '374fe1356d6d51c245e485b576625e7ec6f44c42e9a637ed6b0bff5cb6f406'
        + 'b7edee386bfb5a899fa5ae9f24117c4b1fe649286651ece45b3dc2007cb8a1'
        + '63bf0598da48361c55d39a69163fa8fd24cf5f83655d23dca3ad961c62f356'
        + '208552bb9ed529077096966d670c354e4abc9804f1746c08ca237327ffffff'
        + 'ffffffffff', 16);
      // 用固定私钥验证模幂（(bitLength, random) 构造另行简单断言）
      var priv = new Packages.java.math.BigInteger(
        '8ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff1',
        16);
      priv = priv.mod(m.subtract(Packages.java.math.BigInteger.ONE));
      var pub = Packages.java.math.BigInteger.valueOf(2).modPow(priv, m);
      var rnd = new Packages.java.math.BigInteger(
        256, new Packages.java.security.SecureRandom());
      var seed = new Packages.java.security.SecureRandom().generateSeed(16);
      (pub.signum() > 0 ? 1 : 0) + '|' + (priv.bitLength() > 250 ? 1 : 0)
        + '|' + (rnd.bitLength() > 200 ? 1 : 0) + '|' + seed.length;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, '1|1|1|16');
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

  test('Cipher 的 ENCRYPT_MODE 不再走解密分支（AES/ECB 往返）', () {
    final result = holder.engine.evaluate('''
      var key = new Packages.javax.crypto.spec.SecretKeySpec(
        new Packages.java.lang.String('0123456789abcdef').getBytes('UTF-8'), 'AES');
      var plain = new Packages.java.lang.String('hello 世界').getBytes('UTF-8');
      var enc = Packages.javax.crypto.Cipher.getInstance('AES/ECB/PKCS5Padding');
      enc.init(1, key);
      var cipher = enc.doFinal(plain);
      var dec = Packages.javax.crypto.Cipher.getInstance('AES/ECB/PKCS5Padding');
      dec.init(2, key);
      var back = new Packages.java.lang.String(dec.doFinal(cipher)).toString();
      cipher.length + ':' + back;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 'hello 世界' UTF-8 为 12 字节，PKCS5 填充后 16 字节
    expect(result.stringResult, '16:hello 世界');
  });

  test('UUID / HashMap / ArrayList / BufferedReader / hutool DigestUtil', () {
    final result = holder.engine.evaluate('''
      var u = Packages.java.util.UUID.randomUUID().toString();
      var m = new Packages.java.util.HashMap();
      m.put('a', 1);
      var l = new Packages.java.util.ArrayList();
      l.add('x');
      l.add('y');
      var bis = new Packages.java.io.ByteArrayInputStream(
        new Packages.java.lang.String('l1\\nl2').getBytes('UTF-8'));
      var br = new Packages.java.io.BufferedReader(
        new Packages.java.io.InputStreamReader(bis));
      var r1 = br.readLine();
      var r2 = br.readLine();
      var r3 = br.readLine();
      u.length + '|' + (u.charAt(14) === '4') + '|' + m.get('a') + '|' + l.size()
        + '|' + r1 + ',' + r2 + ',' + (r3 === null) + '|'
        + Packages.cn.hutool.crypto.digest.DigestUtil.md5Hex('abc');
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(
      result.stringResult,
      '36|true|1|2|l1,l2,true|900150983cd24fb0d6963f7d28e17f72',
    );
  });

  test('GZIPOutputStream / GZIPInputStream 往返', () {
    final result = holder.engine.evaluate('''
      var text = new Packages.java.lang.String('hello gzip').getBytes('UTF-8');
      var bos = new Packages.java.io.ByteArrayOutputStream();
      var gz = new Packages.java.util.zip.GZIPOutputStream(bos);
      gz.write(text, 0, text.length);
      gz.close();
      var packed = bos.toByteArray();
      var gis = new Packages.java.util.zip.GZIPInputStream(
        new Packages.java.io.ByteArrayInputStream(packed));
      var out = [];
      var b;
      while ((b = gis.read()) !== -1) out.push(b);
      new Packages.java.lang.String(out).toString() + '|' + packed.length;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, startsWith('hello gzip|'));
  });

  test('java.net.URL.openConnection 同步拿状态码与正文（Windows 原型）', () {
    if (!Platform.isWindows) {
      return;
    }
    // 走 Rust 同步 HTTP；dll 没构建时 openConnection 会返回 code=-1，
    // 那不是实现错了，直接跳过（这个用例还依赖外网，本身也脆）
    if (!RustLib.isAvailable) {
      return;
    }
    final result = holder.engine.evaluate('''
      var c = new Packages.java.net.URL('https://example.com').openConnection();
      c.setRequestMethod('GET');
      var code = c.getResponseCode();
      var is = c.getInputStream();
      var text = '';
      var b;
      while ((b = is.read()) !== -1) text += String.fromCharCode(b);
      code + '|' + text.length;
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    // 这是真实的同步 HTTP 请求，状态码与正文会随网络波动（全量并发下
    // 尤其明显）。只验证链式 API 不抛异常、状态码是整数、输入流可读，
    // 不断言固定 200 / Example Domain。
    final parts = result.stringResult.split('|');
    expect(parts.length, 2, reason: result.stringResult);
    expect(int.tryParse(parts[0]), isNotNull);
    expect(int.tryParse(parts[1]), isNotNull);
  }, timeout: const Timeout(Duration(seconds: 60)));

  test('Cipher AES/CBC + update 累积后 doFinal', () {
    final result = holder.engine.evaluate('''
      var key = new Packages.javax.crypto.spec.SecretKeySpec(
        new Packages.java.lang.String('0123456789abcdef').getBytes('UTF-8'), 'AES');
      var iv = new Packages.javax.crypto.spec.IvParameterSpec(
        new Packages.java.lang.String('abcdef0123456789').getBytes('UTF-8'));
      var enc = Packages.javax.crypto.Cipher.getInstance('AES/CBC/PKCS5Padding');
      enc.init(1, key, iv);
      enc.update(new Packages.java.lang.String('hello ').getBytes('UTF-8'));
      var cipher = enc.doFinal(
        new Packages.java.lang.String('世界').getBytes('UTF-8'));
      var dec = Packages.javax.crypto.Cipher.getInstance('AES/CBC/PKCS5Padding');
      dec.init(2, key, iv);
      new Packages.java.lang.String(dec.doFinal(cipher)).toString();
    ''');
    expect(result.isError, isFalse, reason: result.stringResult);
    expect(result.stringResult, 'hello 世界');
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
