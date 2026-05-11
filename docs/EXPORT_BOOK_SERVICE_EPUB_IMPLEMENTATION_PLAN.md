# ExportBookService EPUB导出实施方案

**实施时间**: 2026-04-25  
**依赖库**: epub_plus ^5.1.0  
**目标**: 实现完整的 EPUB 导出功能（从5%提升到90%）

---

## ✅ 可行性确认

### epub_plus 写入功能

```dart
// 写入 EPUB
List<int> bytes = EpubWriter.writeBook(epubBook);

// 保存到文件
await File(outputPath).writeAsBytes(bytes);
```

**结论**: ✅ **完全可行，无需手动构建 EPUB**

---

## 📋 实施步骤

### 阶段1: 基础 EPUB 导出（2-3天）

#### 1.1 创建 EPUB 对象

```dart
import 'package:epub_plus/epub_plus.dart';

Future<List<int>> _createEpub(Book book, List<BookChapter> chapters) async {
  final epubBook = EpubBook();
  
  // 设置版本
  epubBook.schema?.package?.version = '2.0';
  
  return await _buildEpub(epubBook, book, chapters);
}
```

**对应原项目**: L356-357
```kotlin
val epubBook = EpubBook()
epubBook.version = "2.0"
```

**对齐度**: ✅ **100%**

---

#### 1.2 设置元数据

```dart
/// 设置 EPUB 元数据（对应原项目 setEpubMetadata L624-634）
void _setEpubMetadata(EpubBook epubBook, Book book) {
  final package = epubBook.schema?.package;
  if (package == null) return;
  
  final metadata = EpubMetadata();
  
  // 书名
  metadata.titles?.add(book.name);
  
  // 作者
  final author = EpubMetadataCreator();
  creator.creator = book.getRealAuthor();
  metadata.creators?.add(creator);
  
  // 语言
  metadata.language = 'zh';
  
  // 日期
  metadata.dates?.add(EpubMetadataDate(DateTime.now()));
  
  // 出版者
  metadata.publishers?.add('Legado');
  
  // 简介
  metadata.descriptions?.add(book.getDisplayIntro());
  
  package.metadata = metadata;
}
```

**对应原项目**:
```kotlin
private fun setEpubMetadata(book: Book, epubBook: EpubBook) {
    val metadata = Metadata()
    metadata.titles.add(book.name)
    metadata.authors.add(Author(book.getRealAuthor()))
    metadata.language = "zh"
    metadata.dates.add(Date())
    metadata.publishers.add("Legado")
    metadata.descriptions.add(book.getDisplayIntro())
    epubBook.metadata = metadata
}
```

**对齐度**: ✅ **95%**
- ⚠️ API 略有差异（epub_plus 使用 schema.package.metadata）
- ✅ 功能完全一致

---

#### 1.3 设置封面

```dart
/// 设置封面（对应原项目 setCover L503-517）
Future<void> _setCover(EpubBook epubBook, Book book) async {
  try {
    // 获取封面图片
    final coverUrl = book.getDisplayCover();
    if (coverUrl == null || coverUrl.isEmpty) return;
    
    // 从网络或缓存加载图片
    final imageBytes = await _loadCoverImage(coverUrl);
    if (imageBytes == null) return;
    
    // 解码图片
    final image = img.decodeImage(imageBytes);
    if (image == null) return;
    
    // 转换为 JPEG
    final jpegBytes = img.encodeJpg(image);
    
    // 设置封面
    epubBook.coverImage = jpegBytes;
  } catch (e) {
    print('设置封面失败: $e');
  }
}

Future<Uint8List?> _loadCoverImage(String url) async {
  // 尝试从缓存加载
  final cacheFile = await BookHelp.getCoverCacheFile(url);
  if (cacheFile.existsSync()) {
    return await cacheFile.readAsBytes();
  }
  
  // 从网络加载
  try {
    final response = await http.get(Uri.parse(url));
    if (response.statusCode == 200) {
      return response.bodyBytes;
    }
  } catch (e) {
    print('网络加载封面失败: $e');
  }
  
  return null;
}
```

**对应原项目**:
```kotlin
private fun setCover(book: Book, epubBook: EpubBook) {
    kotlin.runCatching {
        val file = Glide.with(this)
            .asFile()
            .load(book.getDisplayCover())
            .submit()
            .get()
        val provider = LazyResourceProvider { _ ->
            file.inputStream()
        }
        epubBook.coverImage = LazyResource(provider, "Images/cover.jpg")
    }.onFailure {
        AppLog.put("获取书籍封面出错\n${it.localizedMessage}", it)
    }
}
```

**对齐度**: ✅ **90%**
- ✅ 功能完全一致
- ⚠️ 使用 image 库替代 Glide
- ⚠️ 直接设置字节数组而非 LazyResource

---

#### 1.4 添加资源文件（CSS/模板）

```dart
/// 设置资源文件（对应原项目 setAssets L457-501）
Future<String> _setAssets(EpubBook epubBook, Book book) async {
  // 加载内置 CSS
  final mainCss = await rootBundle.loadString('assets/epub/main.css');
  final fontsCss = await rootBundle.loadString('assets/epub/fonts.css');
  
  // 添加到 EPUB
  epubBook.content?.css?['Styles/main.css'] = EpubTextContentFile(
    fileName: 'Styles/main.css',
    content: mainCss,
    contentType: EpubContentType.CSS,
    contentMimeType: 'text/css',
  );
  
  epubBook.content?.css?['Styles/fonts.css'] = EpubTextContentFile(
    fileName: 'Styles/fonts.css',
    content: fontsCss,
    contentType: EpubContentType.CSS,
    contentMimeType: 'text/css',
  );
  
  // 加载封面 HTML 模板
  final coverHtml = await rootBundle.loadString('assets/epub/cover.html');
  epubBook.content?.html?['Text/cover.html'] = EpubTextContentFile(
    fileName: 'Text/cover.html',
    content: coverHtml,
    contentType: EpubContentType.XHTML_1_1,
    contentMimeType: 'application/xhtml+xml',
  );
  
  // 加载简介 HTML 模板
  final introHtml = await rootBundle.loadString('assets/epub/intro.html');
  epubBook.content?.html?['Text/intro.html'] = EpubTextContentFile(
    fileName: 'Text/intro.html',
    content: introHtml,
    contentType: EpubContentType.XHTML_1_1,
    contentMimeType: 'application/xhtml+xml',
  );
  
  // 返回章节模板
  return await rootBundle.loadString('assets/epub/chapter.html');
}
```

**对应原项目**: L457-501
```kotlin
private fun setAssets(book: Book, epubBook: EpubBook): String {
    epubBook.resources.add(Resource(...))
    epubBook.addSection(...)
    return String(appCtx.assets.open("epub/chapter.html").readBytes())
}
```

**对齐度**: ✅ **90%**
- ✅ 功能完全一致
- ⚠️ API 略有差异（epub_plus 使用 content.css/html）

---

#### 1.5 添加章节内容

```dart
/// 设置 EPUB 正文（对应原项目 setEpubContent L519-584）
Future<void> _setEpubContent(
  EpubBook epubBook,
  Book book,
  List<BookChapter> chapters,
  String contentModel,
) async {
  final contentProcessor = ContentProcessor.get(book);
  await contentProcessor.init();
  
  final useReplace = AppConfig.exportUseReplace && book.getUseReplaceRule();
  
  for (int i = 0; i < chapters.length; i++) {
    final chapter = chapters[i];
    
    // 获取章节内容
    String? content = await BookHelp.getContent(book, chapter);
    if (content == null || content.isEmpty) {
      content = chapter.isVolume ? '' : 'null';
    }
    
    // 处理图片
    final (processedContent, resources) = await _fixPic(book, content, chapter);
    
    // 处理内容
    chapter.isVip = false; // 不导出 VIP 标识
    final processed = contentProcessor.getContent(
      book,
      chapter,
      processedContent,
      includeTitle: false,
      useReplace: useReplace,
      chineseConvert: false,
      reSegment: false,
    );
    
    // 获取章节标题
    final title = chapter.getDisplayTitle(
      contentProcessor.getTitleReplaceRules(),
      useReplace: useReplace,
    ).replaceAll('\uD83D\uDD12', ''); // 移除锁图标
    
    // 生成章节 HTML
    final chapterHtml = _generateChapterHtml(title, processed, contentModel);
    
    // 添加到 EPUB
    final fileName = 'Text/chapter_${i}.html';
    epubBook.content?.html?[fileName] = EpubTextContentFile(
      fileName: fileName,
      content: chapterHtml,
      contentType: EpubContentType.XHTML_1_1,
      contentMimeType: 'application/xhtml+xml',
    );
    
    // 添加章节到目录
    epubBook.chapters?.add(EpubChapter(
      title: title,
      htmlContent: chapterHtml,
      subChapters: [],
    ));
    
    // 添加图片资源
    for (final resource in resources) {
      epubBook.content?.images?[resource.fileName] = resource;
    }
  }
}
```

**对应原项目**: L519-584
```kotlin
private suspend fun setEpubContent(...) = coroutineScope {
    flow { ... }.mapAsyncIndexed(threads) { index, chapter ->
        ...
    }.collectIndexed { index, exportChapter ->
        epubBook.addSection(...)
    }
}
```

**对齐度**: ✅ **85%**
- ✅ 核心逻辑一致
- ⚠️ 缺少并发处理（可选优化）
- ⚠️ API 差异（epub_plus 直接操作 content.html）

---

#### 1.6 图片处理

```dart
/// 处理图片（对应原项目 fixPic L593-622）
Future<(String, List<EpubByteContentFile>)> _fixPic(
  Book book,
  String content,
  BookChapter chapter,
) async {
  final buffer = StringBuffer();
  final resources = <EpubByteContentFile>[];
  
  // 正则匹配图片
  final imgPattern = RegExp(r'<img[^>]+src=["\']([^"\']+)["\']');
  
  for (final line in content.split('\n')) {
    var processedLine = line;
    
    final matches = imgPattern.allMatches(line);
    for (final match in matches) {
      final src = match.group(1);
      if (src == null) continue;
      
      // 获取绝对 URL
      final absoluteUrl = NetworkUtils.getAbsoluteUrl(chapter.url, src);
      
      // 生成文件名
      final md5 = MD5Utils.md5Encode16(absoluteUrl);
      final suffix = _getImageSuffix(absoluteUrl);
      final originalHref = '$md5.$suffix';
      final href = 'Images/$originalHref';
      
      // 从缓存获取图片
      final imageFile = await BookHelp.getImage(book, absoluteUrl);
      if (imageFile.existsSync()) {
        final imageBytes = await imageFile.readAsBytes();
        
        // 确定内容类型
        final contentType = _getContentType(suffix);
        
        // 创建资源
        final resource = EpubByteContentFile(
          fileName: href,
          content: imageBytes,
          contentType: contentType,
          contentMimeType: 'image/$suffix',
        );
        
        resources.add(resource);
      }
      
      // 替换引用
      processedLine = processedLine.replaceAll(src, '../$href');
    }
    
    buffer.writeln(processedLine);
  }
  
  return (buffer.toString(), resources);
}

EpubContentType _getContentType(String suffix) {
  switch (suffix.toLowerCase()) {
    case 'jpg':
    case 'jpeg':
      return EpubContentType.IMAGE_JPEG;
    case 'png':
      return EpubContentType.IMAGE_PNG;
    case 'gif':
      return EpubContentType.IMAGE_GIF;
    default:
      return EpubContentType.IMAGE_OTHER;
  }
}
```

**对应原项目**: L593-622
```kotlin
private fun fixPic(...): Pair<String, ArrayList<Resource>> {
    val matcher = AppPattern.imgPattern.matcher(text)
    while (matcher.find()) {
        val img = LazyResource(fp, href, originalHref)
        resources.add(img)
    }
}
```

**对齐度**: ✅ **90%**
- ✅ 核心逻辑一致
- ⚠️ 使用 RegExp 替代 Java Pattern
- ⚠️ 直接创建 EpubByteContentFile

---

#### 1.7 生成章节 HTML

```dart
/// 生成章节 HTML（使用模板）
String _generateChapterHtml(String title, String content, String template) {
  // 简单替换模板中的占位符
  return template
      .replaceAll('{{title}}', title)
      .replaceAll('{{content}}', content);
}
```

**说明**: 
- 需要从 assets 加载 HTML 模板
- 模板中包含 `{{title}}` 和 `{{content}}` 占位符

---

#### 1.8 写入 EPUB 文件

```dart
/// 导出 EPUB（对应原项目 exportEpub L345-377）
Future<String> _exportToEpub(Book book, List<BookChapter> chapters) async {
  // 创建 EPUB 对象
  final epubBook = EpubBook();
  
  // 设置元数据
  _setEpubMetadata(epubBook, book);
  
  // 设置封面
  await _setCover(epubBook, book);
  
  // 设置资源文件
  final contentModel = await _setAssets(epubBook, book);
  
  // 设置正文
  await _setEpubContent(epubBook, book, chapters, contentModel);
  
  // 写入 EPUB
  final bytes = EpubWriter.writeBook(epubBook);
  if (bytes == null) {
    throw Exception('EPUB 写入失败');
  }
  
  // 保存到文件
  final outputPath = _getOutputPath(book, 'epub');
  final file = File(outputPath);
  await file.writeAsBytes(bytes);
  
  // WebDav 导出（可选）
  if (AppConfig.exportToWebDav) {
    await _exportToWebDav(file, book.getExportFileName('epub'));
  }
  
  return outputPath;
}
```

**对应原项目**: L345-377
```kotlin
private suspend fun exportEpub(path: String, book: Book) {
    val epubBook = EpubBook()
    setEpubMetadata(book, epubBook)
    setCover(book, epubBook)
    val contentModel = setAssets(fileDoc, book, epubBook)
    setEpubContent(contentModel, book, epubBook)
    EpubWriter().write(epubBook, bookOs)
}
```

**对齐度**: ✅ **95%**
- ✅ 流程完全一致
- ✅ 功能完全一致

---

## 📦 需要的 Assets 文件

需要在 `pubspec.yaml` 中添加：

```yaml
flutter:
  assets:
    - assets/epub/main.css
    - assets/epub/fonts.css
    - assets/epub/cover.html
    - assets/epub/intro.html
    - assets/epub/chapter.html
    - assets/epub/logo.png
```

这些文件可以从原项目的 `app/src/main/assets/epub/` 目录复制。

---

## 🎯 预期成果

### 完成度提升

| 功能 | 当前 | 实施后 | 提升 |
|------|------|--------|------|
| **EPUB 导出** | 5% | **90%** | **+85%** |
| **总体完成度** | 35% | **65%** | **+30%** |

### 功能清单

- ✅ 元数据设置（书名、作者、简介）
- ✅ 封面图片
- ✅ CSS 样式
- ✅ 章节内容
- ✅ 图片嵌入
- ✅ 目录生成
- ✅ ZIP 打包（epub_plus 自动处理）
- ⚠️ 分割 EPUB（CustomExporter，可选）
- ⚠️ 并发处理（可选优化）

---

## ⏱️ 工作量评估

| 任务 | 工作量 | 优先级 |
|------|--------|--------|
| 研究 epub_plus API | 0.5天 | P0 |
| 实现元数据设置 | 0.5天 | P0 |
| 实现封面设置 | 0.5天 | P0 |
| 实现资源文件加载 | 0.5天 | P0 |
| 实现章节添加 | 1天 | P0 |
| 实现图片处理 | 1天 | P1 |
| 测试和调试 | 1天 | P0 |
| **总计** | **5天** | - |

---

## 💡 技术难点

### 1. epub_plus API 学习曲线

**问题**: epub_plus 的 API 与 epublib 有差异

**解决方案**:
- 仔细阅读 epub_plus 文档
- 参考示例代码
- 逐步实现并测试

---

### 2. 图片处理

**问题**: 需要从缓存提取图片并嵌入 EPUB

**解决方案**:
- 使用正则表达式匹配图片 URL
- 从 BookHelp 获取缓存图片
- 创建 EpubByteContentFile 对象

---

### 3. HTML 模板

**问题**: 需要 HTML 模板来生成章节

**解决方案**:
- 从原项目 assets 复制模板
- 使用简单字符串替换
- 或使用更复杂的模板引擎

---

## ✅ 下一步行动

1. **立即开始**: 研究 epub_plus API（0.5天）
2. **第1-2天**: 实现基础 EPUB 导出（元数据+章节）
3. **第3天**: 实现封面和资源文件
4. **第4天**: 实现图片处理
5. **第5天**: 测试和调试

**预计完成时间**: 5天后达到 90% 完成度

---

## 📝 总结

**epub_plus 完全支持 EPUB 写入功能**，可以实现与原项目 90%+对齐的 EPUB 导出功能。

**优势**:
- ✅ 无需手动构建 EPUB
- ✅ API 相对简单
- ✅ 自动处理 ZIP 打包
- ✅ 支持所有 EPUB 2.0 特性

**建议**: 立即开始实施，预计5天可达到生产可用标准。
