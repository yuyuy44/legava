import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/shared_js_scope.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';

import '../helpers/test_setup.dart';

/// CryptoJS 回归（对应上游 assets/scripts/cryptojs.min.js）
///
/// 书源 jsLib / 规则里大量使用 CryptoJS.MD5 / AES / DES，
/// 缺少它这类源整块不可用。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  test('CryptoJS 摘要与 AES 加解密可用', () async {
    final lib = await SharedJsScope.loadCryptoJs();
    expect(lib, isNotNull, reason: 'CryptoJS 资源应能加载');

    final runtime = JsEngineManager.createRuntime();
    runtime.evaluate(lib!);
    runtime.evaluate(SharedJsScope.cryptoJsRandomPatch);

    final md5 = runtime
        .evaluate("CryptoJS.MD5('hello').toString()")
        .stringResult
        .toLowerCase();
    expect(md5, '5d41402abc4b2a76b9719d911017c592');

    final sha256 = runtime
        .evaluate("CryptoJS.SHA256('hello').toString()")
        .stringResult
        .toLowerCase();
    expect(
      sha256,
      '2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824',
    );

    // WordArray.random 在 QuickJS 无 crypto 时必须还能工作（AES 生成 IV 用）
    final random = runtime
        .evaluate('CryptoJS.lib.WordArray.random(16).toString()')
        .stringResult;
    expect(random.length, 32);

    // AES 往返
    final roundTrip = runtime.evaluate('''
      (function() {
        var ct = CryptoJS.AES.encrypt('原文内容', '1234567890123456').toString();
        var pt = CryptoJS.AES.decrypt(ct, '1234567890123456').toString(CryptoJS.enc.Utf8);
        return pt;
      })()
    ''');
    expect(roundTrip.stringResult, '原文内容');
  }, timeout: const Timeout(Duration(seconds: 60)));
}
