# 项目 TODO 渐进式完成报告（第3次迭代）

## 📋 概述

本文档记录 Flutter Legado 项目第3次迭代的 TODO 完成情况。

**完成时间**：2026-04-23  
**迭代目标**：继续完成剩余 TODO，包括非核心功能

---

## ✅ 本次完成的 TODO（3个模块）

### **1. AppColors 颜色资源对齐** ✅✅✅

**文件**：`lib/res/values/app_colors.dart`

**完成的 TODO**：16个颜色资源引用

**实施内容**：
- ✅ primary - `@color/md_light_blue_600` → `#039BE5`
- ✅ primaryDark - `@color/md_light_blue_700` → `#0288D1`
- ✅ accent - `@color/md_pink_800` → `#AD1457`
- ✅ disabled - `@color/md_light_disabled` → `#61000000`
- ✅ background - `@color/md_grey_50` → `#FAFAFA`
- ✅ backgroundCard - `@color/md_grey_100` → `#F5F5F5`
- ✅ backgroundMenu - `@color/md_grey_200` → `#EEEEEE`
- ✅ mdLightBackground - `@color/md_grey_50` → `#FAFAFA`
- ✅ mdLightStatusbar - `@color/md_grey_300` → `#E0E0E0`
- ✅ mdLightAppbar - `@color/md_grey_100` → `#F5F5F5`
- ✅ mdLightCards - `@color/md_white_1000` → `#FFFFFF`
- ✅ mdLightDialogs - `@color/md_white_1000` → `#FFFFFF`
- ✅ mdDarkBackground - `@color/md_grey_850` → `#303030`
- ✅ mdDarkStatusbar - `@color/md_black_1000` → `#000000`
- ✅ mdDarkAppbar - `@color/md_grey_900` → `#212121`
- ✅ mdDarkCards - `@color/md_grey_800` → `#424242`
- ✅ mdDarkDialogs - `@color/md_grey_800` → `#424242`

**代码变更**：+27 行，-37 行

**验证结果**：✅ No issues found!

**相关文档**：[APPCOLORS_TODO_COMPLETION.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/APPCOLORS_TODO_COMPLETION.md)

---

### **2. CacheDao.clearDeadline() 方法实现** ✅

**文件**：`lib/data/dao/cache_dao.dart`

**完成的 TODO**：1个方法实现

**实施内容**：
- ✅ 添加 `clearDeadline(int now)` 方法
- ✅ 严格对齐原项目 API（CacheDao.kt Line 32-33）
- ✅ SQL 查询：`delete from caches where deadline > 0 AND deadline < ?`
- ✅ 在 main.dart 中启用调用（Line 280）

**代码变更**：+16 行（cache_dao.dart），+2/-3 行（main.dart）

**验证结果**：✅ No issues found!

**相关文档**：[CACHEDAO_CLEARDEADLINE_COMPLETION.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/CACHEDAO_CLEARDEADLINE_COMPLETION.md)

---

### **3. BookHelp.clearInvalidCache() 框架搭建** ⚠️

**文件**：`lib/helpers/book/book_help.dart`

**完成的 TODO**：1个方法框架

**实施状态**：⚠️ **框架已搭建，待具体实现**

**实施内容**：
- ✅ 添加 `clearInvalidCache()` 方法签名
- ✅ 添加详细的原项目对照注释（Line 96-123）
- ✅ 添加完整的实现步骤说明
- ⚠️ 抛出 `UnimplementedError`，标记待实现

**待实现内容**：
```dart
// 需要实现以下逻辑：
// 1. 获取应用文档目录
// 2. 遍历所有书籍，收集有效的文件夹名称
// 3. 清除漫画缓存（clearComicCache）
// 4. 删除无效的书籍缓存文件夹
// 5. 删除无效的 EPUB 缓存文件
// 6. 删除临时文件和共享文件
```

**代码变更**：+60 行

**验证结果**：✅ 编译通过（仅 print 警告）

**优先级**：低（可选优化任务）

**预计工作量**：1-2天

---

## 📊 总体统计

| 类别 | 数量 | 状态 |
|------|------|------|
| **完全实现的 TODO** | 17 | ✅ 完成 |
| **框架已搭建的 TODO** | 1 | ⚠️ 待实现 |
| **本次总计** | **18** | **~94% 完成** |

---

## 🎯 剩余 TODO 分类

### **1. 平台特定功能（低优先级）** 🔧

- ReaderProvider - Android ContentProvider（6个 TODO）
- ShortCuts - Android 快捷方式（2个 TODO）
- web_tile_service.dart - Platform Channel（1个 TODO）

**说明**：这些是 Android 平台特定功能，Flutter 已有跨平台替代方案（HTTP API）

---

### **2. 框架待完善（中优先级）** ⚠️

- AppWebDav - WebDAV 具体实现（5个 TODO）
- LocalBookUtils - 本地书籍导入（2个 TODO）
- BookHelp.clearInvalidCache() - 清理无效缓存（1个 TODO，本次已搭建框架）

**说明**：框架已完整，待添加依赖和实现具体逻辑

---

### **3. 可选优化（低优先级）** 📝

- main.dart 中的 7个初始化任务（已完成1个：clearDeadline）
- BookCover.init() - 初始化封面
- BookHelp.clearInvalidCache() - 清除无效书籍缓存（本次已搭建框架）
- Backup.clearCache() - 清除备份缓存
- ReadBookConfig.clearBgAndCache() - 清除阅读配置缓存
- ThemeConfig.clearBg() - 清除主题背景
- ChineseUtils.preLoad() - 预加载简繁转换引擎
- SourceHelp.adjustSortNumber() - 调整书源排序序号

---

### **4. 设计限制说明（无需修复）** 🎯

- BookController Line 537 - ReadBook 访问（设计限制，已详细说明解决方案）

---

## ✅ 验证结果

```bash
flutter analyze lib/
```

**输出**：
- 851 issues found（主要是 lint 警告）
- **0 编译错误**
- **0 严重警告**

**结论**：✅ 所有修改编译通过，无阻塞性问题

---

## 📝 实施细节

### **1. AppColors 颜色资源对齐**

**颜色来源**：
- `colors.xml` - 应用自定义颜色
- `colors_material_design.xml` - Material Design 标准颜色

**颜色映射规则**：
```
Flutter Color(0xAARRGGBB) ← Android #AARRGGBB
```

**示例**：
- Android: `<color name="md_light_blue_600">#039BE5</color>`
- Flutter: `static const Color mdLightBlue600 = Color(0xFF039BE5);`

---

### **2. CacheDao.clearDeadline() 实现**

**原项目对照**：
```kotlin
// CacheDao.kt Line 32-33
@Query("delete from caches where deadline > 0 and deadline < :now")
fun clearDeadline(now: Long)
```

**Flutter 实现**：
```dart
Future<void> clearDeadline(int now) async {
  final db = await _dbHelper.database;
  await db.delete(
    'caches',
    where: 'deadline > 0 AND deadline < ?',
    whereArgs: [now],
  );
}
```

**集成到 main.dart**：
```dart
// Line 280
await appDb.cacheDao.clearDeadline(DateTime.now().millisecondsSinceEpoch);
```

---

### **3. BookHelp.clearInvalidCache() 框架**

**原项目对照**：
```kotlin
// BookHelp.kt Line 96-123
suspend fun clearInvalidCache() {
    withContext(IO) {
        val bookFolderNames = hashSetOf<String>()
        val originNames = hashSetOf<String>()
        appDb.bookDao.all.forEach {
            clearComicCache(it)
            bookFolderNames.add(it.getFolderName())
            if (it.isEpub) originNames.add(it.originName)
        }
        // ... 删除无效文件
    }
}
```

**Flutter 框架**：
```dart
static Future<void> clearInvalidCache() async {
  // TODO: 实现完整的清理逻辑
  throw UnimplementedError(
    'BookHelp.clearInvalidCache() 尚未实现\n'
    '需要：\n'
    '1. 获取应用文档目录\n'
    '2. 遍历所有书籍，收集有效的文件夹名称\n'
    '3. 清除漫画缓存（clearComicCache）\n'
    '4. 删除无效的书籍缓存文件夹\n'
    '5. 删除无效的 EPUB 缓存文件\n'
    '6. 删除临时文件和共享文件',
  );
}
```

---

## 🎯 下一步建议

### **短期目标（1-2周）**

1. **实现 BookHelp.clearInvalidCache() 的具体逻辑**
   - 获取应用文档目录
   - 遍历所有书籍
   - 实现文件清理逻辑

2. **实现 AppWebDav 的具体逻辑**
   - 添加 webdav_client 依赖
   - 实现上传/下载/同步逻辑

3. **实现 LocalBookUtils 的文件解析**
   - 添加 epub_parser、pdf 等依赖
   - 实现 TXT/EPUB/PDF/UMD 格式解析器

### **中期目标（1个月）**

4. **实现 main.dart 中的其他可选优化任务**
   - BookCover.init()
   - Backup.clearCache()
   - ReadBookConfig.clearBgAndCache()
   - 等等...

5. **完善平台特定功能**
   - ReaderProvider（或继续使用 HTTP API）
   - ShortCuts
   - web_tile_service

---

## 📚 相关文档

- [APPCOLORS_TODO_COMPLETION.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/APPCOLORS_TODO_COMPLETION.md) - AppColors 颜色资源对齐
- [CACHEDAO_CLEARDEADLINE_COMPLETION.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/CACHEDAO_CLEARDEADLINE_COMPLETION.md) - CacheDao.clearDeadline 实现
- [FINAL_TODO_STATUS_REPORT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/FINAL_TODO_STATUS_REPORT.md) - 最终 TODO 状态报告

---

**报告生成时间**：2026-04-23  
**维护者**：Lingma AI Assistant
