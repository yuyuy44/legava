# 图片下载与并发控制实施计划

**创建时间**: 2026-04-25  
**阶段**: 阶段2 - 图片下载功能 + 并发控制优化  
**目标完成度**: 100%

---

## 📋 实施内容

### 1. 图片下载功能（BookHelp.saveImages）

#### 1.1 原项目分析

**文件**: `legado/app/src/main/java/io/legado/app/help/book/BookHelp.kt`

**核心方法**:
- `saveImages()` - 批量保存图片（第207-217行）
- `saveImage()` - 保存单张图片（第219-262行）
- `flowImages()` - 提取图片URL流（第196-205行）
- `getImage()` - 获取图片文件路径（第264-271行）
- `writeImage()` - 写入图片文件（第273-276行）
- `isImageExist()` - 检查图片是否存在（第278-280行）

**关键逻辑**:
1. 使用正则表达式提取所有img标签的src属性
2. 转换为绝对URL
3. 使用Mutex防止重复下载同一张图片
4. 调用AnalyzeUrl.getByteArrayAwait()下载图片字节
5. 使用ImageUtils.decode解密图片（如果需要）
6. 验证图片有效性
7. 写入文件系统

#### 1.2 Flutter实现方案

**文件**: `lib/helpers/book_help.dart`（需要创建）

**实现步骤**:
1. ✅ 创建BookHelp类
2. ✅ 实现flowImages - 提取图片URL列表
3. ✅ 实现saveImages - 批量保存图片
4. ✅ 实现saveImage - 保存单张图片
5. ✅ 实现getImage - 获取图片文件路径
6. ✅ 实现writeImage - 写入图片文件
7. ✅ 实现isImageExist - 检查图片是否存在
8. ⚠️ ImageUtils.decode - 需要JS执行环境支持

**工作量**: 约200-250行

---

### 2. 并发控制优化

#### 2.1 原项目分析

**并发控制点**:
1. **saveImages并发** - 使用`onEachParallel(concurrency)`限制并发数
2. **downloadImages Mutex** - 防止重复下载同一张图片
3. **ConcurrentRateLimiter** - AnalyzeUrl中的并发限流器

#### 2.2 Flutter实现方案

**方案A: 使用Future.wait分批**
```dart
// 将URL列表分批，每批concurrency个
for (var i = 0; i < urls.length; i += concurrency) {
  final batch = urls.skip(i).take(concurrency);
  await Future.wait(batch.map((url) => saveImage(url)));
}
```

**方案B: 使用Semaphore信号量**
```dart
final semaphore = Semaphore(concurrency);
await Future.wait(urls.map((url) async {
  await semaphore.acquire();
  try {
    await saveImage(url);
  } finally {
    semaphore.release();
  }
}));
```

**推荐**: 方案B（更接近原项目的onEachParallel语义）

**工作量**: 约50-80行

---

### 3. BookContentParser集成图片下载

#### 3.1 修改点

**文件**: `lib/models/web_book/book_content.dart`

**修改位置**: parseContent方法末尾（保存内容之前）

**添加代码**:
```dart
// 下载章节中的图片（对应原项目 BookHelp.saveImages）
if (needSave) {
  await BookHelp.saveImages(
    source,
    book,
    chapter,
    contentStr,
    concurrency: 3,  // 默认并发数
  );
}
```

**工作量**: 约10-20行

---

## 📊 预计工作量

| 任务 | 行数 | 优先级 | 说明 |
|------|------|--------|------|
| BookHelp类实现 | 200-250 | P0 | 核心功能 |
| 并发控制优化 | 50-80 | P1 | 性能优化 |
| BookContentParser集成 | 10-20 | P0 | 必须集成 |
| 单元测试 | 50-100 | P2 | 可选 |
| **总计** | **310-450** | - | - |

**预计时间**: 1-2天全职开发

---

## 🎯 实施步骤

### Step 1: 创建BookHelp类（P0）
1. 创建`lib/helpers/book_help.dart`
2. 实现flowImages方法
3. 实现saveImages方法
4. 实现saveImage方法
5. 实现getImage/writeImage/isImageExist辅助方法

### Step 2: 实现并发控制（P1）
1. 在BookHelp中使用Semaphore控制并发
2. 使用Map<String, Completer>防止重复下载
3. 测试并发效果

### Step 3: 集成到BookContentParser（P0）
1. 在parseContent末尾调用BookHelp.saveImages
2. 测试图片下载功能
3. 验证缓存逻辑

### Step 4: 完善ImageUtils.decode（P2）
1. 检查是否需要图片解密
2. 如需解密，实现JS执行逻辑
3. 如不需要，跳过此步

### Step 5: 文档更新
1. 创建IMAGE_DOWNLOAD_REPORT.md
2. 更新COMPLETION_ANALYSIS_REPORT.md
3. 更新CACHE_BOOK_SERVICE_100_PERCENT_PLAN.md

---

## 📝 技术要点

### 1. 图片URL提取正则

**原项目**: `AppPattern.imgPattern`
```kotlin
val imgPattern = Pattern.compile("<img[^>]*src\\s*=\\s*[\"']?([^\"'>\\s]+)[\"']?[^>]*>", Pattern.CASE_INSENSITIVE)
```

**Flutter**: 
```dart
final imgPattern = RegExp(
  r'<img[^>]*src\s*=\s*["\']?([^"\'>\s]+)["\']?[^>]*>',
  caseSensitive: false,
);
```

### 2. 图片文件命名

**原项目**: MD5编码 + 后缀
```kotlin
"${MD5Utils.md5Encode16(src)}.${getImageSuffix(src)}"
```

**Flutter**: 
```dart
import 'package:crypto/crypto.dart';
String md5 = md5.convert(utf8.encode(src)).toString().substring(0, 16);
String suffix = _getImageSuffix(src);
return '$md5.$suffix';
```

### 3. 并发控制

**原项目**: Kotlin Flow的onEachParallel
```kotlin
flowImages(bookChapter, content).onEachParallel(concurrency) { mSrc ->
    saveImage(bookSource, book, mSrc, bookChapter)
}.collect()
```

**Flutter**: Semaphore信号量
```dart
final semaphore = Semaphore(concurrency);
await Future.wait(imageUrls.map((url) async {
  await semaphore.acquire();
  try {
    await saveImage(source, book, url, chapter);
  } finally {
    semaphore.release();
  }
}));
```

### 4. 防止重复下载

**原项目**: MutableMap<String, Mutex>
```kotlin
private val downloadImages = ConcurrentHashMap<String, Mutex>()
val mutex = synchronized(this) {
    downloadImages.getOrPut(src) { Mutex() }
}
mutex.lock()
try {
    // 下载逻辑
} finally {
    downloadImages.remove(src)
    mutex.unlock()
}
```

**Flutter**: Map<String, Completer>
```dart
static final Map<String, Completer<void>> _downloadingImages = {};

if (_downloadingImages.containsKey(src)) {
  await _downloadingImages[src]!.future;
  return;
}

final completer = Completer<void>();
_downloadingImages[src] = completer;

try {
  await _downloadAndSaveImage(src);
} finally {
  _downloadingImages.remove(src);
  completer.complete();
}
```

---

## 🔍 依赖检查

### 需要的第三方库
- ✅ `path_provider` - 获取应用目录（已有）
- ✅ `path` - 路径操作（已有）
- ✅ `crypto` - MD5加密（需要确认）
- ❓ `image` - 图片处理（可选，用于验证图片）

### 需要的内部模块
- ✅ `AnalyzeUrl` - HTTP请求（已实现）
- ✅ `NetworkUtils` - URL处理（已实现）
- ⚠️ `ImageUtils` - 图片解密（待确认是否需要）
- ✅ `AppConfig` - 配置（需要threadCount）

---

## ✅ 验收标准

1. **功能完整性**
   - [ ] 能够提取章节中的所有图片URL
   - [ ] 能够下载并保存图片到文件系统
   - [ ] 能够检查图片是否已存在（避免重复下载）
   - [ ] 支持并发下载（可配置并发数）
   - [ ] 防止同一张图片被重复下载

2. **对齐原项目**
   - [ ] 目录结构一致
   - [ ] 变量命名一致
   - [ ] 功能逻辑一致
   - [ ] 错误处理一致

3. **跨平台兼容**
   - [ ] iOS可用
   - [ ] Android可用
   - [ ] Windows可用

4. **文档完整**
   - [ ] 创建实施报告
   - [ ] 更新主文档
   - [ ] 代码注释完整

---

**下一步**: 开始实施Step 1 - 创建BookHelp类
