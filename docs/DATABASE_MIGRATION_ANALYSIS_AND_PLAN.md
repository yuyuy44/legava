# AppDatabase & DatabaseMigrations 对齐分析与实施计划

**对比时间**: 2026-04-27  
**对比方式**: 详细代码分析 + 手动验证  
**对比目标**: 确保数据库配置和迁移逻辑100%对齐原项目

---

## 📋 原项目分析

### AppDatabase.kt (244行)

#### 核心功能
1. **Room数据库配置**
   - 数据库名称: `legado.db`
   - 数据库版本: 75
   - 21个实体类
   - 1个视图 (BookSourcePart)
   - 32个自动迁移 (AutoMigration 43→75)

2. **DAO抽象方法** (21个)
   - bookDao, bookGroupDao, bookSourceDao, bookChapterDao
   - replaceRuleDao, searchBookDao, searchKeywordDao
   - rssSourceDao, bookmarkDao, rssArticleDao, rssStarDao
   - rssReadRecordDao, cookieDao, txtTocRuleDao
   - readRecordDao, httpTTSDao, cacheDao
   - ruleSubDao, dictRuleDao, keyboardAssistsDao, serverDao

3. **数据库回调 (dbCallback)**
   - **onCreate**: 设置Locale为中文（API 23+）
   - **onOpen**: 
     - 插入默认书籍分组（6个）
     - 清理loginUi字段（book_sources, rssSources, httpTTS）
     - 设置httpTTS并发率默认值
     - 初始化keyboardAssists数据

#### 关键常量
```kotlin
const val DATABASE_NAME = "legado.db"
const val BOOK_TABLE_NAME = "books"
const val BOOK_SOURCE_TABLE_NAME = "book_sources"
const val RSS_SOURCE_TABLE_NAME = "rssSources"
```

---

### DatabaseMigrations.kt (374行)

#### 迁移数组 (migrations_10_43)
包含33个手动迁移（version 10 → 43）：
- migration_10_11: 重建txtTocRules表
- migration_11_12: rssSources添加style字段
- migration_12_13: rssSources添加articleStyle字段
- migration_13_14: 重建books表（添加多个字段）
- ... (共33个迁移)

#### 自动迁移规范 (AutoMigrationSpec)
1. **Migration_54_55**: 更新books表的type字段
   - BookSourceType.audio → BookType.audio
   - BookSourceType.image → BookType.image
   - BookSourceType.file → BookType.webFile
   - BookSourceType.default → BookType.text
   - 标记本地书籍 (local/webDav)

2. **Migration_64_65**: 删除book_sources表的enabledReview字段

---

## 🔍 Flutter 项目现状分析

### database_helper.dart (487行)

#### 已实现功能 ✅
1. **数据库配置**
   - ✅ 数据库名称: `legado.db`
   - ✅ 数据库版本: 75
   - ✅ 跨平台支持 (Windows/Linux/macOS使用FFI)
   - ✅ 外键支持: PRAGMA foreign_keys = ON
   - ✅ WAL模式: PRAGMA journal_mode = WAL

2. **表创建** (_createDB)
   - ✅ 21个表全部创建
   - ✅ 所有字段与原项目对齐
   - ✅ 索引创建完整
   - ✅ 默认分组数据插入（6个）

3. **辅助方法**
   - ✅ hasBook() - 检查书籍是否存在
   - ✅ hasRssSource() - 检查RSS源是否存在
   - ✅ close() - 关闭数据库

#### 缺失功能 ❌
1. **数据库迁移逻辑** (_upgradeDB)
   - ❌ TODO注释，未实现
   - ❌ 缺少33个手动迁移（10→43）
   - ❌ 缺少2个自动迁移规范（54→55, 64→65）

2. **数据库回调**
   - ❌ onCreate时设置Locale（Android特有，可忽略）
   - ❌ onOpen时的数据清理逻辑
     - ❌ 清理loginUi字段
     - ❌ 设置httpTTS并发率默认值
     - ❌ 初始化keyboardAssists数据

3. **常量定义**
   - ❌ DATABASE_NAME常量（硬编码在代码中）
   - ❌ 表名常量

---

## 💡 实施方案

### 方案概述

由于Flutter使用sqflite而非Room，需要适配迁移策略：

1. **手动迁移**: 实现33个迁移函数（version 10→43）
2. **自动迁移**: sqflite不支持AutoMigration，需要在_upgradeDB中处理
3. **onOpen逻辑**: 在数据库打开后执行数据清理

### 实施步骤

#### Step 1: 添加常量定义
```dart
class DatabaseConstants {
  static const String databaseName = 'legado.db';
  static const String bookTableName = 'books';
  static const String bookSourceTableName = 'bookSources';
  static const String rssSourceTableName = 'rssSources';
}
```

#### Step 2: 实现数据库迁移
创建33个迁移函数，对应原项目的migration_10_11到migration_42_43

#### Step 3: 实现自动迁移逻辑
在_upgradeDB中处理version 43→75的迁移：
- version 54→55: 更新books表type字段
- version 64→65: 删除bookSources表enabledReview字段（如果存在）

#### Step 4: 实现onOpen逻辑
在数据库打开后执行：
- 清理loginUi字段（'null'字符串→NULL）
- 设置httpTTS并发率默认值
- 初始化keyboardAssists数据（如果为空）

---

## 🎯 预期结果

完成后的database_helper.dart将：
1. ✅ 完整实现33个手动迁移（10→43）
2. ✅ 实现2个特殊迁移逻辑（54→55, 64→65）
3. ✅ 实现onOpen数据清理逻辑
4. ✅ 添加常量定义提升可维护性
5. ✅ 保持跨平台兼容性
6. ✅ 100%对齐原项目功能

---

## 📊 工作量评估

| 任务 | 复杂度 | 预计行数 | 说明 |
|------|--------|---------|------|
| 常量定义 | 低 | 20行 | 简单常量声明 |
| 33个手动迁移 | 中 | 200行 | SQL语句为主 |
| 自动迁移逻辑 | 中 | 50行 | 需要条件判断 |
| onOpen逻辑 | 中 | 80行 | 数据清理和初始化 |
| 测试验证 | 高 | - | 需要多版本测试 |
| **总计** | - | **~350行** | - |

---

## ⚠️ 注意事项

### 1. 跨平台兼容性
- ✅ sqflite在所有平台使用相同SQL语法
- ✅ 无需平台特定代码
- ✅ FFI仅在Windows/Linux/macOS启用

### 2. 迁移安全性
- 每个迁移都需要事务保护
- 迁移失败需要回滚
- 保留旧数据完整性

### 3. 性能考虑
- 批量操作使用事务
- 避免不必要的查询
- 索引优化

### 4. Android特有条件
- onCreate设置Locale仅适用于Android
- Flutter项目可以忽略此功能
- 或使用platform channel实现（不推荐）

---

## 📝 相关文件

### 源代码
- [lib/data/database/database_helper.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/data/database/database_helper.dart) - 待完善

### 参考文件
- [legado/app/src/main/java/io/legado/app/data/AppDatabase.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/data/AppDatabase.kt) - 原项目
- [legado/app/src/main/java/io/legado/app/data/DatabaseMigrations.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/data/DatabaseMigrations.kt) - 原项目

### 依赖常量
- [lib/constants/book_type.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/constants/book_type.dart) - BookType常量
- [lib/constants/book_source_type.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/constants/book_source_type.dart) - BookSourceType常量

---

**下一步**: 开始实施Step 1-4，完善database_helper.dart
