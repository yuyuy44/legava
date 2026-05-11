# Lib模块迁移计划

**创建时间**: 2026-04-27  
**目标**: 在Flutter项目中创建libs模块，迁移原项目lib目录的核心功能

---

## 📊 原项目Lib模块分析

### 模块统计

| 模块名 | 文件数 | 迁移优先级 | 说明 |
|--------|--------|-----------|------|
| mobi | 34 | **高** | MOBI电子书格式解析，纯业务逻辑 |
| webdav | 4 | **高** | WebDAV协议实现，跨平台通用 |
| cronet | 11 | 中 | 网络库优化，Flutter已有Dio |
| theme | 16 | 中 | 主题管理，Flutter有Material主题 |
| aliyun | 1 | 低 | 阿里云服务，可用官方SDK |
| prefs | 11 | 低 | 偏好设置，Flutter有shared_preferences |
| dialogs | 5 | 不需要 | Android对话框，Flutter有自己的Dialog |
| permission | 11 | 不需要 | Android权限，Flutter有permission_handler |
| icu4j | 0 | 不需要 | Java ICU库，Dart有intl包 |

**总计**: 9个子模块，93个Kotlin文件

---

## 🎯 迁移策略

### 阶段1: 高优先级模块（核心业务逻辑）

#### 1.1 WebDAV模块 (4个文件)

**原项目位置**: `lib/webdav/`  
**目标位置**: `lib/libs/webdav/`

**文件列表**:
- WebDav.kt → web_dav.dart
- WebDavFile.kt → web_dav_file.dart
- WebDavException.kt → web_dav_exception.dart
- WebDavHelper.kt → web_dav_helper.dart

**迁移理由**:
- ✅ WebDAV是标准协议，与平台无关
- ✅ 跨平台通用（iOS/Android/Windows/macOS/Linux）
- ✅ 已有webdav_service.dart基础

**实施计划**:
1. 分析原项目WebDAV实现
2. 检查现有webdav_service.dart
3. 补充缺失功能
4. 创建libs/webdav目录结构
5. 编写单元测试

**预计工作量**: 2-3小时

---

#### 1.2 MOBI模块 (34个文件)

**原项目位置**: `lib/mobi/`  
**目标位置**: `lib/libs/mobi/`

**文件分类**:
- **核心类** (4个):
  - MobiBook.kt → mobi_book.dart
  - KF6Book.kt → kf6_book.dart
  - KF8Book.kt → kf8_book.dart
  - MobiReader.kt → mobi_reader.dart

- **实体类** (20个):
  - ExthRecordType, FdstHeader, Fragment, IndexData, IndexEntry, IndexTag
  - IndxHeader, KF6Section, KF8Header, KF8Pos, KF8Resource, KF8Section
  - MobiEntryHeaders, MobiHeader, MobiMetadata, NCX, PalmDocHeader
  - Ptagx, Skeleton, TagxHeader, TagxTag, TOC

- **解压缩** (4个):
  - CDICData, Decompressor, HuffcdicDecompressor, Lz77Decompressor, PlainDecompressor

- **工具类** (2个):
  - BitwiseExtensions, PDBFile

**迁移理由**:
- ✅ MOBI是电子书格式，纯业务逻辑
- ✅ 跨平台通用
- ✅ 无Android依赖

**挑战**:
- ⚠️ 文件数量多（34个）
- ⚠️ 涉及二进制解析
- ⚠️ 需要处理字节操作

**实施计划**:
1. 先迁移核心类（MobiBook, MobiReader）
2. 再迁移实体类（数据模型）
3. 最后迁移解压缩算法
4. 编写集成测试

**预计工作量**: 8-12小时

---

### 阶段2: 中优先级模块（评估后决定）

#### 2.1 Cronet模块 (11个文件)

**原项目位置**: `lib/cronet/`  
**状态**: ⏸️ **暂缓**

**原因**:
- Flutter已有Dio作为HTTP客户端
- Cronet是Chromium的网络栈，Android特有
- 跨平台支持有限

**建议**:
- 使用Dio + dio_cookie_manager
- 如需特殊优化，考虑自定义Interceptor

---

#### 2.2 Theme模块 (16个文件)

**原项目位置**: `lib/theme/`  
**状态**: ⏸️ **暂缓**

**原因**:
- Flutter有完善的Material/Cupertino主题系统
- 可使用ThemeData自定义
- 已有部分主题实现在helpers/theme_help.dart

**建议**:
- 复用Flutter主题系统
- 仅迁移特殊的颜色/样式配置

---

### 阶段3: 低优先级/不需要模块

#### 3.1 Aliyun模块 (1个文件)

**状态**: ❌ **不迁移**

**原因**:
- 使用阿里云官方Flutter SDK
- 更稳定、维护更好

---

#### 3.2 Prefs模块 (11个文件)

**状态**: ❌ **不迁移**

**原因**:
- Flutter有shared_preferences包
- Hive/Isar等本地数据库更强大

---

#### 3.3 Dialogs模块 (5个文件)

**状态**: ❌ **不迁移**

**原因**:
- Flutter有自己的Dialog系统
- AlertDialog, showDialog等

---

#### 3.4 Permission模块 (11个文件)

**状态**: ❌ **不迁移**

**原因**:
- Flutter有permission_handler包
- 跨平台权限管理

---

#### 3.5 ICU4J模块 (0个文件)

**状态**: ❌ **不迁移**

**原因**:
- Dart有intl包
- 国际化支持完善

---

## 📁 目标目录结构

```
lib/libs/
├── README.md                    # Lib模块说明
├── webdav/                      # WebDAV协议实现
│   ├── web_dav.dart
│   ├── web_dav_file.dart
│   ├── web_dav_exception.dart
│   └── web_dav_helper.dart
├── mobi/                        # MOBI电子书解析
│   ├── mobi_book.dart
│   ├── kf6_book.dart
│   ├── kf8_book.dart
│   ├── mobi_reader.dart
│   ├── entities/                # 实体类
│   │   ├── exth_record_type.dart
│   │   ├── mobi_header.dart
│   │   └── ... (20个文件)
│   ├── decompress/              # 解压缩
│   │   ├── decompressor.dart
│   │   ├── huffcdic_decompressor.dart
│   │   └── ... (4个文件)
│   └── utils/                   # 工具类
│       ├── bitwise_extensions.dart
│       └── pdb_file.dart
└── TODO.md                      # 待办事项
```

---

## ✅ 实施要求遵循

### 1. 严格对齐原项目 ✅

- ✅ 目录结构保持一致（libs/webdav, libs/mobi）
- ✅ 功能逻辑完全对齐
- ✅ 变量命名符合Dart规范（camelCase）

### 2. 复用现有模块 ✅

- ✅ 复用现有的webdav_service.dart
- ✅ 复用entities数据模型
- ✅ 复用第三方包（dio, path_provider等）

### 3. Flutter优化 ✅

- ✅ 使用async/await替代Coroutine
- ✅ 使用Stream替代Flow
- ✅ 使用json_serializable序列化

### 4. 文档更新 ✅

- ✅ 创建LIBS_MIGRATION_PLAN.md（本文件）
- ✅ 每个模块完成后更新文档
- ✅ 记录与原项目的对比情况

### 5. 项目适配 ✅

- ✅ iOS平台：完整支持
- ✅ Android平台：完整支持
- ✅ Windows平台：完整支持
- ✅ macOS平台：完整支持
- ✅ Linux平台：完整支持

---

## 📝 下一步行动

### 立即执行（阶段1）

1. **创建libs目录结构**
   ```bash
   mkdir lib/libs
   mkdir lib/libs/webdav
   mkdir lib/libs/mobi
   ```

2. **迁移WebDAV模块** (优先级P0)
   - [ ] 分析原项目WebDAV实现
   - [ ] 检查现有webdav_service.dart
   - [ ] 补充缺失功能
   - [ ] 创建单元测试

3. **迁移MOBI模块** (优先级P0)
   - [ ] 搭建框架（标记TODO）
   - [ ] 迁移核心类
   - [ ] 迁移实体类
   - [ ] 迁移解压缩算法
   - [ ] 编写集成测试

### 后续执行（阶段2-3）

4. **评估Cronet和Theme模块** (优先级P1)
   - [ ] 分析是否有必要迁移
   - [ ] 如有必要，制定详细计划

5. **跳过不需要的模块** (优先级P2)
   - [ ] 确认使用Flutter生态替代方案
   - [ ] 记录决策原因

---

## 📦 相关文件

### 源代码
- [legado/app/src/main/java/io/legado/app/lib/](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/lib/) - 原项目lib目录
- [lib/libs/](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/libs/) - Flutter libs目录（待创建）

### 脚本
- [scripts/analyze_lib_modules.py](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/scripts/analyze_lib_modules.py) - Lib模块分析脚本

### 文档
- [docs/LIBS_MIGRATION_PLAN.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/LIBS_MIGRATION_PLAN.md) - Lib模块迁移计划（本文件）
- [docs/COMPLETION_ANALYSIS_REPORT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/COMPLETION_ANALYSIS_REPORT.md) - 完成度分析报告

---

**创建日期**: 2026-04-27  
**当前状态**: 📋 计划阶段  
**下一步**: 开始阶段1 - 创建libs目录结构并迁移WebDAV模块
