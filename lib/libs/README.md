# Libs模块

本目录包含从原项目迁移的核心库模块，提供跨平台的业务逻辑实现。

---

## 📁 目录结构

```
lib/libs/
├── README.md                    # 本文件
├── webdav/                      # WebDAV协议实现
│   ├── README.md
│   ├── web_dav.dart            # WebDAV客户端主类
│   ├── web_dav_file.dart       # WebDAV文件模型
│   ├── web_dav_exception.dart  # WebDAV异常
│   └── authorization.dart      # 授权管理
├── umd/                         # UMD电子书解析
│   ├── README.md
│   ├── umd.dart                # 统一导出
│   ├── umd_parse.dart          # UMD解析主入口
│   ├── umd_reader.dart         # UMD格式解析器
│   ├── stream_reader.dart      # 流读取器
│   ├── domain/                 # 数据模型
│   │   ├── umd_book.dart
│   │   ├── umd_header.dart
│   │   ├── umd_chapters.dart
│   │   └── umd_cover.dart
│   └── utils/
│       └── umd_utils.dart      # 工具类
└── mobi/                        # MOBI电子书解析
    ├── README.md
    ├── mobi_book.dart          # MOBI书籍基类
    ├── kf6_book.dart           # KF6格式支持
    ├── kf8_book.dart           # KF8格式支持
    ├── mobi_reader.dart        # MOBI阅读器
    ├── entities/               # 实体类
    ├── decompress/             # 解压缩算法
    └── utils/                  # 工具类
```

---

## 📦 已迁移模块

### 1. WebDAV模块 (进行中)

**原项目**: `legado/app/src/main/java/io/legado/app/lib/webdav/`  
**状态**: 🚧 **迁移中**

**文件清单**:
- ✅ `web_dav_exception.dart` - WebDAV异常类
- ⏳ `web_dav.dart` - WebDAV客户端（TODO）
- ⏳ `web_dav_file.dart` - WebDAV文件模型（TODO）
- ⏳ `authorization.dart` - 授权管理（TODO）

**功能特性**:
- WebDAV协议完整实现（PROPFIND, MKCOL, PUT, DELETE等）
- 文件/目录操作
- 授权管理（Basic Auth）
- 跨平台支持（iOS/Android/Windows/macOS/Linux）

**依赖**:
- `http` 或 `dio` - HTTP客户端
- `xml` - XML解析（WebDAV响应）

---

### 2. UMD模块 (✅ 已完成)

**原项目**: `legado/modules/book/src/main/java/me/ag2s/umdlib/`  
**状态**: ✅ **已完成**

**文件清单** (7个文件):
- ✅ `umd.dart` - 统一导出文件
- ✅ `umd_parse.dart` - UMD解析主入口（简洁 API）
- ✅ `umd_reader.dart` - UMD格式解析器（核心逻辑）
- ✅ `stream_reader.dart` - 流读取器（底层字节操作）
- ✅ `domain/umd_book.dart` - UMD书籍数据结构
- ✅ `domain/umd_header.dart` - UMD头部信息
- ✅ `domain/umd_chapters.dart` - UMD章节管理
- ✅ `domain/umd_cover.dart` - UMD封面数据
- ✅ `utils/umd_utils.dart` - 工具类（编码转换、压缩等）

**功能特性**:
- UMD格式完整解析（手动实现，无第三方依赖）
- 元数据提取（标题、作者、类型、出版商等）
- 封面图片提取（JPEG格式）
- 章节列表和内容提取
- UTF-16LE编码转换
- ZLib解压缩
- 跨平台支持（iOS/Android/Windows/macOS/Linux）

**使用示例**:
```dart
import 'package:legado_flutter/libs/umd.dart';

final umdBook = UmdParse.parse('path/to/book.umd');
if (umdBook != null) {
  print('标题: ${UmdParse.getTitle(umdBook)}');
  print('作者: ${UmdParse.getAuthor(umdBook)}');
  final titles = UmdParse.getChapterTitles(umdBook);
  print('章节数: ${titles.length}');
}
```

**依赖**:
- `archive` - ZLib解压缩

---

### 3. MOBI模块 (待开始)

**原项目**: `legado/app/src/main/java/io/legado/app/lib/mobi/`  
**状态**: 📋 **计划中**

**文件清单** (34个文件):
- ⏳ 核心类 (4个)
- ⏳ 实体类 (20个)
- ⏳ 解压缩 (5个)
- ⏳ 工具类 (2个)

**功能特性**:
- MOBI/KF6/KF8格式解析
- 元数据提取
- 内容解压缩（Huffcdic, Lz77）
- 目录树构建

**依赖**:
- `archive` - 压缩/解压缩
- `convert` - 字节转换

---

## ❌ 未迁移模块（使用Flutter生态替代）

### Cronet模块
- **原因**: Flutter已有Dio作为HTTP客户端
- **替代方案**: `dio` + `dio_cookie_manager`

### Theme模块
- **原因**: Flutter有Material/Cupertino主题系统
- **替代方案**: `ThemeData` + 自定义主题

### Prefs模块
- **原因**: Flutter有shared_preferences
- **替代方案**: `shared_preferences` 或 `hive`

### Dialogs模块
- **原因**: Flutter有自己的Dialog系统
- **替代方案**: `showDialog`, `AlertDialog`

### Permission模块
- **原因**: Flutter有permission_handler
- **替代方案**: `permission_handler`

### ICU4J模块
- **原因**: Dart有intl包
- **替代方案**: `intl`

### Aliyun模块
- **原因**: 使用阿里云官方Flutter SDK
- **替代方案**: 阿里云Flutter SDK

---

## 🔧 开发指南

### 添加新模块

1. 在`lib/libs/`下创建模块目录
2. 创建`README.md`说明模块功能
3. 按照原项目结构组织文件
4. 编写单元测试
5. 更新本文档

### 命名规范

- **文件名**: snake_case（如`web_dav.dart`）
- **类名**: PascalCase（如`WebDav`）
- **方法/变量**: camelCase（如`getFileList`）

### 代码风格

- 遵循Dart官方风格指南
- 使用`const`构造函数（如适用）
- 添加完整的文档注释
- 异步方法返回`Future<T>`

---

## 📝 迁移进度

| 模块 | 文件数 | 已完成 | 进度 | 状态 |
|------|--------|--------|------|------|
| WebDAV | 4 | 1 | 25% | 🚧 进行中 |
| UMD | 9 | 9 | 100% | ✅ 已完成 |
| MOBI | 34 | 0 | 0% | 📋 计划中 |
| Cronet | 11 | 0 | 0% | ❌ 不迁移 |
| Theme | 16 | 0 | 0% | ❌ 不迁移 |
| 其他 | 28 | 0 | 0% | ❌ 不迁移 |

**总计**: 102个文件，10个完成，迁移率9.8%

---

## 🚀 下一步计划

### 短期（本周）
1. ✅ 创建libs目录结构
2. ✅ 完成UMD模块迁移（100%）
3. 🚧 完成WebDAV模块迁移
4. 📋 开始MOBI模块框架搭建

### 中期（本月）
1. 完成MOBI模块核心类迁移
2. 编写单元测试
3. 集成到主项目

### 长期
1. 评估Cronet和Theme模块必要性
2. 优化性能
3. 完善文档

---

## 📚 参考文档

- [LIBS_MIGRATION_PLAN.md](../../docs/LIBS_MIGRATION_PLAN.md) - 详细迁移计划
- [COMPLETION_ANALYSIS_REPORT.md](../../docs/COMPLETION_ANALYSIS_REPORT.md) - 完成度分析报告

---

**最后更新**: 2026-05-01  
**维护者**: Legado Flutter团队
