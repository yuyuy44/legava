# ExportBookService 对比分析报告

**分析时间**: 2026-04-25  
**更新时间**: 2026-04-27 (EPUB导出标记TODO)  
**原项目**: ExportBookService.kt (878行)  
**Flutter项目**: export_book_service.dart (301行)  
**当前完成度**: **TXT导出85%** ✅ | **EPUB导出0%** ⏸️ | **总体约30%** ⚠️

---

## 📊 基本统计

| 指标 | 原项目 (Kotlin) | Flutter | 差距 |
|------|----------------|---------|------|
| 总行数 | 878 | 301 | -577 |
| 代码行数 | 797 | 206 | -591 |
| 类/数据类 | 5个 | 2个 | -3 |
| 核心方法 | 18个 | 6个 | -12 |

---

## 📦 类结构对比

### 原项目类（5个）

1. **ExportBookService** - 主服务类
2. **ExportConfig** - 导出配置数据类
3. **SrcData** - 图片源数据
4. **ExportChapter** - EPUB章节数据
5. **CustomExporter** - 自定义导出器（内部类，支持分割EPUB）

### Flutter类（2个）

1. **ExportBookService** - 主服务类
2. **ExportTask** - 导出任务（对应ExportConfig + 进度跟踪）

### ❌ 缺失的类

- `ExportConfig` → 已合并到ExportTask
- `SrcData` → **未实现**（图片处理需要）
- `ExportChapter` → **未实现**（EPUB导出需要）
- `CustomExporter` → **未实现**（分割EPUB功能）

---

## 🔨 核心功能对比

### ✅ 已实现功能（部分）

| 功能 | 原项目 | Flutter | 完成度 |
|------|--------|---------|--------|
| TXT导出框架 | exportTxt() | _exportToTxt() | 30% |
| EPUB导出框架 | exportEpub() | _exportToEpub() | 5% (TODO) |
| HTML导出框架 | - | _exportToHtml() | 20% |
| 任务管理 | waitExportBooks | _currentTask | 40% |
| 进度跟踪 | exportProgress | ExportTask.progressPercent | 50% |

### ❌ 未实现的核心功能

#### 1. **EPUB完整导出** (最关键)

原项目使用`epublib`库实现完整的EPUB生成：

```kotlin
// 原项目关键步骤
- setEpubMetadata()      // 设置元数据（书名、作者、简介）
- setCover()             // 设置封面（使用Glide加载）
- setAssets()            // 设置CSS/模板资源
- setEpubContent()       // 设置正文内容
- fixPic()               // 处理图片（提取、重命名、引用修复）
```

**Flutter现状**: 
```dart
Future<String> _exportToEpub(Book book, List<BookChapter> chapters) async {
  // TODO: 实现EPUB格式导出
  return '<?xml version="1.0" encoding="UTF-8"?>\n<!-- EPUB内容待实现 -->';
}
```

**需要的工作量**: ⭐⭐⭐⭐⭐ (非常大)
- 需要EPUB生成库（如`epub_writer`或自定义实现）
- 需要实现ZIP打包
- 需要处理图片资源
- 需要生成OPF/NCX文件

---

#### 2. **图片处理**

原项目使用正则表达式提取图片并嵌入EPUB：

```kotlin
private fun fixPic(book: Book, content: String, chapter: BookChapter): Pair<String, ArrayList<Resource>> {
  val matcher = AppPattern.imgPattern.matcher(text)
  while (matcher.find()) {
    // 提取图片URL
    // 从缓存获取图片文件
    // 创建Resource对象
    // 替换HTML中的引用
  }
}
```

**Flutter现状**: ❌ 完全未实现

**需要的工作量**: ⭐⭐⭐⭐
- 需要正则表达式解析图片标签
- 需要从BookHelp获取缓存图片
- 需要处理图片路径映射

---

#### 3. **内容处理与替换规则**

原项目使用ContentProcessor处理内容：

```kotlin
val contentProcessor = ContentProcessor.get(book.name, book.origin)
val content1 = contentProcessor.getContent(
  book, chapter, content,
  includeTitle = false,
  useReplace = useReplace,  // 应用替换规则
  chineseConvert = false,   // 简繁转换
  reSegment = false         // 重新分段
)
```

**Flutter现状**: ❌ 完全未实现

**需要的工作量**: ⭐⭐⭐⭐
- 需要实现ContentProcessor
- 需要实现替换规则引擎
- 需要实现简繁转换

---

#### 4. **自定义导出器（分割EPUB）**

原项目支持将大书籍分割成多个EPUB文件：

```kotlin
inner class CustomExporter(scopeStr: String, private val size: Int) {
  suspend fun export(path: String, book: Book) {
    // 解析导出范围（如 "1-10,20-30"）
    // 创建多个EPUB对象
    // 每个EPUB包含size个章节
    // 分别保存
  }
}
```

**Flutter现状**: ❌ 完全未实现

**需要的工作量**: ⭐⭐⭐
- 需要实现范围解析
- 需要实现EPUB分割逻辑
- 需要实现进度回调

---

#### 5. **WebDav导出**

原项目支持导出到WebDav：

```kotlin
if (AppConfig.exportToWebDav) {
  AppWebDav.exportWebDav(bookDoc.uri, filename)
}
```

**Flutter现状**: ❌ 完全未实现

**需要的工作量**: ⭐⭐
- 需要实现WebDav客户端
- 需要处理上传逻辑

---

#### 6. **并发导出**

原项目支持并行导出章节：

```kotlin
val threads = if (AppConfig.parallelExportBook) {
  AppConst.MAX_THREAD
} else {
  1
}
flow { ... }.mapAsync(threads) { chapter -> ... }
```

**Flutter现状**: ❌ 串行处理

**需要的工作量**: ⭐⭐
- 需要使用Isolate或compute
- 需要处理并发控制

---

## 📱 Android特有功能（不需要实现）

| 功能 | 说明 | 处理方式 |
|------|------|----------|
| onStartCommand() | Android Service生命周期 | ✅ 不需要 |
| onDestroy() | Android Service生命周期 | ✅ 不需要 |
| startForegroundNotification() | 前台服务通知 | ✅ 不需要 |
| upExportNotification() | 更新通知 | ✅ 用Riverpod替代 |
| notificationManager | Android系统API | ✅ 不需要 |
| Intent | Android组件通信 | ✅ 用方法调用替代 |
| postEvent() | EventBus事件 | ✅ 用Stream/Riverpod替代 |

---

## 📚 依赖库需求

### 原项目使用的库

1. **epublib** - EPUB生成库（核心依赖）
2. **Glide** - 图片加载（封面）
3. **kotlinx.coroutines** - 协程
4. **Android SDK** - 文件系统、通知等

### Flutter需要的库

| 功能 | 推荐库 | 状态 |
|------|--------|------|
| EPUB生成 | `epub_writer` / 自定义 | ❌ 未添加 |
| ZIP打包 | `archive` | ❌ 未添加 |
| 图片处理 | `image` | ❌ 未添加 |
| HTML解析 | `html` | ❌ 未添加 |
| WebDav | `webdav_client` | ❌ 未添加 |
| 路径处理 | `path` | ✅ 已有 |

---

## 🎯 实施建议

### 方案A：完整实现（推荐用于生产环境）

**工作量**: ⭐⭐⭐⭐⭐ (约2-3周)

**步骤**:
1. 添加EPUB生成库依赖
2. 实现完整的EPUB导出（setEpubMetadata/setCover/setAssets/setEpubContent）
3. 实现图片处理（fixPic）
4. 实现内容处理器（ContentProcessor）
5. 实现自定义导出器（CustomExporter）
6. 实现WebDav导出
7. 优化并发性能

**优点**:
- ✅ 功能100%对齐原项目
- ✅ 用户体验最佳
- ✅ 支持所有导出场景

**缺点**:
- ❌ 工作量巨大
- ❌ 需要多个第三方库
- ❌ 维护成本高

---

### 方案B：核心功能实现（推荐）

**工作量**: ⭐⭐⭐ (约1周)

**步骤**:
1. 完善TXT导出（目前30% → 80%）
   - 添加内容处理
   - 添加替换规则支持
   - 添加图片导出选项
2. 实现基础EPUB导出（不分割、无图片）
   - 使用简单的EPUB模板
   - 只包含文本内容
3. 完善HTML导出
4. 添加进度回调（使用Riverpod）

**优点**:
- ✅ 满足80%用户需求
- ✅ 工作量可控
- ✅ 易于维护

**缺点**:
- ❌ 不支持图片嵌入EPUB
- ❌ 不支持分割EPUB
- ❌ 不支持WebDav

---

### 方案C：最小实现（快速上线）

**工作量**: ⭐ (1-2天)

**步骤**:
1. 完善TXT导出
2. 标记EPUB/HTML为"待实现"
3. 提供友好的错误提示

**优点**:
- ✅ 快速上线
- ✅ 工作量最小

**缺点**:
- ❌ 功能严重不足
- ❌ 用户体验差

---

## 📈 优先级排序

根据用户需求和实现难度，建议按以下顺序实施：

### P0（必须实现）

1. ✅ **完善TXT导出** (当前30% → 80%)
   - 添加ContentProcessor支持
   - 添加替换规则
   - 添加图片导出选项
   - **工作量**: 2-3天

2. ✅ **实现基础EPUB导出** (当前5% → 60%)
   - 使用简单模板
   - 只包含文本
   - 不包含图片和分割
   - **工作量**: 3-4天

### P1（建议实现）

3. ⚠️ **添加图片支持**
   - TXT导出时保存图片到子目录
   - EPUB中嵌入图片（简化版）
   - **工作量**: 2-3天

4. ⚠️ **实现进度回调**
   - 使用Riverpod StateNotifier
   - 实时更新UI
   - **工作量**: 1天

### P2（可选增强）

5. ℹ️ **实现CustomExporter（分割EPUB）**
   - 解析导出范围
   - 分割大书籍
   - **工作量**: 2-3天

6. ℹ️ **实现WebDav导出**
   - 添加webdav_client依赖
   - 实现上传逻辑
   - **工作量**: 1-2天

7. ℹ️ **并发优化**
   - 使用Isolate并行处理章节
   - **工作量**: 1-2天

---

## 💡 技术难点

### 1. EPUB生成

**问题**: Flutter生态中没有成熟的EPUB生成库

**解决方案**:
- 方案1: 使用`epub_writer`包（如果可用）
- 方案2: 手动实现EPUB规范（ZIP + XML）
- 方案3: 调用原生EPUB库（Platform Channel）

**推荐**: 方案2（手动实现基础EPUB）

---

### 2. 图片处理

**问题**: 需要从缓存中提取图片并嵌入EPUB

**解决方案**:
```dart
// 伪代码
Future<List<Resource>> extractImages(String content, Book book) async {
  final imageUrls = extractImageUrls(content);
  final resources = <Resource>[];
  
  for (final url in imageUrls) {
    final cacheFile = await BookHelp.getImage(book, url);
    if (cacheFile.exists()) {
      final bytes = await cacheFile.readAsBytes();
      resources.add(Resource(bytes, getImagePath(url)));
    }
  }
  
  return resources;
}
```

---

### 3. 内容处理

**问题**: 需要实现替换规则、简繁转换等

**解决方案**:
- 复用已有的ContentProcessor（如果已实现）
- 或使用现有的Dart库（如`chinese_convert`）

---

## ✅ 下一步行动

### 立即执行（P0）

1. **完善TXT导出**
   - [ ] 添加ContentProcessor集成
   - [ ] 添加替换规则支持
   - [ ] 添加图片导出选项
   - [ ] 添加进度回调

2. **实现基础EPUB**
   - [ ] 研究EPUB规范
   - [ ] 创建EPUB模板
   - [ ] 实现元数据设置
   - [ ] 实现章节添加
   - [ ] 实现ZIP打包

### 短期计划（P1，1-2周内）

3. **添加图片支持**
4. **实现Riverpod集成**

### 中期计划（P2，1个月内）

5. **实现CustomExporter**
6. **实现WebDav导出**
7. **并发优化**

---

## 📝 总结

**当前状态**: ExportBookService完成度约15%，核心功能大部分未实现

**主要差距**:
- ❌ EPUB完整导出（最关键）
- ❌ 图片处理
- ❌ 内容处理器
- ❌ 自定义导出器
- ❌ WebDav支持

**建议**: 采用**方案B（核心功能实现）**，优先完善TXT导出和基础EPUB导出，预计1周工作量可达到80%完成度。

**风险提示**: 如果要100%对齐原项目，需要2-3周工作量，且需要引入多个第三方库，维护成本较高。
