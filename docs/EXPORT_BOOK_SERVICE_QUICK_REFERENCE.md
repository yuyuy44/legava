# ExportBookService 快速参考

**最后更新**: 2026-04-25  
**版本**: v1.0 (TXT导出完善)

---

## 🚀 快速开始

### 基础用法

```dart
import '../services/export_book_service.dart';

final service = ExportBookService();
final outputPath = await service.exportBook(
  book,
  ExportFormat.txt,
  '/path/to/output',
);
```

### 监听进度

```dart
final task = ref.watch(exportProvider.select((s) => s.currentTask));

if (task != null) {
  LinearProgressIndicator(value: task.progressPercent / 100);
  Text('${task.currentChapterIndex}/${task.totalChapters}');
}
```

---

## 📋 API参考

### ExportFormat枚举

```dart
enum ExportFormat {
  txt,    // 纯文本
  epub,   // EPUB格式（TODO）
  html,   // HTML格式（基础）
}
```

### ExportStatus枚举

```dart
enum ExportStatus {
  waiting,    // 等待中
  exporting,  // 导出中
  completed,  // 已完成
  failed,     // 失败
  cancelled,  // 已取消
}
```

### ExportTask类

```dart
class ExportTask {
  final Book book;
  final ExportFormat format;
  final String outputPath;
  final int currentChapterIndex;
  final int totalChapters;
  final ExportStatus status;
  final String? error;
  
  double get progressPercent; // 进度百分比
}
```

### ExportBookService类

```dart
class ExportBookService {
  // 单例
  factory ExportBookService() => _instance;
  
  // 当前任务
  ExportTask? get currentTask;
  
  // 导出书籍
  Future<String> exportBook(
    Book book,
    ExportFormat format,
    String outputDir,
  );
  
  // 取消导出
  void cancel();
  
  // 清除任务
  void clearTask();
}
```

---

## ⚙️ 配置选项

### AppConfig配置

```dart
// lib/helpers/app_config.dart

class AppConfig {
  /// 是否使用替换规则
  static bool exportUseReplace = true;
  
  /// 是否导出图片文件
  static bool exportPictureFile = false;
  
  /// 是否不包含章节名
  static bool exportNoChapterName = false;
  
  /// 是否导出到WebDav
  static bool exportToWebDav = false;
  
  /// 是否并行导出
  static bool parallelExportBook = false;
}
```

### Book配置

```dart
// 书籍级别的替换规则开关
book.getUseReplaceRule() // bool
```

---

## 🔧 核心流程

### TXT导出流程

```
1. 生成输出文件名
   ↓
2. 获取章节列表
   ↓
3. 创建ExportTask
   ↓
4. 初始化ContentProcessor
   ↓
5. 读取配置选项
   ↓
6. 遍历章节
   ├─ 获取章节内容 (BookHelp.getContent)
   ├─ 处理内容 (ContentProcessor.getContent)
   ├─ 追加到输出
   └─ 更新进度
   ↓
7. 写入文件
   ↓
8. 更新任务状态为completed
```

---

## 📊 完成度速查

| 功能 | 完成度 | 状态 |
|------|--------|------|
| **TXT导出** | **85%** | ✅ 生产可用 |
| - ContentProcessor | 100% | ✅ |
| - 配置选项 | 100% | ✅ |
| - 书籍信息 | 95% | ✅ |
| - 章节处理 | 90% | ✅ |
| - 进度跟踪 | 90% | ✅ |
| - 图片导出 | 20% | ⚠️ 框架 |
| **EPUB导出** | 5% | ❌ TODO |
| **HTML导出** | 20% | ⚠️ 基础 |
| **总体** | **35%** | ⚠️ |

---

## 🐛 常见问题

### Q1: 如何启用替换规则？

```dart
AppConfig.exportUseReplace = true;
book.setUseReplaceRule(true);
```

### Q2: 如何导出图片？

当前仅支持框架，需要完善`_exportImagesFromContent()`方法。

### Q3: 如何取消导出？

```dart
service.cancel();
```

### Q4: 如何处理错误？

```dart
try {
  await service.exportBook(...);
} catch (e) {
  print('导出失败: $e');
  final task = service.currentTask;
  if (task?.error != null) {
    print('错误详情: ${task.error}');
  }
}
```

---

## 📝 代码位置

### 主要文件

- **服务实现**: `lib/services/export_book_service.dart` (301行)
- **内容处理器**: `lib/helpers/book/content_processor.dart` (364行)
- **书籍帮助**: `lib/helpers/book_help.dart`
- **配置管理**: `lib/helpers/app_config.dart`

### 文档

- **详细实现**: `docs/EXPORT_BOOK_SERVICE_TXT_IMPLEMENTATION.md` (773行)
- **对比分析**: `docs/EXPORT_BOOK_SERVICE_ANALYSIS.md`
- **实施计划**: `docs/EXPORT_BOOK_SERVICE_IMPLEMENTATION_PLAN.md`
- **实施总结**: `docs/EXPORT_BOOK_SERVICE_SUMMARY.md` (435行)
- **快速参考**: `docs/EXPORT_BOOK_SERVICE_QUICK_REFERENCE.md` (本文件)

### 脚本

- **对比脚本**: `scripts/compare_export_book_service.py`

---

## 🔗 原项目对照

### 关键方法映射

| Flutter方法 | 原项目方法 | 行号 |
|------------|-----------|------|
| `exportBook()` | `onStartCommand()` | L97-123 |
| `_exportToTxt()` | `exportTxt()` | L235-270 |
| `ContentProcessor.get()` | `ContentProcessor.get()` | L277 |
| `BookHelp.getContent()` | `BookHelp.getContent()` | L312 |
| `contentProcessor.getContent()` | `contentProcessor.getContent()` | L313-323 |

### 配置项映射

| Flutter配置 | 原项目配置 | 说明 |
|------------|-----------|------|
| `AppConfig.exportUseReplace` | `AppConfig.exportUseReplace` | 是否使用替换规则 |
| `AppConfig.exportPictureFile` | `AppConfig.exportPictureFile` | 是否导出图片 |
| `AppConfig.exportNoChapterName` | `AppConfig.exportNoChapterName` | 是否不包含章节名 |
| `AppConfig.exportToWebDav` | `AppConfig.exportToWebDav` | 是否导出到WebDav |
| `AppConfig.parallelExportBook` | `AppConfig.parallelExportBook` | 是否并行导出 |

---

## 💡 最佳实践

### 1. 异步初始化ContentProcessor

```dart
final contentProcessor = ContentProcessor.get(book);
await contentProcessor.init(); // 必须等待初始化完成
```

### 2. 使用Riverpod监听进度

```dart
// 推荐方式
final task = ref.watch(exportProvider.select((s) => s.currentTask));

// 不推荐：直接访问service.currentTask
```

### 3. 错误处理

```dart
try {
  await service.exportBook(...);
} catch (e) {
  // 记录错误
  AppLog.put('导出失败', e);
  
  // 显示给用户
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('导出失败: $e')),
  );
}
```

### 4. 资源清理

```dart
// 导出完成后清除任务
service.clearTask();

// 或取消导出
service.cancel();
```

---

## 🎯 待办事项

### P1优先级

- [ ] 完善图片导出功能（1-2天）
  - [ ] 实现正则匹配图片URL
  - [ ] 从BookHelp获取缓存图片
  - [ ] 创建子目录结构
  - [ ] 保存图片文件

### P2优先级

- [ ] 实现并发导出（1天）
  - [ ] Isolate/Compute并行处理
  - [ ] 并发控制
  - [ ] 性能测试

- [ ] 实现WebDav导出（1-2天）
  - [ ] 添加webdav_client依赖
  - [ ] 实现上传逻辑
  - [ ] 错误处理

### P3优先级

- [ ] 简繁转换（0.5天）
- [ ] 重新分段（2-3天）
- [ ] EPUB完整导出（3-4天）

---

## 📞 技术支持

### 相关模块

- **ContentProcessor**: 内容处理、替换规则
- **BookHelp**: 章节内容获取
- **AppConfig**: 配置管理
- **Riverpod**: 状态管理

### 调试技巧

```dart
// 启用调试日志
print('ContentProcessor初始化...');
await contentProcessor.init();
print('ContentProcessor初始化完成');

// 检查替换规则
print('标题规则: ${contentProcessor.titleReplaceRules.length}');
print('正文规则: ${contentProcessor.contentReplaceRules.length}');

// 监控进度
ref.listen(exportProvider, (previous, next) {
  if (next.currentTask != null) {
    print('进度: ${next.currentTask!.progressPercent}%');
  }
});
```

---

## 📖 延伸阅读

1. [ContentProcessor详细文档](../helpers/book/content_processor.dart)
2. [BookHelp详细文档](../helpers/book_help.dart)
3. [Riverpod状态管理指南](https://riverpod.dev/)
4. [Dart异步编程](https://dart.dev/codelabs/async-await)

---

**最后更新**: 2026-04-25  
**维护者**: Legado Flutter Team
