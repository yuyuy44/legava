# libs/webdav 模块优化计划

**日期**: 2026-05-01  
**状态**: 📋 **规划阶段**  
**目标**: 严格对齐原项目 lib/webdav，充分利用 webdav_client_plus 依赖

---

## 📊 **当前状态分析**

### **1. 文件结构对比**

| 原项目 (Kotlin) | Flutter 项目 | 状态 |
|----------------|-------------|------|
| `Authorization.kt` (32行) | `authorization.dart` (76行) | ✅ 已实现 |
| `WebDavException.kt` (11行) | `web_dav_exception.dart` (25行) | ✅ 已实现 |
| `WebDavFile.kt` (30行) | `web_dav_file.dart` (53行) | ✅ 已实现 |
| `WebDav.kt` (458行) | `web_dav.dart` (560行) | ⚠️ 需优化 |

### **2. 核心问题**

#### **问题 1: 未使用 webdav_client_plus** ❌

**现状**: 
- 当前实现使用 `http` 包手动实现 WebDAV 协议
- 代码复杂度高（560行）
- 需要手动处理 XML 解析、认证、错误处理等

**原项目**:
- 使用 OkHttp + 自定义 HTTP 请求
- 通过 PROPFIND/MKCOL/PUT/DELETE 等方法实现 WebDAV

**优化方案**:
- ✅ 使用 `webdav_client_plus` 简化实现
- ✅ 保持 API 接口不变（对外透明）
- ✅ 减少代码量，提高可维护性

---

#### **问题 2: WebDav.kt 方法缺失** ⚠️

**原项目完整方法列表** (WebDav.kt):
1. ✅ `fromPath()` - 从路径构造
2. ✅ `getWebDavFile()` - 获取当前文件信息
3. ✅ `listFiles()` - 列出文件列表
4. ✅ `exists()` - 检查是否存在
5. ✅ `check()` - 检查认证是否有效
6. ✅ `makeAsDir()` - 创建目录
7. ⚠️ `downloadTo()` - 下载到本地文件 (**缺失**)
8. ⚠️ `download()` - 下载为 ByteArray (**缺失**)
9. ⚠️ `downloadInputStream()` - 下载为 InputStream (**缺失**)
10. ⚠️ `upload(localPath)` - 上传本地文件 (**缺失**)
11. ⚠️ `upload(file)` - 上传 File 对象 (**缺失**)
12. ✅ `upload(byteArray)` - 上传字节数组
13. ⚠️ `upload(uri)` - 上传 Uri (**Android 特有，Flutter 不需要**)
14. ✅ `delete()` - 删除文件/目录
15. ⚠️ `checkResult()` - 检查结果 (**内部方法，需完善**)

**当前实现状态**:
- ✅ 已实现: fromPath, getWebDavFile, listFiles, exists, check, makeAsDir, uploadFile(byteArray), delete
- ❌ 缺失: downloadTo, download, downloadInputStream, upload(File/localPath)

---

#### **问题 3: Authorization.kt 构造函数缺失** ⚠️

**原项目构造函数**:
```kotlin
// 1. 主构造函数
Authorization(username: String, password: String, charset: Charset = ISO_8859_1)

// 2. 从服务器ID构造
constructor(serverID: Long)

// 3. 从 WebDavConfig 构造
constructor(webDavConfig: WebDavConfig)
```

**当前实现**:
```dart
// 1. 主构造函数 ✅
Authorization({required username, required password, charset = latin1})

// 2. 从服务器ID异步构造 ✅
static Future<Authorization> fromConfig(int serverId)

// 3. 从 WebDavConfig 构造 ❌ 缺失
```

---

#### **问题 4: WebDavException.kt fillInStackTrace** ⚠️

**原项目**:
```kotlin
open class WebDavException(msg: String) : Exception(msg) {
    override fun fillInStackTrace(): Throwable {
        return this  // 不填充堆栈跟踪，提高性能
    }
}
```

**当前实现**:
```dart
class WebDavException implements Exception {
  final String message;
  const WebDavException(this.message);
  // ❌ 缺少性能优化
}
```

**说明**: Dart 中无法覆盖堆栈跟踪行为，但可以添加注释说明

---

## 🎯 **优化目标**

### **优先级 1（高）**: 核心功能完善

1. ✅ **使用 webdav_client_plus 重构 WebDav 类**
   - 简化代码结构
   - 减少手动 XML 处理
   - 提高可靠性

2. ✅ **实现缺失的下载方法**
   - `downloadTo()` - 下载到文件
   - `download()` - 下载为字节数组
   - `downloadInputStream()` - 下载为 Stream

3. ✅ **实现缺失的上传方法**
   - `uploadFile()` - 从文件路径上传
   - 支持 File 对象（跨平台）

4. ✅ **完善 Authorization 构造函数**
   - 添加 `fromWebDavConfig()` 静态方法

---

### **优先级 2（中）**: 代码质量提升

5. ✅ **完善错误处理**
   - 实现 `checkResult()` 的完整逻辑
   - 支持 ObjectNotFoundException
   - 添加详细的错误信息

6. ✅ **添加单元测试**
   - WebDav 基本操作测试
   - Authorization 测试
   - 异常处理测试

7. ✅ **更新文档**
   - README.md 详细说明
   - 每个方法的对应关系
   - 使用示例

---

### **优先级 3（低）**: 性能优化

8. ⚠️ **连接池管理**
   - 复用 HTTP 客户端
   - 避免重复创建连接

9. ⚠️ **缓存机制**
   - 缓存文件列表
   - 缓存认证信息

---

## 📝 **实施步骤**

### **Step 1: 分析 webdav_client_plus API**

**任务**:
- [ ] 阅读 webdav_client_plus 文档
- [ ] 了解 Client/WebdavClient API
- [ ] 确定如何映射到原项目的方法

**预期输出**:
- webdav_client_plus API 对照表
- 重构方案设计

---

### **Step 2: 重构 WebDav 类**

**任务**:
- [ ] 使用 webdav_client_plus 重写核心方法
- [ ] 保持 API 接口不变
- [ ] 实现缺失的下载/上传方法
- [ ] 完善错误处理

**预期输出**:
- 重构后的 web_dav.dart
- 代码量减少 30%+
- 所有方法 100% 对齐原项目

---

### **Step 3: 完善 Authorization 类**

**任务**:
- [ ] 添加 `fromWebDavConfig()` 静态方法
- [ ] 确保与 Server/WebDavConfig 集成
- [ ] 添加单元测试

**预期输出**:
- 完整的 Authorization 类
- 3个构造函数全部实现

---

### **Step 4: 完善异常处理**

**任务**:
- [ ] 实现 checkResult() 完整逻辑
- [ ] 支持 WWW-Authenticate 头检测
- [ ] 抛出 ObjectNotFoundException

**预期输出**:
- 完整的错误处理机制
- 与原项目 100% 对齐

---

### **Step 5: 测试与验证**

**任务**:
- [ ] 编写单元测试
- [ ] 手动测试 WebDAV 操作
- [ ] 验证编译通过
- [ ] 更新文档

**预期输出**:
- 测试覆盖率 > 80%
- 0 errors, 0 warnings
- 详细的使用文档

---

## 📊 **完成度追踪**

| 模块 | 当前完成度 | 目标完成度 | 状态 |
|------|-----------|-----------|------|
| Authorization | 80% | 100% | ⚠️ 待完善 |
| WebDavException | 90% | 100% | ⚠️ 待完善 |
| WebDavFile | 100% | 100% | ✅ 完成 |
| WebDav | 70% | 100% | ❌ 待重构 |
| 单元测试 | 0% | 80% | ❌ 待实现 |
| 文档 | 60% | 100% | ⚠️ 待完善 |

**总体完成度**: **70%** → **100%**

---

## 🔧 **技术细节**

### **1. webdav_client_plus 集成方案**

**当前实现** (使用 http 包):
```dart
final response = await _client.send(
  http.Request('PROPFIND', Uri.parse(url))
    ..headers.addAll(_authHeaders())
    ..body = xmlBody,
);
```

**优化后** (使用 webdav_client_plus):
```dart
final client = WebdavClient.basicAuth(url, username, password);
final files = await client.readProps('/path/');
```

**优势**:
- ✅ 代码量减少 50%+
- ✅ 自动处理 XML 解析
- ✅ 内置认证管理
- ✅ 更好的错误处理

---

### **2. API 兼容性保证**

**原则**: 对外 API 保持不变，内部实现替换

**示例**:
```dart
// 旧实现（http 包）
Future<List<WebDavFile>> listFiles() async {
  // 手动发送 PROPFIND 请求
  // 手动解析 XML
  // ...
}

// 新实现（webdav_client_plus）
Future<List<WebDavFile>> listFiles() async {
  // 使用 webdav_client_plus
  final props = await _webdavClient.readProps(path);
  // 转换为 WebDavFile
  // ...
}

// 调用者无需修改
final files = await webDav.listFiles();
```

---

### **3. 跨平台适配**

**目标平台**: iOS, Android, Windows

**注意事项**:
- ✅ 纯 Dart 实现，无平台特定代码
- ✅ webdav_client_plus 支持所有平台
- ✅ File 操作使用 dart:io（跨平台）

---

## 📚 **参考文档**

- [原项目 WebDav.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/lib/webdav/WebDav.kt)
- [原项目 Authorization.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/lib/webdav/Authorization.kt)
- [原项目 WebDavFile.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/lib/webdav/WebDavFile.kt)
- [原项目 WebDavException.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/lib/webdav/WebDavException.kt)
- [webdav_client_plus 文档](https://pub.dev/packages/webdav_client_plus)
- [当前实现 web_dav.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/libs/webdav/web_dav.dart)

---

**创建时间**: 2026-05-01  
**实施者**: AI Assistant  
**审核状态**: 📋 待用户确认
