# encrypto_flutter 包分析报告

**日期**: 2026-04-23  
**状态**: ✅ **分析完成，不推荐使用**

---

## 📋 核心发现

### **encrypto_flutter: ^1.2.1** ❌ **不推荐**

#### **基本信息**
- **版本**: 1.2.1
- **发布时间**: **3年前**（2023年）❌
- **Publisher**: zot.ssdd.dev
- **Likes**: 4 ⚠️
- **Points**: 135
- **周下载量**: 62 ❌（极低）
- **许可证**: GPL-3.0 ⚠️（传染性许可证）

---

## 🔍 详细分析

### **1. 维护状态** ❌

| 指标 | 数值 | 评估 |
|------|------|------|
| **最后更新** | 3年前 | ❌ 已停止维护 |
| **Likes** | 4 | ❌ 社区认可度低 |
| **周下载量** | 62 | ❌ 几乎无人使用 |
| **Issues/PRs** | 未知 | ⚠️ 可能无人响应 |

**结论**: **已废弃的包**，存在安全风险！

---

### **2. 功能特性** ⚠️

#### **支持的功能**
- ✅ RSA 加密/解密（端到端加密）
- ✅ DES 加密/解密（密码保护）
- ✅ 跨平台支持（Android/iOS/Web/Windows/macOS/Linux）

#### **不支持的功能**
- ❌ **3DES** - 仅支持 DES
- ❌ **AES** - 未提及支持
- ❌ **签名验证** - 无 RSA 签名功能
- ❌ **多种模式** - 仅默认模式

---

### **3. 技术实现** ⚠️

根据文档，encrypto_flutter 是一个 **Flutter Plugin**（非纯 Dart）：

```yaml
dependencies:
  flutter
  flutter_web_plugins
  plugin_platform_interface
```

**这意味着**:
- ⚠️ **需要原生代码** - Android (Java/Kotlin), iOS (Swift/ObjC)
- ⚠️ **跨平台复杂** - 每个平台都需要单独实现
- ⚠️ **维护成本高** - 需要维护多套原生代码
- ❌ **Web 支持受限** - 可能需要 WebAssembly 或 JS 桥接

---

### **4. API 设计** ⚠️

#### **RSA 使用示例**
```dart
// 初始化
Encrypto encrypto = Encrypto(Encrypto.RSA);

// 加密（必须传入公钥）
String encrypted = encrypto.encrypt("alo", publicKey);

// 解密（无需传私钥，内部存储）
String decrypted = encrypto.decrypt(encrypted);
```

**问题**:
1. ⚠️ **私钥内部管理** - 不安全，无法控制密钥存储
2. ⚠️ **API 不灵活** - 无法自定义填充、模式等
3. ⚠️ **缺少错误处理** - 文档未提及异常处理

#### **DES 使用示例**
```dart
// 初始化（必须传密码）
Encrypto encrypto = Encrypto(Encrypto.DES, "the moon is scary sometimes");

// 加密
String encrypted = encrypto.encrypt("alo");

// 解密
String decrypted = encrypto.decrypt(encrypted);
```

**警告**:
> "NOTE: DES might throw error for version 1.*"

**问题**:
1. ❌ **已知 Bug** - 文档明确说明可能出错
2. ⚠️ **仅 DES** - 不支持 3DES/AES
3. ⚠️ **密码直接传入** - 建议使用哈希，但未提供工具

---

### **5. 许可证问题** ⚠️

**GPL-3.0 许可证**:
- ⚠️ **传染性强** - 如果你的项目使用此包，整个项目也必须开源
- ⚠️ **商业限制** - 不适合闭源商业项目
- ⚠️ **法律风险** - 需要仔细审查合规性

**对比**:
- `encrypter_plus`: BSD-3-Clause ✅（宽松）
- `pointycastle`: MIT ✅（宽松）
- `encrypto_flutter`: GPL-3.0 ❌（严格）

---

## 📊 与现有方案对比

| 特性 | encrypto_flutter | encrypter_plus | pointycastle |
|------|-----------------|---------------|--------------|
| **维护状态** | ❌ 3年前 | ✅ 12个月前 | ✅ 14个月前 |
| **周下载量** | 62 ❌ | 29.2k ✅ | 高 ✅ |
| **Likes** | 4 ❌ | 9 ✅ | 404 ✅ |
| **DES 支持** | ✅（有Bug） | ❌ | ✅（底层API） |
| **3DES 支持** | ❌ | ❌ | ✅ |
| **AES 支持** | ❌ | ✅ | ✅ |
| **RSA 支持** | ✅ | ✅ | ✅ |
| **签名验证** | ❌ | ✅ | ✅ |
| **实现方式** | Plugin（原生） | 纯 Dart | 纯 Dart |
| **跨平台** | ⚠️ 复杂 | ✅ 完美 | ✅ 完美 |
| **许可证** | GPL-3.0 ❌ | BSD-3 ✅ | MIT ✅ |
| **API 灵活性** | ⚠️ 低 | ✅ 高 | ✅ 最高 |
| **安全性** | ⚠️ 私钥内部管理 | ✅ 完全控制 | ✅ 完全控制 |

---

## 🎯 最终建议

### **❌ 强烈不推荐使用 encrypto_flutter**

**理由**:
1. ❌ **已停止维护** - 3年未更新，存在安全风险
2. ❌ **社区验证不足** - 仅 62 周下载，4 likes
3. ❌ **已知 Bug** - 文档明确说明 DES 可能出错
4. ❌ **功能有限** - 仅支持 RSA/DES，无 AES/3DES/签名
5. ❌ **实现复杂** - Flutter Plugin 需要原生代码
6. ❌ **许可证严格** - GPL-3.0 不适合商业项目
7. ❌ **API 不灵活** - 私钥内部管理，无法自定义

---

### **✅ 推荐方案：继续使用当前方案**

#### **方案 A: encrypter_plus + pointycastle（当前）** ⭐⭐⭐⭐⭐

**优势**:
1. ✅ **活跃维护** - 12个月前更新
2. ✅ **社区验证** - 29.2k 周下载
3. ✅ **功能完整** - AES/RSA/签名
4. ✅ **纯 Dart** - 跨平台完美
5. ✅ **许可证宽松** - BSD-3
6. ✅ **API 灵活** - 完全控制

**DES/3DES 支持**:
- ✅ **3DES**: 使用 pointycastle Registry API
- ✅ **DES**: 使用 pointycastle 底层 API (`DESEngine`)

---

#### **方案 B: 纯 pointycastle（备选）** ⭐⭐⭐⭐

**优势**:
1. ✅ **最底层控制** - 精细调整每个步骤
2. ✅ **功能最全** - 支持所有算法
3. ✅ **性能最优** - 无封装开销
4. ✅ **纯 Dart** - 跨平台完美

**缺点**:
- ⚠️ API 较复杂
- ⚠️ 代码量较多

---

## 📝 实施建议

### **立即行动**
1. ✅ **保持现状** - 继续使用 `encrypter_plus: ^5.1.0` + `pointycastle: ^4.0.0`
2. ✅ **实施 DES/3DES** - 使用 pointycastle（详见 DES_3DES_SUPPORT_ANALYSIS.md）
3. ❌ **不要使用** encrypto_flutter

---

### **短期（1周）**
1. [ ] 扩展 SymmetricCrypto 支持 DES/3DES
2. [ ] 编写单元测试
3. [ ] 集成测试（iOS/Android/Windows）

---

### **长期（1个月）**
1. [ ] 监控 encrypter_plus 更新
2. [ ] 评估是否需要迁移到纯 pointycastle
3. [ ] 记录技术债务

---

## ⚠️ 风险提示

### **如果使用 encrypto_flutter**

1. **安全风险** 🔴
   - 3年未更新，可能存在已知漏洞
   - 无安全补丁

2. **法律风险** 🟡
   - GPL-3.0 许可证可能要求开源整个项目
   - 商业用途需法律咨询

3. **维护风险** 🔴
   - 已停止维护，Bug 无人修复
   - 兼容性问题无法解决

4. **功能风险** 🟡
   - DES 已知 Bug
   - 缺少 AES/3DES/签名等功能

---

## ✅ 总结

**encrypto_flutter: ^1.2.1 是一个已过时、维护不善、功能有限的包，强烈不推荐使用。**

**推荐方案**:
1. ✅ **继续使用 encrypter_plus + pointycastle**（当前方案）
2. ✅ **使用 pointycastle 实现 DES/3DES**（预计 2-3 小时）

**预期收益**:
- 🚀 活跃维护，安全可靠
- 🚀 功能完整，灵活可控
- 🚀 纯 Dart 实现，跨平台完美
- 🚀 宽松许可证，适合商业项目

---

**建议**: 忽略 encrypto_flutter，专注于完善当前的 pointycastle 实现。
