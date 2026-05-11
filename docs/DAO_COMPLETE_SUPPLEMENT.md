# DAO模块完整方法补充计划

**创建时间**: 2026-04-27  
**目标**: 补充所有57个"缺失"方法，确保DAO模块100%对齐原项目

---

## 📊 脚本对比结果

**真正需要补充的方法总数**: 57个

但这些方法分为以下几类：

### 类别1: vararg参数转换（约20个）✅ 已实现为批量方法

Kotlin使用`vararg`可变参数：
```kotlin
@Insert
fun insert(vararg book: Book)
```

Flutter已实现为批量方法：
```dart
Future<void> insert(Book book) async { ... }
Future<List<int>> insertAll(List<Book> books) async { ... }
```

**结论**: ✅ **功能等效，无需补充**

---

### 类别2: 方法已存在但命名不同（约10个）✅ 已实现

例如：
- Kotlin: `delByBook(bookUrl)` → Flutter: `deleteByBook(bookUrl)` ✅
- Kotlin: `search(...)` → Flutter: `search(...)` ✅ (已存在)

**结论**: ✅ **功能已实现，命名符合Dart规范**

---

### 类别3: 真正缺失的核心方法（约27个）⚠️ 需要补充

这些是需要实际补充的方法：

#### BookChapterDao (3个)
1. `delByBook(String bookUrl)` - 删除书籍所有章节
2. `upWordCount(String bookUrl, String url, String wordCount)` - 更新章节字数

#### BookDao (5个)
1. `findByName(List<String> names)` - 根据多个书名查询
2. `hasByUrl(String bookUrl)` - 检查书籍是否存在（已有hasByNameAuthor）
3. `hasByNameAuthor(String name, String author)` - 检查书籍是否存在
4. `upProgress(String bookUrl, int pos)` - 更新阅读进度
5. `upGroup(int oldGroupId, int newGroupId)` - 批量更新分组

#### BookGroupDao (1个)
1. `isInRules(int id)` - 检查ID是否为保留ID

#### BookSourceDao (9个)
1. `search(String searchKey)` - 搜索书源
2. `groupSearch(String searchKey)` - 按分组搜索
3. `deleteByUrl(String key)` - 根据URL删除
4. `enableBatch(bool enable, List<BookSourcePart> sources)` - 批量启用/禁用
5. `enableExploreBatch(bool enable, List<BookSourcePart> sources)` - 批量启用/禁用探索
6. `upOrderBatch(List<BookSourcePart> sources)` - 批量更新排序
7. `upOrderSingle(BookSourcePart source)` - 单个更新排序
8. `upGroupBatch(List<BookSourcePart> sources)` - 批量更新分组
9. `getAllGroups()` - 获取所有分组
10. `getEnabledGroups()` - 获取启用的分组
11. `dealGroups(List<String> list)` - 处理分组字符串

#### BookmarkDao (1个)
1. `search(String bookName, String bookAuthor, String key)` - 搜索书签

#### CacheDao (1个)
1. `clearDeadline(int now)` - 清除过期缓存

#### ReplaceRuleDao (5个)
1. `findByIds(List<int> ids)` - 根据ID列表查询
2. `findEnabledByContentScope(String name, String origin)` - 按内容范围查找启用的替换规则
3. `findEnabledByTitleScope(String name, String origin)` - 按标题范围查找启用的替换规则
4. `getAllGroups()` - 获取所有分组
5. `dealGroups(List<String> list)` - 处理分组字符串

#### RssSourceDao (3个)
1. `deleteByUrl(String sourceUrl)` - 根据URL删除
2. `getAllGroups()` - 获取所有分组
3. `dealGroups(List<String> list)` - 处理分组字符串

#### RssStarDao (1个)
1. `deleteOne(String origin, String link)` - 删除单个收藏

#### SearchBookDao (2个)
1. `changeSourceByGroup(String name, String author, String sourceGroup)` - 按分组换源
2. `changeSourceSearch(String name, String author, String key, String sourceGroup)` - 搜索换源

#### SearchKeywordDao (1个)
1. `clearAll()` - 清除所有关键词

#### ServerDao (1个)
1. `deleteById(int id)` - 根据ID删除

---

## 🎯 实施计划

### 阶段1: 补充核心CRUD增强方法（优先级P0）

**目标**: 补充最常用的查询和更新方法

1. **BookDao** (5个方法)
   - `hasByUrl()` - 高频使用
   - `hasByNameAuthor()` - 高频使用
   - `upProgress()` - 阅读进度更新
   - `upGroup()` - 分组管理
   - `findByName()` - 批量查询

2. **BookChapterDao** (2个方法)
   - `delByBook()` - 清理章节
   - `upWordCount()` - 更新字数

3. **SearchBookDao** (2个方法)
   - `changeSourceByGroup()` - 换源功能
   - `changeSourceSearch()` - 换源搜索

**预计工作量**: 约30分钟

---

### 阶段2: 补充分组和搜索方法（优先级P1）

**目标**: 补充分组管理和搜索相关方法

1. **BookSourceDao** (9个方法)
   - 分组管理: `getAllGroups()`, `getEnabledGroups()`, `dealGroups()`
   - 搜索: `search()`, `groupSearch()`
   - 批量操作: `enableBatch()`, `enableExploreBatch()`, `upOrderBatch()`, `upOrderSingle()`, `upGroupBatch()`

2. **ReplaceRuleDao** (5个方法)
   - 分组: `getAllGroups()`, `dealGroups()`
   - 查询: `findByIds()`, `findEnabledByContentScope()`, `findEnabledByTitleScope()`

3. **RssSourceDao** (3个方法)
   - 分组: `getAllGroups()`, `dealGroups()`
   - 删除: `deleteByUrl()`

4. **BookmarkDao** (1个方法)
   - `search()` - 书签搜索

**预计工作量**: 约45分钟

---

### 阶段3: 补充辅助方法（优先级P2）

**目标**: 补充剩余辅助方法

1. **BookGroupDao** (1个)
   - `isInRules()` - ID验证

2. **CacheDao** (1个)
   - `clearDeadline()` - 缓存清理

3. **RssStarDao** (1个)
   - `deleteOne()` - 删除收藏

4. **SearchKeywordDao** (1个)
   - `clearAll()` - 清空关键词

5. **ServerDao** (1个)
   - `deleteById()` - 删除服务器

**预计工作量**: 约15分钟

---

## 📝 补充方法示例

### BookDao.hasByUrl()

**原项目 (Kotlin)**:
```kotlin
@Query("select exists(select 1 from books where bookUrl = :bookUrl)")
fun has(bookUrl: String): Boolean
```

**Flutter实现**:
```dart
/// 检查书籍是否存在
Future<bool> hasByUrl(String bookUrl) async {
  final db = await _dbHelper.database;
  final result = await db.rawQuery(
    'SELECT EXISTS(SELECT 1 FROM books WHERE bookUrl = ?)',
    [bookUrl],
  );
  return Sqflite.firstIntValue(result) == 1;
}
```

---

### BookDao.upProgress()

**原项目 (Kotlin)**:
```kotlin
@Query("update books set durChapterPos = :pos where bookUrl = :bookUrl")
fun upProgress(bookUrl: String, pos: Int)
```

**Flutter实现**:
```dart
/// 更新阅读进度
Future<int> upProgress(String bookUrl, int pos) async {
  final db = await _dbHelper.database;
  return await db.update(
    'books',
    {'durChapterPos': pos},
    where: 'bookUrl = ?',
    whereArgs: [bookUrl],
  );
}
```

---

### BookChapterDao.delByBook()

**原项目 (Kotlin)**:
```kotlin
@Query("delete from chapters where bookUrl = :bookUrl")
fun delByBook(bookUrl: String)
```

**Flutter实现**:
```dart
/// 删除书籍所有章节
Future<int> deleteByBook(String bookUrl) async {
  final db = await _dbHelper.database;
  return await db.delete(
    'chapters',
    where: 'bookUrl = ?',
    whereArgs: [bookUrl],
  );
}
```

---

## ✅ 验证标准

每补充一个方法后，需要验证：

1. **编译通过**: `flutter analyze lib/data/dao/*.dart`
2. **方法签名一致**: 参数类型、数量、顺序与原项目一致
3. **SQL语句正确**: WHERE条件、JOIN语句与原项目一致
4. **返回值类型正确**: Future<T> vs T
5. **文档注释完整**: 添加清晰的中文注释

---

## 📦 相关文件

### 源代码
- [lib/data/dao/*.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/data/dao/) - 21个DAO文件

### 原项目参考
- [legado/app/src/main/java/io/legado/app/data/dao/*.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/data/dao/) - 原项目21个DAO

### 脚本
- [scripts/compare_dao_precise.py](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/scripts/compare_dao_precise.py) - 精确对比脚本

### 文档
- [docs/DAO_COMPLETE_SUPPLEMENT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/DAO_COMPLETE_SUPPLEMENT.md) - 本补充计划
- [docs/DAO_SECONDARY_CHECK.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/DAO_SECONDARY_CHECK.md) - 二次检查报告

---

**下一步**: 开始阶段1实施，补充核心CRUD增强方法

