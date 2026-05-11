# JsEncodeUtils pointycastle 迁移计划

**日期**: 2026-04-23  
**状态**: 🚧 **规划阶段**  
**优先级**: P1（高）

---

## 📋 背景

### **问题**
- `encrypt` 包已停止维护（最后更新 2023 年）
- API 限制较多，不支持 DES/3DES
- RSA 签名/验签功能缺失

### **解决方案**
迁移到 `pointycastle` 4.0.0：
- ✅ 官方维护，活跃更新
- ✅ 功能最全（AES/DES/3DES/RSA/ECDSA/签名等）
- ✅ 纯 Dart 实现，跨平台完美
- ✅ 性能优秀

---

## 🎯 迁移范围

### **已完成**（✅）
1. ✅ 移除 `encrypt: ^5.0.3` 依赖
2. ✅ 升级 `pointycastle: ^3.9.1` → `^4.0.0`
3. ✅ MD5/SHA/HMAC 功能保持不变（使用 `crypto` 包）

### **待实施**（⏸️ TODO）
1. ⏸️ 重写 `SymmetricCrypto` 类
   - AES/CBC/ECB/CFB/OFB/CTR
   - DES/CBC/ECB
   - 3DES/CBC/ECB
   - PKCS7/NoPadding 填充

2. ⏸️ 重写 `AsymmetricCrypto` 类
   - RSA 公钥加密
   - RSA 私钥解密
   - RSA-SHA256 签名
   - RSA-SHA256 验签

3. ⏸️ 重写 `Sign` 类
   - MD5withRSA 签名
   - SHA1withRSA 签名
   - SHA256withRSA 签名

---

## 🔧 技术实施方案

### **1. SymmetricCrypto 实现**

#### **核心 API**
```dart
import 'package:pointycastle/export.dart';

// 创建 cipher
final cipher = CBCBlockCipher(AESEngine());

// 初始化参数
final keyParams = KeyParameter(keyBytes);
final ivParams = ParametersWithIV(keyParams, ivBytes);

// 初始化（true=加密，false=解密）
cipher.init(true, ivParams);

// 处理数据
final result = Uint8List(data.length);
for (int i = 0; i < data.length; i += cipher.blockSize) {
  cipher.processBlock(data, i, result, i);
}
```

#### **支持的算法映射**
| 原项目 | pointycastle | 说明 |
|--------|-------------|------|
| AES | `AESEngine()` | 128/192/256位密钥 |
| DES | `DESEngine()` | 64位密钥 |
| 3DES | `DESedeEngine()` | 192位密钥 |

#### **支持的模式映射**
| 原项目 | pointycastle | 说明 |
|--------|-------------|------|
| CBC | `CBCBlockCipher(base)` | 需要 IV |
| ECB | `base` | 不需要 IV |
| CFB | `CFBBlockCipher(base, bitWidth)` | 需要 IV |
| OFB | `OFBBlockCipher(base, bitWidth)` | 需要 IV |
| CTR | `SICBlockCipher(base, counter)` | 需要 IV + Counter |

#### **填充实现**
```dart
// PKCS7 填充
Uint8List padPKCS7(Uint8List data, int blockSize) {
  final paddingLength = blockSize - (data.length % blockSize);
  final padded = Uint8List(data.length + paddingLength);
  padded.setRange(0, data.length, data);
  
  for (int i = data.length; i < padded.length; i++) {
    padded[i] = paddingLength;
  }
  
  return padded;
}

// 去除 PKCS7 填充
Uint8List unpadPKCS7(Uint8List data) {
  final paddingLength = data[data.length - 1];
  return data.sublist(0, data.length - paddingLength);
}
```

**预计工作量**: 2-3 小时

---

### **2. AsymmetricCrypto 实现**

#### **RSA 加密/解密**
```dart
import 'package:pointycastle/asymmetric/api.dart';
import 'package:asn1lib/asn1lib.dart';

// 解析 PEM 公钥
RSAPublicKey parsePublicKey(String pem) {
  // 1. 移除 PEM 头尾
  final cleaned = pem
      .replaceAll('-----BEGIN PUBLIC KEY-----', '')
      .replaceAll('-----END PUBLIC KEY-----', '')
      .replaceAll('\n', '')
      .replaceAll('\r', '');
  
  // 2. Base64 解码
  final derBytes = base64Decode(cleaned);
  
  // 3. 解析 ASN.1 DER
  final parser = ASN1Parser(derBytes);
  final sequence = parser.nextObject() as ASN1Sequence;
  
  // 4. 提取 modulus 和 exponent
  final modulusBytes = (sequence.elements[0] as ASN1Integer).valueAsBigInteger;
  final exponentBytes = (sequence.elements[1] as ASN1Integer).valueAsBigInteger;
  
  return RSAPublicKey(modulusBytes, exponentBytes);
}

// RSA 加密
Uint8List rsaEncrypt(Uint8List data, RSAPublicKey publicKey) {
  final encryptor = OAEPEncoding(RSAEngine())
    ..init(true, PublicKeyParameter<RSAPublicKey>(publicKey));
  
  return _processBlocks(encryptor, data);
}

// RSA 解密
Uint8List rsaDecrypt(Uint8List data, RSAPrivateKey privateKey) {
  final decryptor = OAEPEncoding(RSAEngine())
    ..init(false, PrivateKeyParameter<RSAPrivateKey>(privateKey));
  
  return _processBlocks(decryptor, data);
}
```

**预计工作量**: 3-4 小时

---

### **3. Sign 实现**

#### **RSA-SHA256 签名**
```dart
import 'package:pointycastle/signers/rsa_signer.dart';

// 签名
Uint8List sign(Uint8List data, RSAPrivateKey privateKey) {
  final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
  signer.init(true, PrivateKeyParameter<RSAPrivateKey>(privateKey));
  
  final signature = signer.generateSignature(data);
  return (signature as RSASignature).bytes;
}

// 验签
bool verify(Uint8List data, Uint8List signature, RSAPublicKey publicKey) {
  final signer = RSASigner(SHA256Digest(), '0609608648016503040201');
  signer.init(false, PublicKeyParameter<RSAPublicKey>(publicKey));
  
  final rsaSignature = RSASignature(signature);
  return signer.verifySignature(data, rsaSignature);
}
```

**预计工作量**: 2-3 小时

---

## 📊 实施步骤

### **Phase 1: SymmetricCrypto（2-3 小时）**
1. [ ] 实现 `_createBlockCipher()` - 算法映射
2. [ ] 实现 `_wrapWithMode()` - 模式包装
3. [ ] 实现 `_createParameters()` - 参数创建
4. [ ] 实现 `_padPKCS7()` / `_unpadPKCS7()` - 填充
5. [ ] 实现 `_processBlocks()` - 块处理
6. [ ] 单元测试 - AES-CBC/PKCS7
7. [ ] 单元测试 - DES-ECB/NoPadding
8. [ ] 单元测试 - 3DES-CBC/PKCS7

### **Phase 2: AsymmetricCrypto（3-4 小时）**
1. [ ] 实现 `_parsePublicKey()` - PEM 解析
2. [ ] 实现 `_parsePrivateKey()` - PEM 解析
3. [ ] 实现 `encryptByPublicKey()` - RSA 加密
4. [ ] 实现 `decryptByPrivateKey()` - RSA 解密
5. [ ] 单元测试 - RSA 加密/解密循环

### **Phase 3: Sign（2-3 小时）**
1. [ ] 实现 `sign()` - RSA-SHA256 签名
2. [ ] 实现 `verify()` - RSA-SHA256 验签
3. [ ] 单元测试 - 签名/验签循环

### **Phase 4: 集成测试（1-2 小时）**
1. [ ] 与原项目 Java 代码对比测试结果
2. [ ] 跨平台测试（iOS/Android/Windows）
3. [ ] 性能基准测试

**总预计工作量**: 8-12 小时

---

## 🧪 测试用例

### **SymmetricCrypto 测试**
```dart
test('AES-CBC-PKCS7 加密解密', () {
  final key = '0123456789abcdef';
  final iv = 'abcdef0123456789';
  final crypto = SymmetricCrypto('AES/CBC/PKCS7Padding', key, iv);
  
  final original = 'Hello, World!';
  final encrypted = crypto.encrypt(original);
  final decrypted = crypto.decryptStr(encrypted);
  
  expect(decrypted, equals(original));
});

test('DES-ECB-NoPadding 加密解密', () {
  final key = '12345678'; // 8字节
  final crypto = SymmetricCrypto('DES/ECB/NoPadding', key);
  
  final original = '12345678'; // 必须是8的倍数
  final encrypted = crypto.encrypt(original);
  final decrypted = crypto.decryptStr(encrypted);
  
  expect(decrypted, equals(original));
});
```

### **AsymmetricCrypto 测试**
```dart
test('RSA 加密解密', () {
  const publicKey = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA...
-----END PUBLIC KEY-----''';

  const privateKey = '''-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC...
-----END PRIVATE KEY-----''';

  final crypto = AsymmetricCrypto('RSA/ECB/PKCS1Padding');
  
  final original = 'Secret Message';
  final encrypted = crypto.encryptByPublicKey(original, publicKey);
  final decrypted = crypto.decryptByPrivateKey(encrypted, privateKey);
  
  expect(utf8.decode(decrypted), equals(original));
});
```

### **Sign 测试**
```dart
test('RSA-SHA256 签名验签', () {
  const privateKey = '''-----BEGIN PRIVATE KEY-----
...
-----END PRIVATE KEY-----''';

  const publicKey = '''-----BEGIN PUBLIC KEY-----
...
-----END PUBLIC KEY-----''';

  final signer = Sign('SHA256withRSA');
  
  final data = 'Data to sign';
  final signature = signer.sign(data, privateKey);
  final isValid = signer.verify(data, signature, publicKey);
  
  expect(isValid, isTrue);
});
```

---

## ⚠️ 注意事项

### **1. API 变化**
- `encrypt` 包使用高级 API（`Encrypter.encrypt()`）
- `pointycastle` 使用底层 API（`cipher.processBlock()`）
- 需要手动处理填充和块对齐

### **2. 性能优化**
- 缓存 cipher 实例（避免重复创建）
- 使用 `Uint8List` 而非 `List<int>`
- 批量处理大块数据

### **3. 兼容性**
- 确保加密结果与原项目 Java 代码一致
- 测试不同密钥长度（AES-128/192/256）
- 测试不同填充方式（PKCS7/NoPadding）

---

## 📝 参考资源

### **pointycastle 文档**
- GitHub: https://github.com/bcgit/pc-dart
- Examples: https://github.com/bcgit/pc-dart/tree/master/example

### **原项目 Java 代码**
- `io.legado.app.help.JsEncodeUtils.kt`
- 使用 hutool-crypto 库

### **相关 RFC**
- RFC 8017: PKCS #1 v2.2 (RSA)
- RFC 5652: CMS (PKCS7 Padding)

---

## ✅ 验收标准

1. ✅ 所有单元测试通过
2. ✅ 与原项目 Java 代码加密结果一致
3. ✅ 跨平台测试通过（iOS/Android/Windows）
4. ✅ 性能不低于原实现
5. ✅ 0 errors, 0 warnings

---

**下一步**: 等待用户确认后开始实施 Phase 1
