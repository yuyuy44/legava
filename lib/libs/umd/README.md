# UMD 格式解析库

手动实现 me.ag2s.umdlib 库的 Dart 版本，完全对齐原项目 legado 的 UMD 格式解析功能。

## 📁 目录结构

```
lib/libs/umd/
├── umd.dart              # 统一导出文件
├── umd_parse.dart        # UMD 解析主入口（简洁 API）
├── umd_reader.dart       # UMD 格式解析器（核心逻辑）
├── stream_reader.dart    # 流读取器（底层字节操作）
├── domain/               # 数据模型
│   ├── umd_book.dart     # UMD 书籍数据结构
│   ├── umd_header.dart   # UMD 头部信息
│   ├── umd_chapters.dart # UMD 章节管理
│   └── umd_cover.dart    # UMD 封面数据
└── utils/
    └── umd_utils.dart    # UMD 工具类（编码转换、压缩等）
```

## 🚀 快速开始

### 基本用法

```dart
import 'package:legado_flutter/libs/umd.dart';

// 解析 UMD 文件
final umdBook = UmdParse.parse('path/to/book.umd');

if (umdBook != null) {
  // 获取书籍信息
  print('标题: ${UmdParse.getTitle(umdBook)}');
  print('作者: ${UmdParse.getAuthor(umdBook)}');
  print('类型: ${UmdParse.getBookType(umdBook)}');
  
  // 获取封面
  final coverData = UmdParse.getCoverData(umdBook);
  
  // 获取章节列表
  final titles = UmdParse.getChapterTitles(umdBook);
  print('章节数: ${titles.length}');
  
  // 获取章节内容
  final content = UmdParse.getChapterContent(umdBook, 0);
  print('第一章内容: $content');
}
```

### 高级用法

```dart
import 'package:legado_flutter/libs/umd.dart';

// 直接使用 UmdReader
final umdBook = UmdReader.read('path/to/book.umd');

if (umdBook != null) {
  // 访问原始数据结构
  print('UMD 类型: ${umdBook.header.umdType}');
  print('出版商: ${umdBook.header.bookMan}');
  print('零售商: ${umdBook.header.shopKeeper}');
  
  // 遍历章节
  for (int i = 0; i < umdBook.chapters.titles.length; i++) {
    final title = umdBook.chapters.getTitle(i);
    final content = umdBook.chapters.getContentString(i);
    print('第${i + 1}章: $title');
    print('内容: ${content.substring(0, 100)}...');
  }
}
```

## 📖 API 参考

### UmdParse（推荐）

提供简洁的静态方法 API：

| 方法 | 说明 | 返回值 |
|------|------|--------|
| `parse(String filePath)` | 解析 UMD 文件 | `UmdBook?` |
| `getTitle(UmdBook? book)` | 获取书籍标题 | `String?` |
| `getAuthor(UmdBook? book)` | 获取书籍作者 | `String?` |
| `getBookType(UmdBook? book)` | 获取书籍类型 | `String?` |
| `getCoverData(UmdBook? book)` | 获取封面数据 | `Uint8List?` |
| `getChapterCount(UmdBook? book)` | 获取章节数量 | `int` |
| `getChapterTitles(UmdBook? book)` | 获取章节标题列表 | `List<String>` |
| `getChapterContent(UmdBook? book, int index)` | 获取章节内容 | `String?` |

### UmdReader（底层）

提供完整的 UMD 格式解析功能：

```dart
static UmdBook? read(String filePath)
```

### 数据模型

#### UmdBook

```dart
class UmdBook {
  UmdHeader header;           // 头部信息
  UmdChapters chapters;       // 章节管理
  UmdCover cover;             // 封面数据
  int additionalCheckNumber;  // 附加校验号
  int num;                    // 章节数量
}
```

#### UmdHeader

```dart
class UmdHeader {
  byte umdType;      // UMD 类型
  String? title;     // 标题
  String? author;    // 作者
  String? year;      // 年
  String? month;     // 月
  String? day;       // 日
  String? bookType;  // 书籍类型
  String? bookMan;   // 出版商
  String? shopKeeper;// 零售商
}
```

#### UmdChapters

```dart
class UmdChapters {
  int totalContentLen;              // 总内容长度
  List<Uint8List> titles;           // 章节标题列表
  List<int> contentLengths;         // 章节内容长度列表
  List<int> contents;               // 章节内容（解压后）
  
  void addTitle(String s);          // 添加章节标题
  void addTitleBytes(Uint8List s);  // 添加章节标题（bytes）
  void addContentLength(int length);// 添加内容长度
  Uint8List getContent(int index);  // 获取章节内容
  String getContentString(int index);// 获取章节内容字符串
  String getTitle(int index);       // 获取章节标题
}
```

#### UmdCover

```dart
class UmdCover {
  Uint8List? coverData;  // 封面图片数据（JPEG 格式）
}
```

## 🔧 技术细节

### UMD 文件格式

UMD (Universal Mobile Device) 是一种专有的电子书格式，主要用于早期移动设备。

**文件结构**：
1. **文件头**（4 字节魔数：`0xde9a9b89`）
2. **段数据**（以 `#` 字符开头，包含元数据）
3. **附加段**（以 `$` 字符开头，包含章节内容和封面）

**段类型**：
- Case 1: UMD 文件头版本
- Case 2-9: 元数据（标题、作者、日期、类型、出版商、零售商）
- Case 10: CONTENT ID
- Case 11: 内容总长度
- Case 12: 文件结束标记
- Case 129/131: 正文/章节偏移
- Case 130: 封面数据
- Case 132: 章节标题和正文内容
- Case 241: 许可证密钥

### 编码格式

- **文本编码**：UTF-16LE（小端序 Unicode）
- **压缩算法**：ZLib
- **字节序**：Little Endian（小端序）

### 关键算法

1. **Unicode 编码转换**（UTF-16LE）
2. **ZLib 解压缩**
3. **章节内容提取**（根据偏移量和长度）
4. **段落分隔符替换**（`\u{2029}` → `\n`）

## 📚 参考资源

- **原项目源码**：[legado/modules/book/src/main/java/me/ag2s/umdlib/](file://c:/Users/yuyuy/Desktop/legado/legado/modules/book/src/main/java/me/ag2s/umdlib/)
- **UMD 格式规范**：
  - [UMD 格式解析（一）](http://blog.sina.com.cn/s/blog_7c8dc2d501018o5d.html)
  - [UMD 格式解析（二）](http://blog.sina.com.cn/s/blog_7c8dc2d501018o5l.html)

## ✅ 完成情况

- ✅ StreamReader - 流读取器（底层字节操作）
- ✅ UmdReader - UMD 格式解析器（完整实现）
- ✅ UmdBook - UMD 书籍数据结构
- ✅ UmdHeader - UMD 头部信息
- ✅ UmdChapters - UMD 章节管理
- ✅ UmdCover - UMD 封面数据
- ✅ UmdUtils - 工具类（编码转换、压缩等）
- ✅ UmdParse - 简洁 API 包装器

**编译验证**：0 errors, 0 warnings ✅

## 🎯 使用场景

本模块主要用于 `legado_flutter` 项目的本地书籍解析功能：

- [lib/models/local_book/umd_file.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/local_book/umd_file.dart) - UMD 格式书籍解析器

## 📝 更新记录

- **2026-05-01**: 初始版本，完整实现 UMD 格式解析
- **2026-05-01**: 迁移到 libs/umd 模块，提供独立库
