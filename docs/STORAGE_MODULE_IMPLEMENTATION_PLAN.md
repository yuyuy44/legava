# help/storage 模块实施计划

## 📋 概述

`help/storage` 模块负责 Legado 的数据备份、恢复和迁移功能。这是一个**核心功能模块**，但实现复杂度较高。

---

## 🔍 原项目分析

### 文件结构

| 文件 | 大小 | 功能 | 优先级 |
|------|------|------|--------|
| `Backup.kt` | 11.5KB | 备份功能 | 🔴 高 |
| `Restore.kt` | 12.6KB | 恢复功能 | 🔴 高 |
| `BackupConfig.kt` | 4.9KB | 备份配置 | 🟡 中 |
| `ImportOldData.kt` | 16.6KB | 导入旧数据 | 🟢 低 |
| `BackupAES.kt` | 0.3KB | 备份加密 | 🟢 低 |

**总计**: 约 46KB 代码

---

## 💡 实施策略

### Phase 1: 基础框架（✅ 已完成）

- ✅ 创建目录结构 `lib/helpers/storage/`
- ✅ 创建导出文件 `storage.dart`
- ✅ 实现 `BackupConfig.dart`（备份配置）
- ⏳ 创建其他文件的框架（带TODO）

### Phase 2: 核心功能（⏳ 待实施）

#### 2.1 Backup.dart - 备份功能

**原项目功能**：
- 备份书籍、书源、配置到 ZIP 文件
- 支持本地备份和 WebDAV 备份
- 异步协程执行
- 进度回调

**Flutter 实现要点**：
```dart
class Backup {
  /// 执行备份
  static Future<void> backup({
    required String backupPath,
    required BuildContext context,
    void Function(double progress)? onProgress,
  }) async {
    // TODO: 实现备份逻辑
    // 1. 收集需要备份的数据
    // 2. 导出为 JSON
    // 3. 压缩为 ZIP
    // 4. 保存到指定路径
  }
  
  /// 备份书籍
  static Future<void> backupBooks(String zipPath) async {
    // TODO: 从数据库导出书籍
  }
  
  /// 备份书源
  static Future<void> backupBookSources(String zipPath) async {
    // TODO: 从数据库导出书源
  }
  
  /// 备份配置
  static Future<void> backupConfig(String zipPath) async {
    // TODO: 导出 SharedPreferences
  }
}
```

**依赖**：
- `archive` - ZIP 压缩/解压
- `path_provider` - 获取存储路径
- `file_picker` - 选择保存位置

---

#### 2.2 Restore.dart - 恢复功能

**原项目功能**：
- 从 ZIP 文件恢复数据
- 支持增量恢复和完全恢复
- 处理数据库冲突
- 进度回调

**Flutter 实现要点**：
```dart
class Restore {
  /// 执行恢复
  static Future<void> restore({
    required String backupFile,
    required BuildContext context,
    bool incremental = true,
    void Function(double progress)? onProgress,
  }) async {
    // TODO: 实现恢复逻辑
    // 1. 解压 ZIP 文件
    // 2. 解析 JSON 数据
    // 3. 导入到数据库
    // 4. 处理冲突
  }
  
  /// 恢复书籍
  static Future<void> restoreBooks(String zipPath) async {
    // TODO: 导入书籍到数据库
  }
  
  /// 恢复书源
  static Future<void> restoreBookSources(String zipPath) async {
    // TODO: 导入书源到数据库
  }
}
```

---

#### 2.3 ImportOldData.dart - 导入旧数据

**原项目功能**：
- 从旧版本 Legado 导入数据
- 数据格式转换
- 兼容性处理

**Flutter 实现要点**：
```dart
class ImportOldData {
  /// 导入旧版本数据
  static Future<void> importOldVersion({
    required String oldDataPath,
    void Function(double progress)? onProgress,
  }) async {
    // TODO: 检测旧版本数据格式
    // TODO: 转换数据格式
    // TODO: 导入到新数据库
  }
}
```

**优先级**: 🟢 低（可选功能）

---

#### 2.4 BackupAES.dart - 备份加密

**原项目功能**：
- AES 加密备份文件
- 使用密码保护

**Flutter 实现要点**：
```dart
import 'package:pointycastle/export.dart';

class BackupAES {
  /// 加密数据
  static Uint8List encrypt(Uint8List data, String password) {
    // TODO: 使用 pointycastle 实现 AES 加密
  }
  
  /// 解密数据
  static Uint8List decrypt(Uint8List data, String password) {
    // TODO: 使用 pointycastle 实现 AES 解密
  }
}
```

**依赖**：
- `pointycastle` - 加密库（已存在）

**优先级**: 🟢 低（可选功能）

---

## 🎯 实施步骤

### Step 1: 创建框架文件（今天完成）

- [x] `storage.dart` - 导出文件
- [x] `backup_config.dart` - 备份配置
- [ ] `backup.dart` - 备份框架（带TODO）
- [ ] `restore.dart` - 恢复框架（带TODO）
- [ ] `import_old_data.dart` - 导入框架（带TODO）
- [ ] `backup_aes.dart` - 加密框架（带TODO）

### Step 2: 实现核心功能（后续会话）

- [ ] 实现 `Backup.backup()` - 完整备份逻辑
- [ ] 实现 `Restore.restore()` - 完整恢复逻辑
- [ ] 集成 ZIP 压缩/解压
- [ ] 添加进度回调
- [ ] 错误处理

### Step 3: 测试和优化（最后）

- [ ] 单元测试
- [ ] 跨平台测试（iOS/Android/Windows）
- [ ] 性能优化
- [ ] 文档完善

---

## 📦 依赖检查

### 已有依赖
- ✅ `archive: ^4.0.9` - ZIP 压缩/解压
- ✅ `path_provider: ^2.1.5` - 路径管理
- ✅ `file_picker: ^11.0.2` - 文件选择
- ✅ `pointycastle` - 加密（通过 crypto 模块）

### 需要添加的依赖
- ❌ 无（所有依赖已存在）

---

## ⚠️ 技术挑战

### 1. 平台差异

**原项目（Android）**：
- 使用 `DocumentFile` 访问文件
- 使用 `SharedPreferences` 存储配置
- 使用 Android 特有的 URI scheme

**Flutter（跨平台）**：
- 使用 `file_picker` 选择文件
- 使用 `shared_preferences` 存储配置
- 使用标准文件路径

**解决方案**：
- 使用条件导入处理平台差异
- 提供统一的 API 接口

---

### 2. 数据库导出/导入

**挑战**：
- sqflite 不支持直接导出整个数据库
- 需要逐个表导出为 JSON
- 恢复时需要处理外键约束

**解决方案**：
- 使用 DAO 层逐个导出数据
- 按依赖顺序导入（先导入被引用的表）
- 使用事务保证原子性

---

### 3. 大文件处理

**挑战**：
- 备份文件可能很大（包含书籍封面等）
- 需要流式处理避免内存溢出

**解决方案**：
- 使用流式 ZIP 压缩
- 分块读取/写入文件
- 显示进度条

---

## 📝 使用示例

### 备份数据

```dart
import 'package:legado_flutter/helpers/helpers.dart';

// 执行备份
await Backup.backup(
  backupPath: '/path/to/backup.zip',
  context: context,
  onProgress: (progress) {
    print('备份进度: ${progress * 100}%');
  },
);
```

### 恢复数据

```dart
// 执行恢复
await Restore.restore(
  backupFile: '/path/to/backup.zip',
  context: context,
  incremental: true, // 增量恢复
  onProgress: (progress) {
    print('恢复进度: ${progress * 100}%');
  },
);
```

### 配置备份选项

```dart
// 设置忽略阅读配置
BackupConfig.ignoreConfig[BackupConfig.readConfigKey] = true;
await BackupConfig.saveIgnoreConfig();
```

---

## 📊 工作量估算

| 任务 | 预计时间 | 难度 |
|------|---------|------|
| 创建框架文件 | 30分钟 | ⭐ |
| 实现 Backup 核心逻辑 | 4-6小时 | ⭐⭐⭐ |
| 实现 Restore 核心逻辑 | 4-6小时 | ⭐⭐⭐ |
| 实现 ImportOldData | 2-3小时 | ⭐⭐ |
| 实现 BackupAES | 1小时 | ⭐ |
| 测试和优化 | 2-3小时 | ⭐⭐ |
| **总计** | **13-19小时** | - |

---

## 🎯 下一步行动

### 立即执行
1. ✅ 创建基础框架文件
2. ⏳ 更新 `helpers.dart` 导出 storage 模块
3. ⏳ 验证编译通过

### 后续会话
1. 实现 `Backup.dart` 核心逻辑
2. 实现 `Restore.dart` 核心逻辑
3. 集成测试

---

## 📁 相关文件

### 已创建
- [lib/helpers/storage/storage.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/helpers/storage/storage.dart)
- [lib/helpers/storage/backup_config.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/helpers/storage/backup_config.dart)

### 待创建
- [ ] `lib/helpers/storage/backup.dart`
- [ ] `lib/helpers/storage/restore.dart`
- [ ] `lib/helpers/storage/import_old_data.dart`
- [ ] `lib/helpers/storage/backup_aes.dart`

### 需要更新
- [ ] `lib/helpers/helpers.dart` - 添加 storage 导出

---

## 🎉 总结

**help/storage 模块是一个复杂但重要的功能模块**：

- ✅ **框架已搭建** - 目录结构和基础类已创建
- ⏳ **核心待实现** - Backup/Restore 逻辑需要详细实现
- ⚠️ **技术挑战** - 平台差异、数据库操作、大文件处理
- 📦 **依赖就绪** - 所有需要的依赖已存在

**建议采用分阶段实施策略**：
1. 先完成框架搭建（本次会话）
2. 再逐步实现核心功能（后续会话）
3. 最后进行测试和优化

这样可以确保架构正确，避免返工。
