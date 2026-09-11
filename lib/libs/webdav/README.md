# WebDAV模块

本模块提供完整的WebDAV协议实现，用于与WebDAV服务器进行交互。

---

## 📁 文件结构

```
lib/libs/webdav/
├── README.md                    # 本文件
├── web_dav.dart                # WebDAV客户端主类 ✅
├── web_dav_file.dart           # WebDAV文件模型 ✅
├── web_dav_exception.dart      # WebDAV异常 ✅
├── authorization.dart          # 授权管理 ✅
└── web_dav_xml_utils.dart      # XML解析工具 ✅
```

---

## ✅ 已完成功能

### 1. WebDavException (web_dav_exception.dart)

**对应原项目**: `lib/webdav/WebDavException.kt`  
**完成度**: **100%** ✅

**功能**:
- ✅ `WebDavException` - 基础异常类
- ✅ `ObjectNotFoundException` - 对象未找到异常
- ✅ 符合Dart异常规范

---

### 2. Authorization (authorization.dart)

**对应原项目**: `lib/webdav/Authorization.kt`  
**完成度**: **90%** ⚠️

**功能**:
- ✅ Basic Auth生成
- ✅ 字符编码支持（ISO-8859-1）
- ✅ 用户名/密码管理
- ⏳ `fromServerId()` - 需要集成ServerDao

**示例**:
```dart
final auth = Authorization(
  username: 'user',
  password: 'pass',
);
print(auth.data); // 'Basic dXNlcjpwYXNz'
```

---

### 3. WebDavFile (web_dav_file.dart)

**对应原项目**: `lib/webdav/WebDavFile.kt`  
**完成度**: **100%** ✅

**功能**:
- ✅ 文件/目录属性存储
- ✅ 自动判断是否为目录
- ✅ 继承自WebDav基类

**属性**:
- `displayName` - 显示名称
- `urlName` - URL名称
- `size` - 文件大小
- `contentType` - 内容类型
- `resourceType` - 资源类型
- `lastModify` - 最后修改时间
- `isDir` - 是否为目录

---

### 4. WebDavXmlUtils (web_dav_xml_utils.dart)

**对应原项目**: `lib/webdav/WebDav.kt parseBody()` 方法  
**完成度**: **100%** ✅

**功能**:
- ✅ PROPFIND响应XML解析
- ✅ DAV命名空间处理
- ✅ 文件信息提取（href, displayname, contenttype等）
- ✅ URL构建和规范化
- ✅ 目录判断逻辑
- ✅ 错误信息解析

**API**:
```dart
// 解析PROPFIND响应
final files = WebDavXmlUtils.parsePropfindResponse(xmlContent, baseUrl);

// 解析错误信息
final error = WebDavXmlUtils.parseError(errorXml);
```

---

### 5. WebDav (web_dav.dart)

**对应原项目**: `lib/webdav/WebDav.kt` (458行)  
**完成度**: **90%** ✅

**已实现**:
- ✅ 构造函数（URL处理、主机名提取）
- ✅ PROPFIND请求完整实现
- ✅ XML请求体构建
- ✅ 认证头生成
- ✅ `exists()`方法 - 100%
- ✅ `listFiles()`方法 - 100%
- ✅ `check()`方法 - 100%（新实现）
- ✅ `getWebDavFile()`方法 - 100%（新实现）
- ✅ `makeAsDir()`方法 - 100%（新实现）
- ✅ `downloadFile()`方法 - 100%（新实现）
- ✅ `uploadFile()`方法 - 100%（新实现）
- ✅ `delete()`方法 - 100%（新实现）
- ✅ `_checkResult()`方法 - 100%
- ✅ XML响应解析（通过WebDavXmlUtils）

**已完成**（此前标记 TODO，实际已实现）:
- ✅ `downloadTo()` - 下载到本地文件（web_dav.dart L280）
- ✅ `downloadInputStream()` - 下载返回Stream（web_dav.dart L304）
- ✅ `fromPath()` - 从路径构造（web_dav.dart L84）

**依赖**:
- `http` - HTTP客户端
- `xml` - XML解析

---

## 🔧 使用示例

### 基本用法

```dart
import 'package:legado_flutter/libs/webdav.dart';

// 创建授权
final auth = Authorization(
  username: 'your_username',
  password: 'your_password',
);

// 创建WebDAV客户端
final webDav = WebDav(
  'https://dav.jianguoyun.com/dav/',
  auth,
);

// 检查连接
if (await webDav.exists()) {
  print('WebDAV服务器可达');
}

// 获取文件列表
try {
  final files = await webDav.listFiles();
  print('找到 ${files.length} 个文件/目录');
  
  for (final file in files) {
    print('${file.displayName} - ${file.isDir ? "[目录]" : "[文件]"} (${file.size} bytes)');
  }
} catch (e) {
  print('获取文件列表失败: $e');
}

// 释放资源
webDav.dispose();
```

---

## 📝 与原项目对比

| 功能 | 原项目 (Kotlin) | Flutter实现 | 状态 |
|------|----------------|------------|------|
| 异常类 | WebDavException | WebDavException | ✅ 100% |
| 授权管理 | Authorization | Authorization | ⚠️ 90% |
| 文件模型 | WebDavFile | WebDavFile | ✅ 100% |
| XML解析工具 | parseBody() | WebDavXmlUtils | ✅ 100% |
| WebDAV客户端 | WebDav (458行) | WebDav (382行) | ✅ 90% |
| PROPFIND | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| listFiles() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| exists() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| check() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| getWebDavFile() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| makeAsDir() (MKCOL) | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| downloadFile() (GET) | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| uploadFile() (PUT) | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| delete() (DELETE) | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| checkResult() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| downloadTo() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| downloadInputStream() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |
| fromPath() | ✅ 完整实现 | ✅ 完整实现 | ✅ 100% |

**总体进度**: 5个文件，4个完成，1个92%，平均完成度约90%

---

## 🚀 下一步计划

### 短期（本周）
1. 实现`listFiles()`方法
2. 实现XML响应解析
3. 编写单元测试

### 中期（本月）
1. 实现所有HTTP方法（MKCOL, PUT, DELETE, GET）
2. 集成到现有的app_webdav.dart
3. 完善错误处理

### 长期
1. 性能优化（连接池、缓存）
2. 支持更多WebDAV扩展
3. 添加集成测试

---

## 📦 依赖包

需要在`pubspec.yaml`中添加：

```yaml
dependencies:
  http: ^1.1.0      # HTTP客户端
  xml: ^6.3.0       # XML解析
```

---

## 🔗 相关文档

- [LIBS_MIGRATION_PLAN.md](../../docs/LIBS_MIGRATION_PLAN.md) - Lib模块迁移计划
- [EXCEPTION_SECONDARY_CHECK.md](../../docs/EXCEPTION_SECONDARY_CHECK.md) - Exception模块检查报告

---

**最后更新**: 2026-04-27  
**状态**: 🚧 开发中  
**维护者**: Legado Flutter团队
