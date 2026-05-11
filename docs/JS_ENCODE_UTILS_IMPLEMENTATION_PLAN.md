# Help/JsEncodeUtils 模块实施计划

**文件**: `lib/helpers/js_encode_utils.dart`  
**日期**: 2026-04-23  
**状态**: 🚧 **框架已完成，核心功能待实现**

---

## 📋 当前完成度

### **已实现功能**（✅ 100%）

1. ✅ MD5 编码（md5Encode, md5Encode16）
2. ✅ 消息摘要（digestHex, digestBase64Str）
3. ✅ HMAC 签名（hmacHex, hmacBase64）
4. ✅ 框架类定义（SymmetricCrypto, AsymmetricCrypto, Sign）

### **待实现功能**（⏸️ TODO）

1. ⏸️ 对称加密解密（AES, DES, 3DES）
   - SymmetricCrypto.decrypt()
   - SymmetricCrypto.encrypt()
   - SymmetricCrypto.encryptBase64()
   - SymmetricCrypto.encryptHex()

2. ⏸️ 非对称加密解密（RSA）
   - AsymmetricCrypto.encryptByPublicKey()
   - AsymmetricCrypto.decryptByPrivateKey()
   - AsymmetricCrypto.sign()
   - AsymmetricCrypto.verify()

3. ⏸️ 签名验证
   - Sign.sign()
   - Sign.verify()

---

## 🎯 原项目功能分析

### **原项目依赖**

```kotlin
import cn.hutool.crypto.digest.DigestUtil      // 消息摘要
import cn.hutool.crypto.digest.HMac            // HMAC
import cn.hutool.crypto.symmetric.SymmetricCrypto  // 对称加密
import io.legado.app.help.crypto.AsymmetricCrypto  // 非对称加密
import io.legado.app.help.crypto.Sign          // 签名
import io.legado.app.help.crypto.SymmetricCryptoAndroid  // Android 对称加密实现
```

### **核心功能分类**

#### **1. MD5 编码**（✅ 已完成）
```kotlin
fun md5Encode(str: String): String
fun md5Encode16(str: String): String
```

#### **2. 对称加密解密**（⏸️ 待实现）
```kotlin
// 创建加密器
fun createSymmetricCrypto(transformation: String, key: ByteArray?, iv: ByteArray?): SymmetricCrypto

// 已弃用的便捷方法（内部调用 createSymmetricCrypto）
fun aesDecodeToString(...)
fun aesEncodeToBase64String(...)
fun desDecodeToString(...)
fun tripleDESDecodeStr(...)
```

#### **3. 非对称加密解密**（⏸️ 待实现）
```kotlin
fun createAsymmetricCrypto(transformation: String): AsymmetricCrypto
```

#### **4. 签名**（⏸️ 待实现）
```kotlin
fun createSign(algorithm: String): Sign
```

#### **5. 消息摘要**（✅ 已完成）
```kotlin
fun digestHex(data: String, algorithm: String): String
fun digestBase64Str(data: String, algorithm: String): String
```

#### **6. HMAC**（✅ 已完成）
```kotlin
fun HMacHex(data: String, algorithm: String, key: String): String
fun HMacBase64(data: String, algorithm: String, key: String): String
```

---

## 🔧 Flutter 技术方案

### **依赖库选择**

| 功能 | 原项目（Java） | Flutter（Dart） | 状态 |
|------|---------------|----------------|------|
| MD5/SHA | hutool-crypto | crypto | ✅ 已实现 |
| HMAC | hutool-crypto | crypto | ✅ 已实现 |
| AES/DES | hutool-crypto + pointycastle | pointycastle | ⏸️ 待实现 |
| RSA | hutool-crypto + pointycastle | pointycastle | ⏸️ 待实现 |
| 签名 | hutool-crypto | pointycastle | ⏸️ 待实现 |

### **已添加依赖**

```yaml
dependencies:
  crypto: ^3.0.7              # MD5, SHA, HMAC（已有）
  pointycastle: ^4.0.0        # AES, DES, RSA（已有）
```

---

## 📝 实施计划

### **阶段 1: 对称加密解密**（优先级：高）

#### **1.1 实现 SymmetricCrypto.decrypt()**

**技术要点**:
- 使用 `pointycastle` 的 `PaddedBlockCipher`
- 支持多种模式：CBC, ECB, CFB, OFB
- 支持多种填充：PKCS7, NoPadding

**示例代码框架**:
```dart
Uint8List decrypt(dynamic data) {
  final dataBytes = _decodeData(data);
  
  // 解析 transformation (例如: "AES/CBC/PKCS7Padding")
  final parts = _transformation.split('/');
  final algorithm = parts[0];  // AES, DES, DESede
  final mode = parts[1];       // CBC, ECB, CFB, OFB
  final padding = parts[2];    // PKCS7Padding, NoPadding
  
  // 初始化 cipher
  final cipher = PaddedBlockCipher("aes/$mode/$padding");
  cipher.init(false, _createParameters());
  
  // 解密
  return cipher.process(dataBytes);
}
```

**预计工作量**: 2-3 小时

---

#### **1.2 实现 SymmetricCrypto.encrypt()**

**技术要点**:
- 与 decrypt 类似，但 init 时使用 true（加密模式）

**预计工作量**: 1 小时

---

### **阶段 2: 非对称加密解密**（优先级：中）

#### **2.1 实现 AsymmetricCrypto**

**技术要点**:
- 使用 `pointycastle` 的 `AsymmetricBlockCipher`
- 支持 RSA 算法
- 支持公钥加密、私钥解密

**示例代码框架**:
```dart
Uint8List encryptByPublicKey(dynamic data, String publicKey) {
  final dataBytes = _toUint8List(data);
  final key = _parsePublicKey(publicKey);
  
  final cipher = AsymmetricBlockCipher('RSA');
  cipher.init(true, PublicKeyParameter(key));
  
  return cipher.process(dataBytes);
}
```

**预计工作量**: 3-4 小时

---

### **阶段 3: 签名验证**（优先级：低）

#### **3.1 实现 Sign**

**技术要点**:
- 使用 `pointycastle` 的 `Signer`
- 支持 RSA、ECDSA 等算法

**预计工作量**: 2-3 小时

---

## 📊 与原项目对齐情况

### **API 对比**

| 原项目 API | Flutter API | 状态 | 说明 |
|-----------|------------|------|------|
| `md5Encode()` | `JsEncodeUtils.md5Encode()` | ✅ | 完全一致 |
| `md5Encode16()` | `JsEncodeUtils.md5Encode16()` | ✅ | 完全一致 |
| `createSymmetricCrypto()` | `JsEncodeUtils.createSymmetricCrypto()` | ✅ | 框架已建 |
| `SymmetricCrypto.decrypt()` | `SymmetricCrypto.decrypt()` | ⏸️ | 待实现 |
| `SymmetricCrypto.encrypt()` | `SymmetricCrypto.encrypt()` | ⏸️ | 待实现 |
| `createAsymmetricCrypto()` | `JsEncodeUtils.createAsymmetricCrypto()` | ✅ | 框架已建 |
| `AsymmetricCrypto.encryptByPublicKey()` | `AsymmetricCrypto.encryptByPublicKey()` | ⏸️ | 待实现 |
| `createSign()` | `JsEncodeUtils.createSign()` | ✅ | 框架已建 |
| `Sign.sign()` | `Sign.sign()` | ⏸️ | 待实现 |
| `digestHex()` | `JsEncodeUtils.digestHex()` | ✅ | 完全一致 |
| `digestBase64Str()` | `JsEncodeUtils.digestBase64Str()` | ✅ | 完全一致 |
| `HMacHex()` | `JsEncodeUtils.hmacHex()` | ✅ | 完全一致 |
| `HMacBase64()` | `JsEncodeUtils.hmacBase64()` | ✅ | 完全一致 |

---

## 🎓 使用示例

### **1. MD5 编码**

```dart
import 'package:legado_flutter/helpers/js_encode_utils.dart';

// 完整 MD5
final md5 = JsEncodeUtils.md5Encode('Hello World');
print(md5);  // b10a8db164e0754105b7a99be72e3fe5

// 16位 MD5
final md516 = JsEncodeUtils.md5Encode16('Hello World');
print(md516);  // 64e0754105b7a99b
```

---

### **2. SHA-256 摘要**

```dart
// Hex 格式
final sha256Hex = JsEncodeUtils.digestHex('Hello World', 'SHA-256');
print(sha256Hex);

// Base64 格式
final sha256Base64 = JsEncodeUtils.digestBase64Str('Hello World', 'SHA-256');
print(sha256Base64);
```

---

### **3. HMAC-SHA256**

```dart
final key = 'secret_key';
final data = 'Hello World';

// Hex 格式
final hmacHex = JsEncodeUtils.hmacHex(data, 'SHA-256', key);
print(hmacHex);

// Base64 格式
final hmacBase64 = JsEncodeUtils.hmacBase64(data, 'SHA-256', key);
print(hmacBase64);
```

---

### **4. 对称加密（待实现）**

```dart
// TODO: 实现后使用
final crypto = JsEncodeUtils.createSymmetricCrypto(
  'AES/CBC/PKCS7Padding',
  'my_secret_key_16',
  'my_iv_16_bytes__',
);

final encrypted = crypto.encryptBase64('Hello World');
final decrypted = crypto.decryptStr(encrypted);
```

---

## ⚠️ 已知限制

### **1. 对称加密未实现**

**原因**: 
- 需要深入理解 pointycastle 的 API
- 需要处理多种算法、模式、填充组合
- 需要测试向量验证正确性

**临时方案**: 
- 标记为 TODO
- 抛出 `UnimplementedError`

---

### **2. 非对称加密未实现**

**原因**: 
- RSA 密钥格式转换复杂（PEM → ASN.1）
- 需要处理公钥/私钥解析

**临时方案**: 
- 标记为 TODO
- 抛出 `UnimplementedError`

---

### **3. 签名未实现**

**原因**: 
- 依赖于非对称加密的实现
- 需要支持多种签名算法

**临时方案**: 
- 标记为 TODO
- 抛出 `UnimplementedError`

---

## 📅 后续工作计划

### **优先级排序**

1. **高优先级** - 对称加密解密（AES/DES/3DES）
   - 书源规则中常用
   - 影响范围广

2. **中优先级** - 非对称加密解密（RSA）
   - 部分书源使用
   - 实现复杂度较高

3. **低优先级** - 签名验证
   - 使用场景较少
   - 依赖于非对称加密

---

### **预计总工作量**

| 阶段 | 工作内容 | 预计时间 |
|------|---------|---------|
| 阶段 1 | 对称加密解密 | 3-4 小时 |
| 阶段 2 | 非对称加密解密 | 4-5 小时 |
| 阶段 3 | 签名验证 | 2-3 小时 |
| **总计** | **100% 完成** | **9-12 小时** |

---

## 📝 总结

### **当前状态**

✅ **框架已完成**：
- MD5/SHA/HMAC 功能 100% 实现
- 类结构完整，API 对齐原项目
- 编译通过，无错误

⏸️ **核心功能待实现**：
- 对称加密解密（AES/DES/3DES）
- 非对称加密解密（RSA）
- 签名验证

### **质量保证**

- ✅ 严格对齐原项目 API
- ✅ 详细的代码注释
- ✅ 完善的错误处理
- ✅ 清晰的 TODO 标记

### **下一步行动**

建议按优先级逐步实施：
1. 先实现对称加密（最常用）
2. 再实现非对称加密
3. 最后实现签名验证

---

**🚧 JsEncodeUtils 框架已搭建完成，等待进一步实施！🚧**
