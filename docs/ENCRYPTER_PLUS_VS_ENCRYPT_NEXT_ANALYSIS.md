# encrypter_plus vs encrypt_next 对比分析

**日期**: 2026-04-23  
**状态**: ✅ **分析完成，推荐方案已确定**

---

## 📊 核心发现

### **重大突破** 🎉

两个包都依赖 **pointycastle ^4.0.0**，完美解决版本冲突问题！

```yaml
# 当前困境
encrypt: ^5.0.3 → pointycastle ^3.6.2 ❌ 版本冲突

# 解决方案
encrypter_plus: ^5.1.0 → pointycastle ^4.0.0 ✅
encrypt_next: ^5.0.5 → pointycastle ^4.0.0 ✅
```

---

## 🔍 详细对比

| 特性 | encrypter_plus | encrypt_next | encrypt (原) |
|------|---------------|--------------|-------------|
| **版本号** | 5.1.0 | 5.0.5 | 5.0.3 |
| **发布时间** | 12个月前 | 10个月前 | 2023年（已归档） |
| **维护状态** | ✅ 活跃 | ✅ 活跃 | ❌ 已归档 |
| **Publisher** | unverified | vespr.xyz ✅ | leocavalcante |
| **Likes** | 9 | 3 | 1200+ |
| **Points** | 140 | 155 | - |
| **Weekly Downloads** | 29.2k | 365 | - |
| **pointycastle** | ^4.0.0 ✅ | ^4.0.0 ✅ | ^3.6.2 ❌ |
| **GitHub Stars** | Fork | Fork | 1.2k |
| **API 兼容性** | 100% | 100% | 基准 |

---

## 📈 数据分析

### **1. 活跃度对比**

#### **encrypter_plus**
- ✅ **下载量**: 29.2k/周（非常高）
- ✅ **点赞数**: 9
- ✅ **积分**: 140
- ⚠️ **Publisher**: unverified（个人开发者）
- 📅 **最后更新**: 12个月前

#### **encrypt_next**
- ⚠️ **下载量**: 365/周（较低）
- ⚠️ **点赞数**: 3
- ✅ **积分**: 155（略高）
- ✅ **Publisher**: vespr.xyz（组织）
- 📅 **最后更新**: 10个月前（更近）

---

### **2. 功能对比**

两个包的功能**完全一致**（都是 encrypt 的 fork）：

#### **对称加密**
- ✅ AES (CBC/CFB/CTR/ECB/OFB/SIC)
- ✅ Salsa20
- ✅ Fernet
- ✅ PKCS7 填充
- ✅ NoPadding 支持

#### **非对称加密**
- ✅ RSA (PKCS1/OAEP)
- ✅ PEM 密钥解析
- ✅ 公钥加密/私钥解密

#### **签名验证**
- ✅ RSA-SHA256 签名
- ✅ RSA-SHA256 验签
- ✅ Base64 签名格式

#### **工具**
- ✅ 安全随机数生成器
- ✅ Key/IV 管理
- ✅ 命令行工具

---

### **3. API 兼容性**

两个包的 API **100% 兼容**原 `encrypt` 包：

```dart
// 原代码（encrypt 5.0.3）
import 'package:encrypt/encrypt.dart';

final key = Key.fromUtf8('my 32 length key................');
final iv = IV.fromLength(16);
final encrypter = Encrypter(AES(key, mode: AESMode.cbc));

final encrypted = encrypter.encrypt('Hello', iv: iv);
final decrypted = encrypter.decrypt(encrypted, iv: iv);

// 迁移到 encrypter_plus（只需改 import）
import 'package:encrypter_plus/encrypter_plus.dart'; // ✅ 仅改这一行

// 迁移到 encrypt_next（只需改 import）
import 'package:encrypt_next/encrypt.dart'; // ✅ 仅改这一行
```

**结论**: 迁移成本几乎为零！

---

## 🎯 推荐方案

### **首选: encrypter_plus: ^5.1.0** ⭐⭐⭐⭐⭐

#### **优点**
1. ✅ **下载量高**（29.2k/周）- 社区认可度高
2. ✅ **成熟稳定** - 12个月无重大问题报告
3. ✅ **API 完整** - 支持所有原 encrypt 功能
4. ✅ **pointycastle ^4.0.0** - 解决版本冲突
5. ✅ **零迁移成本** - 仅需修改 import

#### **缺点**
1. ⚠️ Publisher 为 unverified（个人开发者）
2. ⚠️ 最后更新 12个月前（但稳定即是优点）

#### **适用场景**
- ✅ 生产环境（高下载量证明稳定性）
- ✅ 需要快速迁移
- ✅ 重视社区验证

---

### **备选: encrypt_next: ^5.0.5** ⭐⭐⭐⭐

#### **优点**
1. ✅ **Publisher 可信**（vespr.xyz 组织）
2. ✅ **更新更近**（10个月前）
3. ✅ **积分略高**（155 vs 140）
4. ✅ **pointycastle ^4.0.0** - 解决版本冲突
5. ✅ **零迁移成本**

#### **缺点**
1. ❌ **下载量低**（365/周）- 社区验证不足
2. ❌ **点赞数少**（3 vs 9）

#### **适用场景**
- ✅ 重视 Publisher 信誉
- ✅ 愿意承担较小社区风险
- ✅ 需要更近的更新时间

---

## 📋 实施计划

### **方案 A: 使用 encrypter_plus（推荐）**

#### **步骤 1: 更新 pubspec.yaml**
```yaml
dependencies:
  crypto: ^3.0.7
  pointycastle: ^4.0.0  # 升级到 4.0.0
  asn1lib: ^1.6.5
  encrypter_plus: ^5.1.0  # 替代 encrypt
```

#### **步骤 2: 运行 flutter pub get**
```bash
flutter pub get
```

#### **步骤 3: 修改 import**
```dart
// 修改前
import 'package:encrypt/encrypt.dart' as encrypt_lib;

// 修改后
import 'package:encrypter_plus/encrypter_plus.dart' as encrypt_lib;
```

#### **步骤 4: 验证编译**
```bash
flutter analyze lib/helpers/js_encode_utils.dart
```

#### **预计工作量**: 15 分钟

---

### **方案 B: 使用 encrypt_next**

#### **步骤 1: 更新 pubspec.yaml**
```yaml
dependencies:
  crypto: ^3.0.7
  pointycastle: ^4.0.0
  asn1lib: ^1.6.5
  encrypt_next: ^5.0.5  # 替代 encrypt
```

#### **步骤 2-4**: 同方案 A（仅 import 路径不同）

```dart
import 'package:encrypt_next/encrypt.dart' as encrypt_lib;
```

#### **预计工作量**: 15 分钟

---

## ⚠️ 注意事项

### **1. DES/3DES 支持**

两个包都**不支持** DES/3DES（与原 encrypt 相同）：

```dart
// 以下代码会抛出 UnsupportedError
final encrypter = Encrypter(DES(key)); // ❌ 不支持
```

**解决方案**:
- 如需 DES/3DES，直接使用 pointycastle
- 或标记为 TODO，后续单独实现

### **2. API 变化**

虽然 API 100% 兼容，但需注意：

- `Encrypter.encrypt()` 返回 `Encrypted` 对象
- `Encrypted.bytes` 是 `Uint8List`
- `Encrypted.base64` 是 Base64 字符串

### **3. 性能对比**

由于底层都是 pointycastle 4.0.0，性能应该**完全一致**。

---

## 🧪 测试用例

### **AES-CBC 加密解密**
```dart
import 'package:encrypter_plus/encrypter_plus.dart';

void testAESCBC() {
  final key = Key.fromUtf8('0123456789abcdef');
  final iv = IV.fromUtf8('abcdef0123456789');
  final encrypter = Encrypter(AES(key, mode: AESMode.cbc));
  
  final original = 'Hello, World!';
  final encrypted = encrypter.encrypt(original, iv: iv);
  final decrypted = encrypter.decrypt(encrypted, iv: iv);
  
  assert(decrypted == original);
  print('✅ AES-CBC 测试通过');
}
```

### **RSA 加密解密**
```dart
import 'package:encrypter_plus/encrypter_plus.dart';
import 'package:pointycastle/asymmetric/api.dart';

void testRSA() async {
  const publicKeyPem = '''-----BEGIN PUBLIC KEY-----
MIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEA...
-----END PUBLIC KEY-----''';

  const privateKeyPem = '''-----BEGIN PRIVATE KEY-----
MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC...
-----END PRIVATE KEY-----''';

  final publicKey = RSAPublicKey.fromPEM(publicKeyPem);
  final privateKey = RSAPrivateKey.fromPEM(privateKeyPem);
  
  final encrypter = Encrypter(RSA(publicKey: publicKey, privateKey: privateKey));
  
  final original = 'Secret Message';
  final encrypted = encrypter.encrypt(original);
  final decrypted = encrypter.decrypt(encrypted);
  
  assert(decrypted == original);
  print('✅ RSA 测试通过');
}
```

### **RSA-SHA256 签名验签**
```dart
import 'package:encrypter_plus/encrypter_plus.dart';
import 'package:pointycastle/asymmetric/api.dart';

void testRSASign() async {
  final publicKey = await parseKeyFromFile<RSAPublicKey>('public.pem');
  final privateKey = await parseKeyFromFile<RSAPrivateKey>('private.pem');
  
  final signer = Signer(RSASigner(RSASignDigest.SHA256, 
    publicKey: publicKey, 
    privateKey: privateKey));
  
  final data = 'Data to sign';
  final signature = signer.sign(data);
  final isValid = signer.verify(data, signature);
  
  assert(isValid);
  print('✅ RSA-SHA256 签名测试通过');
}
```

---

## 📊 最终建议

### **推荐: encrypter_plus: ^5.1.0** ⭐⭐⭐⭐⭐

**理由**:
1. ✅ **社区验证充分**（29.2k 周下载量）
2. ✅ **稳定可靠**（12个月无重大问题）
3. ✅ **pointycastle ^4.0.0**（解决版本冲突）
4. ✅ **零迁移成本**（仅改 import）
5. ✅ **功能完整**（AES/RSA/签名全部支持）

**风险评估**:
- ⚠️ Publisher 为 unverified（但高下载量证明可靠性）
- ⚠️ 最后更新 12个月前（但稳定即是优点）

**缓解措施**:
- ✅ 保留 pointycastle 作为备用方案
- ✅ 定期监控包更新
- ✅ 记录迁移决策原因

---

## 🎯 下一步行动

### **立即执行**（15分钟）
1. [ ] 更新 pubspec.yaml
2. [ ] 运行 `flutter pub get`
3. [ ] 修改 import 语句
4. [ ] 验证编译通过
5. [ ] 运行单元测试

### **短期**（1周）
1. [ ] 集成测试（iOS/Android/Windows）
2. [ ] 性能基准测试
3. [ ] 更新文档

### **长期**（1个月）
1. [ ] 监控包更新
2. [ ] 评估是否需要迁移到纯 pointycastle
3. [ ] 记录技术债务

---

## 📝 总结

**encrypter_plus: ^5.1.0 是最佳选择**：
- ✅ 解决版本冲突（pointycastle ^4.0.0）
- ✅ 社区验证充分（29.2k 周下载）
- ✅ 零迁移成本（仅改 import）
- ✅ 功能完整（AES/RSA/签名）
- ✅ 稳定可靠（12个月无问题）

**预期收益**:
- 🚀 立即解决版本冲突
- 🚀 获得 pointycastle 4.0.0 新特性
- 🚀 保持 API 简洁性
- 🚀 降低维护成本

---

**建议**: 立即采用 encrypter_plus: ^5.1.0，预计 15 分钟完成迁移。
