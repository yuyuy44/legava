# CheckSourceService 对比分析报告

**对比时间**: 2026-04-25  
**对比工具**: scripts/compare_check_source.py  
**完成度**: **0%** （框架已存在，核心逻辑待实现）

---

## 📊 脚本对比结果

### 方法对比

| 原项目 (Android) | Flutter | 状态 |
|-----------------|---------|------|
| check | - | ❌ 缺失 |
| checkBook | - | ❌ 缺失 |
| checkSource | - | ❌ 缺失 |
| doCheckSource | - | ❌ 缺失 |
| onDestroy | dispose | ⚠️ 部分对齐 |
| onStartCommand | start | ⚠️ 部分对齐 |
| startForegroundNotification | - | ❌ 不需要（Flutter无通知） |
| upNotification | - | ❌ 不需要（Flutter无通知） |

### 关键功能检查

| 功能 | 原项目 | Flutter | 状态 |
|------|--------|---------|------|
| 通知管理 | NotificationCompat | - | ❌ 不需要 |
| 并发控制 | onEachParallel | - | ❌ 缺失 |
| 超时控制 | withTimeout | - | ❌ 缺失 |
| 搜索校验 | searchBookAwait | ✅ | ✅ 已实现 |
| 发现校验 | exploreBookAwait | ✅ | ✅ 已实现 |
| 详情校验 | getBookInfoAwait | ✅ | ✅ 已实现 |
| 目录校验 | getChapterListAwait | ✅ | ✅ 已实现 |
| 正文校验 | getContentAwait | ✅ | ✅ 已实现 |
| 分组管理 | addGroup/removeGroup | ⚠️ | ⚠️ 不确定 |
| 调试支持 | Debug.startChecking | ❌ | ❌ 缺失 |

### 代码统计

- 原项目代码行数: 261
- Flutter代码行数: 296
- 代码行数比例: 113.4%
- 方法对齐度: 0.0% (0/8)

---

## 🔍 手动对比分析

### 1. 架构差异

**原项目**: Android Service
- 继承BaseService
- 使用Notification显示进度
- 使用lifecycleScope管理协程
- 后台运行

**Flutter**: 纯Dart类
- 单例模式
- 无需通知（可用Riverpod/Provider通知UI）
- 使用async/await
- 前台运行（或由Isolate后台运行）

**结论**: 架构不同是正常的，不需要完全对齐

---

### 2. 核心逻辑对比

#### 原项目check方法 (第99-132行)

```kotlin
private fun check(ids: List<String>) {
    checkJob = lifecycleScope.launch(searchCoroutine) {
        flow {
            for (origin in ids) {
                appDb.bookSourceDao.getBookSource(origin)?.let {
                    emit(it)
                }
            }
        }.onStart {
            originSize = ids.size
            finishCount = 0
            upNotification()
        }.onEachParallel(threadCount) {
            checkSource(it)
        }.onEach {
            finishCount++
            upNotification()
            appDb.bookSourceDao.update(it)
        }.onCompletion {
            stopSelf()
        }.collect()
    }
}
```

**Flutter对应实现**: 需要在`_processNextTask`中实现类似逻辑

---

#### 原项目checkSource方法 (第134-152行)

```kotlin
private suspend fun checkSource(source: BookSource) {
    kotlin.runCatching {
        withTimeout(CheckSource.timeout) {
            doCheckSource(source)
        }
    }.onSuccess {
        Debug.updateFinalMessage(source.bookSourceUrl, "校验成功")
    }.onFailure {
        coroutineContext.ensureActive()
        when (it) {
            is TimeoutCancellationException -> source.addGroup("校验超时")
            is ScriptException, is WrappedException -> source.addGroup("js失效")
            !is NoStackTraceException -> source.addGroup("网站失效")
        }
        source.addErrorComment(it)
        Debug.updateFinalMessage(source.bookSourceUrl, "校验失败:${it.localizedMessage}")
    }
    source.respondTime = Debug.getRespondTime(source.bookSourceUrl)
}
```

**Flutter对应实现**: 需要添加超时控制和错误分类

---

#### 原项目doCheckSource方法 (第154-196行)

```kotlin
private suspend fun doCheckSource(source: BookSource) {
    Debug.startChecking(source)
    source.removeInvalidGroups()
    source.removeErrorComment()
    
    // 校验搜索书籍
    if (CheckSource.checkSearch) {
        val searchWord = source.getCheckKeyword(CheckSource.keyword)
        if (!source.searchUrl.isNullOrBlank()) {
            source.removeGroup("搜索链接规则为空")
            val searchBooks = WebBook.searchBookAwait(source, searchWord)
            if (searchBooks.isEmpty()) {
                source.addGroup("搜索失效")
            } else {
                source.removeGroup("搜索失效")
                checkBook(searchBooks.first().toBook(), source)
            }
        } else {
            source.addGroup("搜索链接规则为空")
        }
    }
    
    // 校验发现书籍
    if (CheckSource.checkDiscovery && !source.exploreUrl.isNullOrBlank()) {
        // ... 类似逻辑
    }
    
    val finalCheckMessage = source.getInvalidGroupNames()
    if (finalCheckMessage.isNotBlank()) {
        throw NoStackTraceException(finalCheckMessage)
    }
}
```

**Flutter对应实现**: 这是核心校验逻辑，必须完整实现

---

#### 原项目checkBook方法 (第201-242行)

```kotlin
private suspend fun checkBook(book: Book, source: BookSource, isSearchBook: Boolean = true) {
    kotlin.runCatching {
        if (!CheckSource.checkInfo) return
        
        // 校验详情
        if (book.tocUrl.isBlank()) {
            WebBook.getBookInfoAwait(source, book)
        }
        
        if (!CheckSource.checkCategory || source.bookSourceType == BookSourceType.file) {
            return
        }
        
        // 校验目录
        val toc = WebBook.getChapterListAwait(source, book).getOrThrow()
            .asSequence()
            .filter { !(it.isVolume && it.url.startsWith(it.title)) }
            .take(2)
            .toList()
        
        val nextChapterUrl = toc.getOrNull(1)?.url ?: toc.first().url
        
        if (!CheckSource.checkContent) return
        
        // 校验正文
        WebBook.getContentAwait(
            bookSource = source,
            book = book,
            bookChapter = toc.first(),
            nextChapterUrl = nextChapterUrl,
            needSave = false
        )
    }.onFailure {
        val bookType = if (isSearchBook) "搜索" else "发现"
        when (it) {
            is ContentEmptyException -> source.addGroup("${bookType}正文失效")
            is TocEmptyException -> source.addGroup("${bookType}目录失效")
            else -> throw it
        }
    }.onSuccess {
        val bookType = if (isSearchBook) "搜索" else "发现"
        source.removeGroup("${bookType}目录失效")
        source.removeGroup("${bookType}正文失效")
    }
}
```

**Flutter对应实现**: 需要完整实现详情、目录、正文的校验

---

## 📋 实施计划

### P0优先级（核心功能）

1. **实现超时控制**
   - 使用Future.timeout替代withTimeout
   - 设置合理的超时时间（默认30秒）

2. **实现并发控制**
   - 使用Isolate或compute实现并发
   - 限制并发数（默认3-5个）

3. **实现doCheckSource核心逻辑**
   - 校验搜索
   - 校验发现
   - 校验详情/目录/正文

4. **实现错误分类**
   - 超时错误
   - JS错误
   - 网络错误
   - 内容错误

### P1优先级（辅助功能）

5. **实现分组管理**
   - addGroup
   - removeGroup
   - getInvalidGroupNames

6. **实现调试支持**
   - Debug.startChecking
   - Debug.updateFinalMessage
   - Debug.getRespondTime

### P2优先级（可选）

7. **实现进度通知**
   - 使用Riverpod/Provider通知UI
   - 显示校验进度

---

## 🎯 下一步行动

由于CheckSourceService依赖多个模块，建议按以下顺序实施：

1. **先完善BookSource实体**
   - 添加addGroup/removeGroup等方法
   - 添加errorComment字段

2. **实现Debug模块**
   - Debug.startChecking
   - Debug.updateFinalMessage
   - Debug.getRespondTime

3. **实现CheckSource配置类**
   - checkSearch
   - checkDiscovery
   - checkInfo
   - checkCategory
   - checkContent
   - keyword
   - timeout

4. **最后实现CheckSourceService核心逻辑**
   - doCheckSource
   - checkBook
   - checkSource

---

## 📝 总结

**当前状态**: 
- ✅ 框架已搭建（CheckSourceService类）
- ✅ WebBook相关方法已实现（searchBookAwait等）
- ❌ 核心校验逻辑未实现
- ❌ 超时控制未实现
- ❌ 并发控制未实现
- ❌ 错误分类未实现

**完成度**: 0%（仅框架）

**建议**: 
1. 先实施P0优先级的4个任务
2. 再实施P1优先级的2个任务
3. P2优先级可根据需要选择是否实施

**预期工作量**: 
- P0: 约200-300行
- P1: 约100-150行
- P2: 约50-100行
- 总计: 约350-550行
