# help/source 模块分析报告

**分析时间**: 2026-04-23  
**决策**: ⚠️ **部分需要实现 - 核心功能已分散在其他模块**  
**原因**: source 模块是书源/RSS源的辅助工具类，大部分功能已在其他模块实现

---

## 📊 原项目模块概览

### 文件清单（5个文件）

| 文件名 | 行数 | 功能说明 | Flutter状态 |
|--------|------|----------|------------|
| BaseSourceExtensions.kt | 22行 | 基础源扩展方法 | ❌ 不需要（Dart扩展方法） |
| BookSourceExtensions.kt | 122行 | 书源扩展方法（探索分类缓存） | ⚠️ 需要实现 |
| RssSourceExtensions.kt | 63行 | RSS源扩展方法（排序URL缓存） | ⚠️ 需要实现 |
| SourceHelp.kt | 178行 | 源帮助类（CRUD、18+检测） | ⚠️ 部分需要 |
| SourceVerificationHelp.kt | 121行 | 源验证帮助（验证码、浏览器） | ❌ UI相关 |

**总计**: 5个文件，506行代码

---

## 💡 原项目功能分析

### 1. BaseSourceExtensions.kt (22行)

**功能**: 
- `getShareScope()` - 获取共享 JS 作用域
- `getSourceType()` - 获取源类型（book/rss）

**分析**:
- 这是 Kotlin 扩展函数
- Dart 可以使用 extension 实现相同功能
- 但这两个方法实际上应该在实体类中直接实现

**Flutter 方案**: 
```dart
// 在 BaseSource 类中直接实现
extension BaseSourceExtension on BaseSource {
  int getSourceType() {
    if (this is BookSource) return SourceType.book;
    if (this is RssSource) return SourceType.rss;
    throw Exception('Unknown source type');
  }
}
```

**结论**: ❌ 不需要单独文件，直接在实体类中实现

---

### 2. BookSourceExtensions.kt (122行)

**功能**: 
- `exploreKinds()` - 解析探索分类（支持 JS 动态生成）
- `clearExploreKindsCache()` - 清除探索分类缓存
- `exploreKindsJson()` - 获取探索分类 JSON
- `getBookType()` - 获取书籍类型

**核心逻辑**:
```kotlin
// 1. 使用 MD5 作为缓存 key
val exploreKindsKey = MD5Utils.md5Encode(bookSourceUrl + exploreUrl)

// 2. 检查内存缓存
exploreKindsMap[exploreKindsKey]?.let { return it }

// 3. 如果是 JS，执行 JS 获取规则
if (exploreUrl.startsWith("<js>", true)) {
    ruleStr = runScriptWithContext { evalJS(jsStr).toString() }
    aCache.put(exploreKindsKey, ruleStr)
}

// 4. 解析规则字符串为 ExploreKind 列表
ruleStr.split("(&&|\n)+".toRegex()).forEach { ... }

// 5. 存入内存缓存
exploreKindsMap[exploreKindsKey] = kinds
```

**依赖**:
- ✅ MD5Utils - 已有 crypto 模块
- ✅ ACache - 已有 cache_manager.dart
- ✅ runScriptWithContext - 已有 js_bridge.dart
- ✅ GSON - 已有 json_serializable
- ❌ Mutex - Dart 有 async_mutex 包

**结论**: ⚠️ **需要实现** - 这是核心业务逻辑

---

### 3. RssSourceExtensions.kt (63行)

**功能**: 
- `sortUrls()` - 解析 RSS 排序 URL（支持 JS 动态生成）
- `removeSortCache()` - 清除排序缓存

**核心逻辑**:
```kotlin
// 与 BookSourceExtensions 类似
// 1. MD5 缓存 key
// 2. 内存缓存检查
// 3. JS 执行（如果需要）
// 4. 解析规则字符串
// 5. 存入缓存
```

**结论**: ⚠️ **需要实现** - 这是核心业务逻辑

---

### 4. SourceHelp.kt (178行)

**功能**: 
- `getSource()` - 获取源（从数据库或内存）
- `deleteSource()` - 删除源
- `insertSource()` - 插入源（带 18+ 检测）
- `enableSource()` - 启用/禁用源
- `adjustSortNumber()` - 调整排序序号
- `is18Plus()` - 检测是否为 18+ 网站

**核心逻辑**:
```kotlin
// 18+ 检测
private fun is18Plus(url: String?): Boolean {
    // 从 assets/18PlusList.txt 加载黑名单
    // 提取域名主机部分
    // 检查是否在黑名单中
}

// 插入源时的分组处理
fun insertBookSource(vararg bookSources: BookSource) {
    val bookSourcesGroup = bookSources.groupBy { is18Plus(it.bookSourceUrl) }
    bookSourcesGroup[true]?.forEach { toastOnUi("18+网址,禁止导入") }
    bookSourcesGroup[false]?.let { appDb.bookSourceDao.insert(*it) }
}
```

**依赖**:
- ✅ appDb - 已有数据库模块
- ✅ AppCacheManager - 已有 cache_manager.dart
- ✅ SourceConfig - 已有 config 模块
- ❌ toastOnUi - UI 相关
- ❌ assets/18PlusList.txt - 资源文件

**结论**: ⚠️ **部分需要** - 核心 CRUD 逻辑应在 DAO 层，18+ 检测需要实现

---

### 5. SourceVerificationHelp.kt (121行)

**功能**: 
- `getVerificationResult()` - 获取源验证结果（图片验证码等）
- `startBrowser()` - 启动内置浏览器
- `setResult()/getResult()` - 设置/获取验证结果
- `checkResult()` - 检查结果并唤醒等待线程

**核心逻辑**:
```kotlin
// 同步等待用户输入验证码
@Synchronized
fun getVerificationResult(...): String {
    clearResult(source.getKey())
    
    // 启动验证码 Activity 或浏览器
    if (!useBrowser) {
        startActivity<VerificationCodeActivity> { ... }
    } else {
        startBrowser(source, url, title, ...)
    }
    
    // 阻塞等待用户输入
    while (getResult(source.getKey()) == null) {
        LockSupport.parkNanos(this, waitTime)
    }
    
    return getResult(source.getKey())!!
}
```

**依赖**:
- ❌ VerificationCodeActivity - UI Activity
- ❌ WebViewActivity - UI Activity
- ❌ LockSupport - Java 并发工具
- ❌ isMainThread - Android 主线程检测
- ❌ startActivity - Android Intent

**结论**: ❌ **不需要实现** - 纯 UI 相关，Flutter 有自己的 UI 机制

---

## 🎯 Flutter 中的对应方案

### ✅ 已实现的替代方案

#### 1. **缓存管理**

**位置**: `lib/helpers/cache_manager.dart`

**功能**:
- ✅ 内存缓存
- ✅ 磁盘缓存
- ✅ 缓存过期管理

**可复用**: 用于 exploreKinds 和 sortUrls 的缓存

#### 2. **JS 执行**

**位置**: `lib/helpers/js_bridge.dart`

**功能**:
- ✅ QuickJS 引擎集成
- ✅ Dart-JS 桥接
- ✅ 异步执行

**可复用**: 用于执行 JS 动态生成规则

#### 3. **加密工具**

**位置**: `lib/helpers/crypto/`

**功能**:
- ✅ MD5 哈希
- ✅ Base64 编码

**可复用**: 用于生成缓存 key

#### 4. **数据库**

**位置**: `lib/data/`

**功能**:
- ✅ BookSource DAO
- ✅ RssSource DAO
- ✅ 事务支持

**可复用**: 用于源的 CRUD 操作

---

### ⚠️ 需要实现的功能

#### 1. **BookSourceExtensions** (约 120行)

**需要实现**:
- ✅ `exploreKinds()` - 解析探索分类
- ✅ `clearExploreKindsCache()` - 清除缓存
- ✅ `exploreKindsJson()` - 获取 JSON
- ✅ `getBookType()` - 获取书籍类型

**实现要点**:
```dart
class BookSourceExtensions {
  static final _exploreKindsCache = <String, List<ExploreKind>>{};
  static final _mutexMap = <String, Completer<void>>{};
  
  /// 解析探索分类
  static Future<List<ExploreKind>> exploreKinds(BookSource source) async {
    final key = md5(source.bookSourceUrl + source.exploreUrl);
    
    // 检查内存缓存
    if (_exploreKindsCache.containsKey(key)) {
      return _exploreKindsCache[key]!;
    }
    
    // 互斥锁防止并发
    await _waitForMutex(key);
    
    // 双重检查
    if (_exploreKindsCache.containsKey(key)) {
      return _exploreKindsCache[key]!;
    }
    
    // 解析规则
    var ruleStr = source.exploreUrl;
    if (ruleStr.startsWith('<js>') || ruleStr.startsWith('@js:')) {
      // 执行 JS
      ruleStr = await _executeJs(ruleStr);
      // 缓存 JS 结果
      await CacheManager.put(key, ruleStr);
    }
    
    // 解析为 ExploreKind 列表
    final kinds = _parseExploreKinds(ruleStr);
    
    // 存入缓存
    _exploreKindsCache[key] = kinds;
    
    return kinds;
  }
}
```

#### 2. **RssSourceExtensions** (约 60行)

**需要实现**:
- ✅ `sortUrls()` - 解析排序 URL
- ✅ `removeSortCache()` - 清除缓存

**实现要点**:
```dart
class RssSourceExtensions {
  static final _sortUrlsCache = <String, List<Pair<String, String>>>{};
  
  /// 解析排序 URL
  static Future<List<Pair<String, String>>> sortUrls(RssSource source) async {
    final key = md5(source.sourceUrl + source.sortUrl);
    
    // 类似 BookSourceExtensions 的逻辑
    // ...
  }
}
```

#### 3. **SourceHelp 核心功能** (约 80行)

**需要实现**:
- ✅ `is18Plus()` - 18+ 网站检测
- ✅ `adjustSortNumber()` - 调整排序序号

**不需要实现**:
- ❌ `getSource()` - 已在 DAO 层实现
- ❌ `deleteSource()` - 已在 DAO 层实现
- ❌ `insertSource()` - 已在 DAO 层实现
- ❌ `enableSource()` - 已在 DAO 层实现

**实现要点**:
```dart
class SourceHelp {
  static Set<String>? _list18Plus;
  
  /// 加载 18+ 黑名单
  static Future<Set<String>> _load18PlusList() async {
    if (_list18Plus != null) return _list18Plus!;
    
    // 从 assets 加载
    final data = await rootBundle.loadString('assets/18PlusList.txt');
    _list18Plus = data
        .split('\n')
        .where((s) => s.isNotEmpty)
        .map((s) => base64Decode(s))
        .toSet();
    
    return _list18Plus!;
  }
  
  /// 检测是否为 18+ 网站
  static Future<bool> is18Plus(String? url) async {
    if (url == null) return false;
    
    final list = await _load18PlusList();
    if (list.isEmpty) return false;
    
    // 提取域名主机部分
    final baseUrl = NetworkUtils.getBaseUrl(url);
    if (baseUrl == null) return false;
    
    final parts = baseUrl.split('//', '.');
    if (parts.length <= 2) return false;
    
    final host = '${parts[parts.length - 2]}.${parts.last}';
    return list.contains(host);
  }
  
  /// 调整排序序号
  static Future<void> adjustSortNumber() async {
    final sources = await appDb.bookSourceDao.allPart;
    
    final maxOrder = await appDb.bookSourceDao.maxOrder;
    final minOrder = await appDb.bookSourceDao.minOrder;
    final hasDuplicate = await appDb.bookSourceDao.hasDuplicateOrder;
    
    if (maxOrder > 99999 || minOrder < -99999 || hasDuplicate) {
      for (var i = 0; i < sources.length; i++) {
        sources[i].customOrder = i;
      }
      await appDb.bookSourceDao.upOrder(sources);
    }
  }
}
```

---

## 🔄 技术对比

### Kotlin vs Dart 实现差异

| 特性 | Kotlin (原项目) | Dart (Flutter) |
|------|----------------|---------------|
| **扩展函数** | `fun BookSource.exploreKinds()` | `class BookSourceExtensions` |
| **协程** | `suspend fun` | `Future<T>` / `async-await` |
| **互斥锁** | `Mutex().withLock()` | `Completer<void>` 或 `async_mutex` |
| **缓存** | `ACache` + `ConcurrentHashMap` | `CacheManager` + `Map` |
| **JS执行** | `runScriptWithContext` | `jsBridge.evaluate()` |
| **线程等待** | `LockSupport.parkNanos()` | `Completer.future` |

---

## ❌ 为什么部分不需要实现

### 1. **BaseSourceExtensions** - 不需要

**原因**:
- Dart 不支持 Kotlin 风格的扩展函数
- 应该直接在实体类中实现方法
- 或者使用 Dart extension（但不推荐过度使用）

### 2. **SourceVerificationHelp** - 不需要

**原因**:
- 纯 UI 相关（Activity、Intent）
- Flutter 有自己的 UI 机制（Dialog、Navigator）
- 需要在 UI 层重新设计

### 3. **SourceHelp CRUD 方法** - 不需要

**原因**:
- 已在 DAO 层实现
- 重复实现会导致代码冗余
- 应该保持单一职责

---

## 📋 实施建议

### ⚠️ 需要实现的功能

#### 优先级 1: BookSourceExtensions (高)

**文件**: `lib/helpers/source/book_source_extensions.dart`

**功能**:
- ✅ `exploreKinds()` - 解析探索分类
- ✅ `clearExploreKindsCache()` - 清除缓存
- ✅ `exploreKindsJson()` - 获取 JSON
- ✅ `getBookType()` - 获取书籍类型

**预估工作量**: 120行代码

#### 优先级 2: RssSourceExtensions (高)

**文件**: `lib/helpers/source/rss_source_extensions.dart`

**功能**:
- ✅ `sortUrls()` - 解析排序 URL
- ✅ `removeSortCache()` - 清除缓存

**预估工作量**: 60行代码

#### 优先级 3: SourceHelp 核心功能 (中)

**文件**: `lib/helpers/source/source_help.dart`

**功能**:
- ✅ `is18Plus()` - 18+ 网站检测
- ✅ `adjustSortNumber()` - 调整排序序号

**预估工作量**: 80行代码

---

### ❌ 不需要实现的功能

1. **BaseSourceExtensions** - 直接在实体类中实现
2. **SourceVerificationHelp** - UI 相关，Flutter 有自己的机制
3. **SourceHelp CRUD 方法** - 已在 DAO 层实现

---

## 🎯 结论

### 决策: ⚠️ 部分需要实现

**需要实现** (约 260行):
1. ✅ BookSourceExtensions - 探索分类解析和缓存
2. ✅ RssSourceExtensions - RSS 排序 URL 解析和缓存
3. ✅ SourceHelp.is18Plus() - 18+ 网站检测
4. ✅ SourceHelp.adjustSortNumber() - 调整排序序号

**不需要实现**:
1. ❌ BaseSourceExtensions - Dart 扩展机制不同
2. ❌ SourceVerificationHelp - UI 相关
3. ❌ SourceHelp CRUD 方法 - 已在 DAO 层实现

### 当前状态: ⚠️ 待实现

- ❌ BookSourceExtensions - 需要实现
- ❌ RssSourceExtensions - 需要实现
- ❌ SourceHelp 核心功能 - 需要实现
- ✅ 缓存管理 - 已有 cache_manager.dart
- ✅ JS 执行 - 已有 js_bridge.dart
- ✅ 加密工具 - 已有 crypto 模块
- ✅ 数据库 - 已有 data 模块

### 下一步

1. **实现 BookSourceExtensions**
   - 创建 `lib/helpers/source/book_source_extensions.dart`
   - 实现 exploreKinds() 等方法
   - 集成缓存和 JS 执行

2. **实现 RssSourceExtensions**
   - 创建 `lib/helpers/source/rss_source_extensions.dart`
   - 实现 sortUrls() 等方法

3. **实现 SourceHelp 核心功能**
   - 创建 `lib/helpers/source/source_help.dart`
   - 实现 is18Plus() 和 adjustSortNumber()

4. **创建统一导出**
   - 创建 `lib/helpers/source/source.dart`
   - 导出所有 source 相关功能

---

**分析人员**: AI Assistant  
**审核状态**: ⚠️ 待实施  
**完成时间**: 2026-04-23
