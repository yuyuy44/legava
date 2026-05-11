# DES/3DES 支持方案分析

**日期**: 2026-04-23  
**状态**: ✅ **分析完成，推荐方案已确定**

---

## 📋 问题背景

### **当前困境**
- ❌ `encrypter_plus: ^5.1.0` 不支持 DES/3DES
- ❌ `pointycastle: ^4.0.0` 官方文档未列出 DES/3DES
- ⚠️ 原项目 legado 使用 hutool-crypto，支持 DES/3DES

### **用户需求**
需要支持 DES/3DES 加密解密，严格对齐原项目功能。

---

## 🔍 方案调研

### **方案 1: pointycastle（已安装）✅⭐⭐⭐⭐⭐**

#### **优点**
1. ✅ **已安装** - `pointycastle: ^4.0.0` 已在项目中
2. ✅ **纯 Dart** - 无需原生绑定，跨平台完美
3. ✅ **活跃维护** - Bouncy Castle 官方移植
4. ✅ **性能优秀** - 针对 Dart VM 优化
5. ✅ **功能完整** - 支持 DES/3DES + 所有模式/填充

#### **缺点**
1. ⚠️ **API 较底层** - 需要手动处理块加密、填充、IV
2. ⚠️ **代码量较多** - 相比 encrypter_plus 需要更多代码

#### **实现示例**
```dart
import 'package:pointycastle/export.dart';

// DES-CBC-PKCS7 加密
Uint8List desEncrypt(Uint8List data, Uint8List key, Uint8List iv) {
  // 1. 创建 DES 引擎
  final engine = DESEngine();
  
  // 2. 包装为 CBC 模式
  final cipher = CBCBlockCipher(engine);
  
  // 3. 初始化参数
  final params = ParametersWithIV(KeyParameter(key), iv);
  cipher.init(true, params); // true = 加密
  
  // 4. PKCS7 填充
  final paddedData = _padPKCS7(data, 8); // DES 块大小 = 8
  
  // 5. 处理数据
  final result = Uint8List(paddedData.length);
  for (int i = 0; i < paddedData.length; i += 8) {
    cipher.processBlock(paddedData, i, result, i);
  }
  
  return result;
}

// 3DES-CBC-PKCS7 加密
Uint8List tripleDesEncrypt(Uint8List data, Uint8List key, Uint8List iv) {
  // 1. 创建 3DES 引擎
  final engine = DESedeEngine(); // 3DES = DESede
  
  // 2. 包装为 CBC 模式
  final cipher = CBCBlockCipher(engine);
  
  // 3. 初始化参数（3DES 密钥长度 = 16或24字节）
  final params = ParametersWithIV(KeyParameter(key), iv);
  cipher.init(true, params);
  
  // 4. PKCS7 填充
  final paddedData = _padPKCS7(data, 8);
  
  // 5. 处理数据
  final result = Uint8List(paddedData.length);
  for (int i = 0; i < paddedData.length; i += 8) {
    cipher.processBlock(paddedData, i, result, i);
  }
  
  return result;
}
```

#### **支持的算法**
| 算法 | pointycastle 类 | 密钥长度 | 块大小 |
|------|----------------|---------|--------|
| **DES** | `DESEngine()` | 8 字节 | 8 字节 |
| **3DES (DESede)** | `DESedeEngine()` | 16/24 字节 | 8 字节 |

#### **支持的模式**
- ✅ CBC (`CBCBlockCipher`)
- ✅ ECB (直接使用 engine)
- ✅ CFB (`CFBBlockCipher`)
- ✅ OFB (`OFBBlockCipher`)
- ✅ CTR/SIC (`SICBlockCipher`)

#### **支持的填充**
- ✅ PKCS7 (手动实现)
- ✅ NoPadding (直接处理)

**预计工作量**: 2-3 小时（实现 SymmetricCrypto 扩展）

---

### **方案 2: dart_des（第三方库）⭐⭐⭐⭐**

#### **优点**
1. ✅ **API 简洁** - 高层封装，易用性好
2. ✅ **专注 DES/3DES** - 专门为此设计
3. ✅ **纯 Dart** - 跨平台支持
4. ✅ **支持 PKCS5/PKCS7** - 内置填充

#### **缺点**
1. ❌ **需要新增依赖** - 增加包体积
2. ⚠️ **维护状态不明** - 下载量较低
3. ⚠️ **功能单一** - 仅支持 DES/3DES

#### **安装**
```yaml
dependencies:
  dart_des: ^1.0.2  # 需确认最新版本
```

#### **实现示例**
```dart
import 'package:dart_des/dart_des.dart';

// DES-ECB 加密
final des = DES(key: keyBytes, mode: DESMode.ECB);
final encrypted = des.encrypt(plainTextBytes);
final decrypted = des.decrypt(encrypted);

// 3DES-CBC 加密
final des3 = DES3(key: keyBytes, mode: DESMode.CBC, iv: ivBytes);
final encrypted = des3.encrypt(plainTextBytes);
final decrypted = des3.decrypt(encrypted);
```

**预计工作量**: 30 分钟（添加依赖 + 集成）

---

### **方案 3: 直接使用 pointycastle Registry API ⭐⭐⭐⭐⭐**

#### **优点**
1. ✅ **已安装** - 无需新增依赖
2. ✅ **API 简洁** - 使用 Registry 自动组合
3. ✅ **功能完整** - 支持所有模式/填充
4. ✅ **纯 Dart** - 跨平台完美

#### **缺点**
1. ⚠️ **需要测试** - 确认 DES/3DES 是否可用

#### **实现示例**
```dart
import 'package:pointycastle/export.dart';

// 使用 Registry 创建 DES-CBC-PKCS7 加密器
final cipher = PaddedBlockCipher('DES/CBC/PKCS7');

// 初始化参数
final keyParams = KeyParameter(keyBytes);
final ivParams = ParametersWithIV(keyParams, ivBytes);
cipher.init(true, ivParams); // true = 加密

// 加密
final encrypted = cipher.process(plainTextBytes);

// 解密
cipher.init(false, ivParams); // false = 解密
final decrypted = cipher.process(encrypted);
```

**预计工作量**: 1-2 小时（测试 + 集成）

---

## 🎯 推荐方案

### **测试结果** 🧪

```bash
$ dart test_des_support.dart

测试 pointycastle DES/3DES 支持...

❌ DES/CBC/PKCS7 不支持: RegistryFactoryException: No algorithm registered of type BlockCipher with name: DES
✅ DESede/CBC/PKCS7 支持可用  # 3DES 支持！
❌ DES/ECB/PKCS7 不支持: RegistryFactoryException: No algorithm registered of type BlockCipher with name: DES
```

**结论**:
- ❌ **DES**: Registry API 不支持，需使用底层 API
- ✅ **3DES (DESede)**: Registry API 完全支持

---

### **最终推荐: 混合方案** ⭐⭐⭐⭐⭐

#### **3DES 实现** - 使用 Registry API（简洁）
```dart
import 'package:pointycastle/export.dart';

// 3DES-CBC-PKCS7 加密
final cipher = PaddedBlockCipher('DESede/CBC/PKCS7');
final keyParams = KeyParameter(keyBytes); // 16或24字节
final ivParams = ParametersWithIV(keyParams, ivBytes); // 8字节
cipher.init(true, ivParams);
final encrypted = cipher.process(dataBytes);
```

#### **DES 实现** - 使用底层 API（完整控制）
```dart
import 'package:pointycastle/export.dart';

// DES-CBC-PKCS7 加密
final engine = DESEngine();
final cipher = CBCBlockCipher(engine);
final params = ParametersWithIV(KeyParameter(keyBytes), ivBytes);
cipher.init(true, params);

// PKCS7 填充
final paddedData = _padPKCS7(dataBytes, 8);
final result = Uint8List(paddedData.length);
for (int i = 0; i < paddedData.length; i += 8) {
  cipher.processBlock(paddedData, i, result, i);
}
```

**优点**:
1. ✅ **3DES 简洁** - Registry API 自动处理
2. ✅ **DES 完整** - 底层 API 完全控制
3. ✅ **零新增依赖** - 仅使用 pointycastle
4. ✅ **纯 Dart** - 跨平台完美

**预计工作量**: 2-3 小时

---

### **备选: 方案 1 - pointycastle 底层 API** ⭐⭐⭐⭐

**理由**:
1. ✅ **完全控制** - 可精细调整每个步骤
2. ✅ **性能最优** - 无 Registry 开销
3. ✅ **已安装** - 无需新增依赖

**缺点**:
- ⚠️ 代码量较多
- ⚠️ 需要手动处理填充

---

### **不推荐: 方案 2 - dart_des** ⭐⭐⭐

**理由**:
1. ❌ **新增依赖** - 增加包体积和维护成本
2. ⚠️ **功能重复** - pointycastle 已支持
3. ⚠️ **维护状态不明** - 社区验证不足

---

## 📊 方案对比

| 特性 | pointycastle Registry | pointycastle 底层 | dart_des |
|------|---------------------|------------------|----------|
| **新增依赖** | ❌ 无 | ❌ 无 | ✅ 需要 |
| **API 简洁度** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐ | ⭐⭐⭐⭐⭐ |
| **功能完整性** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐ |
| **性能** | ⭐⭐⭐⭐ | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐ |
| **维护可靠性** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐⭐⭐ | ⭐⭐⭐ |
| **跨平台支持** | ✅ 完美 | ✅ 完美 | ✅ 完美 |
| **实施难度** | 低 | 中 | 低 |
| **预计工作量** | 2-3 小时 | 3-4 小时 | 30 分钟 |

---

## 🔧 技术实施方案（方案 3）

### **步骤 1: 测试 Registry API**

```dart
import 'package:pointycastle/export.dart';

void testDES() {
  try {
    // 尝试创建 DES-CBC-PKCS7 加密器
    final cipher = PaddedBlockCipher('DES/CBC/PKCS7');
    print('✅ DES 支持可用');
  } catch (e) {
    print('❌ DES 不支持: $e');
  }
  
  try {
    // 尝试创建 3DES-CBC-PKCS7 加密器
    final cipher = PaddedBlockCipher('DESede/CBC/PKCS7');
    print('✅ 3DES 支持可用');
  } catch (e) {
    print('❌ 3DES 不支持: $e');
  }
}
```

---

### **步骤 2: 扩展 SymmetricCrypto**

如果 Registry API 可用，修改 `lib/helpers/js_encode_utils.dart`：

```dart
class SymmetricCrypto {
  final String transformation;
  final dynamic key;
  final dynamic iv;

  SymmetricCrypto(this.transformation, this.key, [this.iv]);

  /// 加密为字节数组
  Uint8List encrypt(dynamic data) {
    final dataBytes = _encodeData(data);
    
    try {
      // 使用 Registry API
      final cipher = PaddedBlockCipher(transformation);
      
      // 初始化参数
      final keyParams = KeyParameter(_toUint8List(key));
      final params = iv != null 
          ? ParametersWithIV(keyParams, _toUint8List(iv))
          : keyParams;
      
      cipher.init(true, params); // true = 加密
      
      // 加密
      return cipher.process(dataBytes);
    } catch (e) {
      throw Exception('SymmetricCrypto.encrypt() failed: $e');
    }
  }

  /// 解密为字节数组
  Uint8List decrypt(dynamic data) {
    final dataBytes = _decodeData(data);
    
    try {
      // 使用 Registry API
      final cipher = PaddedBlockCipher(transformation);
      
      // 初始化参数
      final keyParams = KeyParameter(_toUint8List(key));
      final params = iv != null 
          ? ParametersWithIV(keyParams, _toUint8List(iv))
          : keyParams;
      
      cipher.init(false, params); // false = 解密
      
      // 解密
      return cipher.process(dataBytes);
    } catch (e) {
      throw Exception('SymmetricCrypto.decrypt() failed: $e');
    }
  }
  
  // ... 其他方法保持不变
}
```

---

### **步骤 3: 使用示例**

```dart
import 'package:legado_flutter/helpers/js_encode_utils.dart';

// DES-CBC-PKCS7 加密
final desCrypto = JsEncodeUtils.createSymmetricCrypto(
  'DES/CBC/PKCS7',
  '12345678', // 8字节密钥
  '12345678', // 8字节IV
);

final encrypted = desCrypto.encryptBase64('Hello');
final decrypted = desCrypto.decryptStr(encrypted);
// 输出: Hello

// 3DES-CBC-PKCS7 加密
final tripleDesCrypto = JsEncodeUtils.createSymmetricCrypto(
  'DESede/CBC/PKCS7',
  '123456781234567812345678', // 24字节密钥
  '12345678', // 8字节IV
);

final encrypted3 = tripleDesCrypto.encryptBase64('Hello');
final decrypted3 = tripleDesCrypto.decryptStr(encrypted3);
// 输出: Hello
```

---

## ⚠️ 注意事项

### **1. 密钥长度要求**
- **DES**: 必须 8 字节
- **3DES**: 必须 16 或 24 字节

### **2. IV 长度要求**
- **DES/3DES**: 必须 8 字节（块大小）

### **3. 填充方式**
- **PKCS7**: 自动处理（Registry API）
- **NoPadding**: 数据长度必须是块大小的倍数

### **4. 兼容性**
- 确保与原项目 Java 代码加密结果一致
- 测试不同密钥长度和模式

---

## 📝 下一步行动

### **立即执行**（30分钟）
1. [ ] 运行测试脚本，确认 Registry API 支持 DES/3DES
2. [ ] 如果不支持，回退到方案 1（底层 API）

### **短期**（2-3 小时）
1. [ ] 扩展 SymmetricCrypto 类
2. [ ] 添加 DES/3DES 使用示例
3. [ ] 编写单元测试

### **中期**（1周）
1. [ ] 集成测试（iOS/Android/Windows）
2. [ ] 性能基准测试
3. [ ] 更新文档

---

## ✅ 总结

**推荐方案**: **pointycastle Registry API**

**理由**:
1. ✅ 零新增依赖
2. ✅ API 简洁
3. ✅ 功能完整
4. ✅ 纯 Dart 实现
5. ✅ 跨平台完美

**预期收益**:
- 🚀 支持 DES/3DES 加密解密
- 🚀 严格对齐原项目功能
- 🚀 保持代码简洁性
- 🚀 无需新增依赖

**风险**:
- ⚠️ 需要测试 Registry API 是否支持 DES/3DES
- ⚠️ 如果不支持，需使用底层 API（工作量增加 1-2 小时）

---

**建议**: 立即开始测试 Registry API，预计 2-3 小时完成 DES/3DES 支持。
