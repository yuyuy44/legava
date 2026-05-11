# CacheBookService 100%完成实施计划

**创建时间**: 2026-04-25  
**目标**: 完善CacheBookService达到原项目100%对齐

---

## 📊 当前状态

### ✅ 已完成（90%）
- 任务管理系统（CacheTaskItem）
- 本地书籍排除逻辑
- 网络书籍获取框架
- 内容持久化到文件系统
- 进度跟踪和统计功能

### ❌ 待完成（10%）
1. **WebBook.getContentAwait完整实现** - 约800行
2. **图片下载功能** - 约200行
3. **并发控制优化** - 约50行

---

## 🎯 实施计划

### 阶段1: WebBook getContentAwait完整实现（P0优先级）

#### 1.1 完善WebBook静态方法

**文件**: `lib/models/web_book/web_book.dart`

**需要实现的方法**:
```dart
static Future<String> getContentAwait(
  BookSource bookSource,
  Book book,
  BookChapter bookChapter, {
  String? nextChapterUrl,
  bool needSave = true,
}) async {
  // 1. 检查正文规则
  // 2. 检查一级目录
  // 3. 构建AnalyzeUrl
  // 4. 发送HTTP请求
  // 5. 执行webJs（如果有）
  // 6. 检查登录状态
  // 7. 检查重定向
  // 8. 调用BookContentParser.analyzeContent
}
```

**依赖模块**:
- ✅ AnalyzeUrl（已实现）
- ✅ BookContentParser（已实现，需要完善）
- ⚠️ HTTP请求（AnalyzeUrl.getStrResponseAwait需要完善）
- ✅ BookSource实体（已实现）

**工作量**: 约300-400行代码

#### 1.2 完善BookContentParser

**文件**: `lib/models/web_book/book_content.dart`

**需要完善的功能**:
- ✅ 基本内容解析（已实现）
- ⚠️ 分页处理（部分实现）
- ❌ 图片URL提取和替换
- ❌ 内容格式化（去除广告、HTML清理）

**工作量**: 约200-300行代码

#### 1.3 完善AnalyzeUrl的HTTP请求

**文件**: `lib/models/analyze_rule/analyze_url.dart`

**需要完善的方法**:
```dart
Future<StrResponse> getStrResponseAwait({
  String? jsStr,
  String? sourceRegex,
}) async {
  // 1. 构建请求
  // 2. 发送HTTP请求
  // 3. 执行webJs（如果有）
  // 4. 应用sourceRegex（如果有）
  // 5. 返回StrResponse
}
```

**工作量**: 约200-300行代码

---

### 阶段2: 图片下载功能（P1优先级）

#### 2.1 实现BookHelp.saveImages

**文件**: 新建 `lib/helpers/book/book_help.dart`

**对应原项目**: `app/src/main/java/io/legado/app/help/book/BookHelp.kt`

**需要实现的功能**:
```dart
/// 保存图片到缓存目录
Future<void> saveImages(
  BookSource bookSource,
  Book book,
  BookChapter chapter,
  String content,
) async {
  // 1. 解析内容中的图片URL
  // 2. 下载每张图片
  // 3. 保存到缓存目录
  // 4. 替换内容为本地路径
}

/// 检查章节是否有图片内容
Future<bool> hasImageContent(Book book, BookChapter chapter) async {
  // 检查缓存目录中是否有该章节的图片
}
```

**依赖模块**:
- ✅ HttpHelper（已实现）
- ✅ path_provider（已添加）
- ❌ 图片下载和缓存管理

**工作量**: 约200-300行代码

#### 2.2 更新CacheBookService集成图片下载

**文件**: `lib/services/cache_book_service.dart`

**需要修改的地方**:
```dart
// 在 _saveContent 中添加
if (content != null && content.isNotEmpty) {
  await _saveContent(task.book, chapter, content);
  
  // 新增：下载并保存图片
  if (await _hasImages(content)) {
    await _downloadImages(task.book, chapter, content);
  }
}
```

**工作量**: 约50行代码

---

### 阶段3: 并发控制优化（P2优先级）

#### 3.1 添加最大并发数限制

**文件**: `lib/services/cache_book_service.dart`

**需要添加的功能**:
```dart
class CacheBookService {
  static const int maxConcurrentTasks = 3;
  
  Future<void> _processTasks() async {
    // 检查当前活跃任务数
    final activeTasks = _tasks.values
        .where((t) => t.status == CacheTaskStatus.caching)
        .length;
    
    if (activeTasks >= maxConcurrentTasks) {
      return; // 超过并发限制，等待下一轮
    }
    
    // 处理任务...
  }
}
```

**工作量**: 约30行代码

#### 3.2 （可选）使用Isolate实现并行处理

**说明**: Dart的Isolate可以实现真正的并行处理，但会增加复杂度。

**工作量**: 约200-300行代码（可选）

---

## 📈 工作量估算

| 阶段 | 任务 | 行数 | 难度 | 优先级 |
|------|------|------|------|--------|
| 1.1 | WebBook getContentAwait | 300-400 | 中等 | P0 |
| 1.2 | BookContentParser完善 | 200-300 | 中等 | P0 |
| 1.3 | AnalyzeUrl HTTP请求完善 | 200-300 | 高 | P0 |
| 2.1 | BookHelp.saveImages | 200-300 | 中等 | P1 |
| 2.2 | CacheBookService集成 | 50 | 低 | P1 |
| 3.1 | 并发控制优化 | 30 | 低 | P2 |
| 3.2 | Isolate并行处理 | 200-300 | 高 | P2（可选） |

**总计**: 约1180-1930行代码

**预计时间**: 3-5天（全职开发）

---

## 🔧 技术难点

### 1. AnalyzeUrl HTTP请求完善

**难点**:
- 需要支持JavaScript执行（webJs）
- 需要支持正则表达式替换（sourceRegex）
- 需要处理Cookie和Session
- 需要处理重定向

**解决方案**:
- 使用现有的js_extensions.dart执行JS
- 使用Dart的RegExp进行正则替换
- 复用HttpHelper的Cookie管理
- 使用Dio的自动重定向

### 2. 图片下载和缓存

**难点**:
- 需要解析HTML中的图片URL
- 需要处理相对路径和绝对路径
- 需要避免重复下载
- 需要管理缓存空间

**解决方案**:
- 使用html包解析HTML
- 使用Uri.resolve处理路径
- 检查文件是否存在避免重复下载
- 定期清理过期缓存

### 3. 并发控制

**难点**:
- Dart是单线程模型
- 需要合理分配资源
- 需要避免内存溢出

**解决方案**:
- 使用Timer定期检查
- 限制最大并发数
- 使用StreamController管理任务队列
- （可选）使用Isolate实现并行

---

## 📝 实施建议

### 方案A: 分阶段实施（推荐）✅

**优点**:
- 风险可控
- 可以逐步验证
- 便于调试和问题定位

**步骤**:
1. 先完成阶段1（WebBook完整实现）
2. 测试网络书籍缓存功能
3. 再完成阶段2（图片下载）
4. 最后完成阶段3（并发优化）

**预计时间**: 3-5天

### 方案B: 一次性完成（不推荐）

**缺点**:
- 工作量大，容易出错
- 调试困难
- 可能引入大量bug

**预计时间**: 5-7天

---

## ✅ 验收标准

### 阶段1验收标准
- [ ] WebBook.getContentAwait可以成功获取章节内容
- [ ] BookContentParser可以正确解析分页内容
- [ ] AnalyzeUrl可以执行webJs和sourceRegex
- [ ] CacheBookService可以缓存网络书籍章节

### 阶段2验收标准
- [ ] BookHelp.saveImages可以下载并保存图片
- [ ] CacheBookService可以缓存带图片的章节
- [ ] 图片可以从本地加载

### 阶段3验收标准
- [ ] 最大并发数限制生效
- [ ] 多本书可以同时缓存
- [ ] 系统资源使用合理

---

## 📚 参考文档

- 原项目WebBook.kt: `legado/app/src/main/java/io/legado/app/model/webBook/WebBook.kt`
- 原项目BookContent.kt: `legado/app/src/main/java/io/legado/app/model/webBook/BookContent.kt`
- 原项目BookHelp.kt: `legado/app/src/main/java/io/legado/app/help/book/BookHelp.kt`
- Flutter WebBook: `legado_flutter/lib/models/web_book/web_book.dart`
- Flutter BookContent: `legado_flutter/lib/models/web_book/book_content.dart`
- Flutter CacheBookService: `legado_flutter/lib/services/cache_book_service.dart`

---

**下一步**: 开始实施阶段1 - WebBook getContentAwait完整实现
