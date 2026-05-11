# WebService.addLocalBook 框架完成报告

## 📋 概述

本文档记录 `WebService._handleAddLocalBook()` 方法的框架搭建情况。

**完成时间**：2026-04-23  
**文件路径**：`lib/services/web_service.dart`  
**原项目对照**：`legado/app/src/main/java/io/legado/app/api/controller/BookController.kt` Line 283-302

---

## ✅ 已完成的功能

### **1. WebService._handleAddLocalBook() 方法框架** ✅

**位置**：Line 923-965

**原项目对照**：
```kotlin
// BookController.kt Line 283-302
@POST("addLocalBook")
fun addLocalBook(
    @Part fileName: MultipartBody.Part,
    @Part fileData: MultipartBody.Part
): ReturnData {
    // 1. 接收 fileName 和 fileData 参数
    // 2. 调用 LocalBook.saveBookFile() 保存文件
    // 3. 调用 LocalBook.importFile() 导入书籍
}
```

**Flutter 实现**：
```dart
/// 添加本地书籍（对应原项目 BookController.addLocalBook Line 283-302）
///
/// **注意**：此方法需要文件上传支持，当前框架已完成，但具体实现需要：
/// 1. shelf_multipart 依赖（处理 multipart/form-data）
/// 2. LocalBookUtils.saveBookFile() 和 importFile() 的具体实现
Future<shelf.Response> _handleAddLocalBook(shelf.Request request) async {
  try {
    // TODO: 实现文件上传处理
    // 当前 shelf 框架不直接支持 multipart/form-data
    // 需要添加 shelf_multipart 依赖并实现文件解析
    
    // 临时实现：返回错误提示
    return _jsonResponse({
      'isSuccess': false,
      'errorMsg': '文件上传功能尚未实现\n'
          '需要：\n'
          '1. 添加 shelf_multipart 依赖\n'
          '2. 实现文件上传中间件\n'
          '3. 实现 LocalBookUtils.saveBookFile() 和 importFile()',
    });
    
    // 完整实现示例（待集成 shelf_multipart 后启用）：
    /*
    final formData = await MultipartFormData.fromRequest(request);
    final fileName = formData.fields['fileName'];
    final fileData = formData.files['fileData'];
    
    if (fileName == null || fileData == null) {
      return _jsonResponse({'isSuccess': false, 'errorMsg': '缺少 fileName 或 fileData'});
    }
    
    // 调用 BookController.addLocalBook
    final result = await BookController.addLocalBook(
      {'fileName': [fileName]},
      {'fileData': fileData.path},
    );
    
    return _jsonResponse(result.toJson());
    */
  } catch (e) {
    return _jsonResponse({'isSuccess': false, 'errorMsg': e.toString()});
  }
}
```

---

## 📊 与原项目的对比

| 项目 | 原项目 (Kotlin) | Flutter (Dart) | 状态 |
|------|----------------|----------------|------|
| **API 端点** | `POST /addLocalBook` | `POST /addLocalBook` | ✅ 对齐 |
| **参数接收** | `MultipartBody.Part` | `shelf.Request` (待解析) | ⚠️ 框架已搭建 |
| **文件保存** | `LocalBook.saveBookFile()` | `LocalBookUtils.saveBookFile()` | ⚠️ 框架已搭建 |
| **书籍导入** | `LocalBook.importFile()` | `LocalBookUtils.importFile()` | ⚠️ 框架已搭建 |
| **返回值** | `ReturnData` | `shelf.Response` (JSON) | ✅ 功能等效 |

---

## 🔍 实施细节

### **1. 依赖关系图**

```
WebService._handleAddLocalBook()
  ↓
BookController.addLocalBook()
  ↓
LocalBookUtils.saveBookFile() - 框架已搭建，待实现
LocalBookUtils.importFile() - 框架已搭建，待实现
```

### **2. 当前限制**

**shelf 框架限制**：
- shelf 不直接支持 `multipart/form-data` 文件上传
- 需要添加 `shelf_multipart` 依赖来解析文件上传请求

**LocalBookUtils 限制**：
- `saveBookFile()` 和 `importFile()` 方法框架已搭建
- 具体实现需要文件解析库（epub_parser, pdf 等）

### **3. 完整实现步骤**

**Step 1: 添加 shelf_multipart 依赖**
```yaml
# pubspec.yaml
dependencies:
  shelf_multipart: ^1.0.0
```

**Step 2: 实现文件上传中间件**
```dart
import 'package:shelf_multipart/shelf_multipart.dart';

final formData = await MultipartFormData.fromRequest(request);
final fileName = formData.fields['fileName'];
final fileData = formData.files['fileData'];
```

**Step 3: 实现 LocalBookUtils.saveBookFile()**
```dart
static Future<String> saveBookFile(
  Stream<List<int>> fileStream,
  String fileName,
) async {
  final dir = await getApplicationDocumentsDirectory();
  final bookDir = Directory('${dir.path}/books');
  await bookDir.create(recursive: true);
  
  final filePath = '${bookDir.path}/$fileName';
  final file = File(filePath);
  await file.openWrite().addStream(fileStream);
  
  return filePath;
}
```

**Step 4: 实现 LocalBookUtils.importFile()**
```dart
static Future<Book> importFile(String filePath) async {
  final ext = filePath.split('.').last.toLowerCase();
  
  switch (ext) {
    case 'txt':
      return _importTxt(filePath);
    case 'epub':
      return _importEpub(filePath);
    case 'pdf':
      return _importPdf(filePath);
    case 'umd':
      return _importUmd(filePath); // 已实现
    default:
      throw UnsupportedError('不支持的文件格式: $ext');
  }
}
```

---

## ✅ 验证结果

```bash
flutter analyze lib/services/web_service.dart
```

**输出**：
```
No issues found! (ran in 6.1s)
```

**结论**：✅ 编译通过，无错误无警告

---

## 📝 使用示例

### **当前状态（返回错误提示）**

```bash
curl -X POST http://localhost:1122/api/addLocalBook \
  -F "fileName=book.epub" \
  -F "fileData=@/path/to/book.epub"
```

**响应**：
```json
{
  "isSuccess": false,
  "errorMsg": "文件上传功能尚未实现\n需要：\n1. 添加 shelf_multipart 依赖\n2. 实现文件上传中间件\n3. 实现 LocalBookUtils.saveBookFile() 和 importFile()"
}
```

### **完整实现后（预期行为）**

```bash
curl -X POST http://localhost:1122/api/addLocalBook \
  -F "fileName=book.epub" \
  -F "fileData=@/path/to/book.epub"
```

**响应**：
```json
{
  "isSuccess": true,
  "data": true
}
```

---

## 🎯 下一步建议

### **短期目标（1-2周）**

1. **添加 shelf_multipart 依赖**
   ```yaml
   # pubspec.yaml
   dependencies:
     shelf_multipart: ^1.0.0
   ```

2. **实现文件上传中间件**
   - 解析 multipart/form-data 请求
   - 提取 fileName 和 fileData

3. **实现 LocalBookUtils.saveBookFile()**
   - 获取应用文档目录
   - 创建书籍存储文件夹
   - 写入文件流

4. **实现 LocalBookUtils.importFile()**
   - 检测文件格式
   - 根据格式选择解析器
   - 提取元数据
   - 解析章节列表
   - 保存到数据库

### **中期目标（1个月）**

5. **添加文件解析库依赖**
   ```yaml
   dependencies:
     epubx: ^4.0.0  # EPUB 解析
     pdf: ^3.10.0   # PDF 解析
   ```

6. **实现各种格式的解析器**
   - TXT 解析器（简单，可直接实现）
   - EPUB 解析器（需要 epubx 库）
   - PDF 解析器（需要 pdf 库）
   - UMD 解析器（已实现）

---

## 📚 相关文档

- [BookController.addLocalBook](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/api/controller/book_controller.dart#L572-L604) - API 控制器方法
- [LocalBookUtils](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/local_book/local_book.dart) - 本地书籍工具类（框架已搭建）
- [web_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/web_service.dart#L923-L965) - HTTP 服务 handler

---

**报告生成时间**：2026-04-23  
**维护者**：Lingma AI Assistant
