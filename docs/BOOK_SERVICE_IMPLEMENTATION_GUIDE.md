# BookService 实施指南 - ReadBook 状态清除方案

## 📋 问题背景

在 `Book.delete()` 方法中，需要实现原项目的逻辑：

```kotlin
// 原项目 Book.kt
fun delete() {
    if (ReadBook.book?.bookUrl == bookUrl) {
        ReadBook.book = null
    }
    appDb.bookDao.delete(this)
}
```

**挑战**：
- ❌ Flutter 使用 Riverpod 状态管理
- ❌ 实体类（Book）无法直接访问 provider
- ❌ 需要在合适的层级处理 ReadBook 状态清除

---

## ✅ 解决方案：创建 BookService

### 1. 为什么选择 Service 层？

| 方案 | 优点 | 缺点 |
|------|------|------|
| **BookService** | ✅ 职责清晰<br>✅ 可复用<br>✅ 易于测试<br>✅ 符合架构 | 需要创建新文件 |
| Notifier | 状态管理集中 | 耦合度较高 |
| UI 层 | 简单直接 | 代码重复、难以测试 |

**结论**：✅ **推荐创建 BookService**

---

### 2. 创建 BookService

**文件**: `lib/services/book_service.dart`

```dart
/// 书籍管理服务 - 对应原项目的书籍相关业务逻辑
///
/// 负责书籍的增删改查等业务逻辑
/// 
/// 注意：原项目没有专门的 BookService，业务逻辑分散在 ViewModel 中
/// Flutter 项目中，我们将这些逻辑统一放到 Service 层，更符合分层架构
library;

import 'package:flutter_riverpod/legacy.dart';
import '../data/entities/book.dart';
import '../data/dao/book_dao.dart';
import '../models/read_book.dart';

/// 书籍管理服务
class BookService {
  final BookDao _bookDao = BookDao.instance;

  /// 删除书籍
  ///
  /// 对应原项目: Book.delete()
  /// 
  /// 如果删除的是当前正在阅读的书籍，会自动清除阅读状态
  /// 
  /// [book] 要删除的书籍
  /// [ref] Riverpod Ref，用于访问 ReadBook provider
  /// 
  /// 异常: 删除失败时抛出异常
  Future<void> deleteBook(Book book, Ref ref) async {
    try {
      // Step 1: 检查是否是当前阅读的书籍
      final readBookState = ref.read(readBookProvider);
      if (readBookState.book?.bookUrl == book.bookUrl) {
        // Step 2: 清除阅读状态（对应原项目 ReadBook.book = null）
        ref.read(readBookProvider.notifier).closeBook();
        print('BookService.deleteBook - 已清除阅读状态');
      }
      
      // Step 3: 删除书籍（对应原项目 appDb.bookDao.delete(this)）
      await _bookDao.delete(book);
      print('BookService.deleteBook - 删除成功: ${book.name}');
    } catch (e) {
      print('BookService.deleteBook - 删除失败: $e');
      rethrow;
    }
  }

  /// 保存书籍
  ///
  /// 对应原项目: Book.save()
  /// 
  /// 自动判断是插入还是更新
  /// 
  /// [book] 要保存的书籍
  /// 
  /// 异常: 保存失败时抛出异常
  Future<void> saveBook(Book book) async {
    try {
      // 检查书籍是否已存在
      final existing = await _bookDao.getByUrl(book.bookUrl);
      
      if (existing != null) {
        // 如果已存在，更新
        await _bookDao.update(book);
        print('BookService.saveBook - 更新成功: ${book.name}');
      } else {
        // 如果不存在，插入
        await _bookDao.insert(book);
        print('BookService.saveBook - 插入成功: ${book.name}');
      }
    } catch (e) {
      print('BookService.saveBook - 保存失败: $e');
      rethrow;
    }
  }

  /// 批量删除书籍
  ///
  /// [books] 要删除的书籍列表
  /// [ref] Riverpod Ref
  Future<void> deleteBooks(List<Book> books, Ref ref) async {
    for (final book in books) {
      await deleteBook(book, ref);
    }
  }

  /// 迁移书籍（换源）
  ///
  /// 对应原项目: ReadBookViewModel.changeTo()
  /// 
  /// [oldBook] 旧书籍
  /// [newBook] 新书籍
  /// [toc] 新章节列表
  /// [ref] Riverpod Ref
  Future<void> migrateBook(
    Book oldBook,
    Book newBook,
    List<BookChapter> toc,
    Ref ref,
  ) async {
    try {
      // Step 1: 如果是当前阅读的书籍，先清除状态
      final readBookState = ref.read(readBookProvider);
      if (readBookState.book?.bookUrl == oldBook.bookUrl) {
        ref.read(readBookProvider.notifier).closeBook();
      }
      
      // Step 2: 删除旧书籍
      await _bookDao.delete(oldBook);
      
      // Step 3: 插入新书籍
      await _bookDao.insert(newBook);
      
      // Step 4: 插入新章节
      final chapterDao = BookChapterDao.instance;
      await chapterDao.insertAll(toc);
      
      // Step 5: 重置阅读数据
      ref.read(readBookProvider.notifier).openBook(newBook);
      
      print('BookService.migrateBook - 迁移成功');
    } catch (e) {
      print('BookService.migrateBook - 迁移失败: $e');
      rethrow;
    }
  }
}

// ==================== Provider ====================

/// BookService Provider
///
/// 使用方式:
/// ```dart
/// final service = ref.read(bookServiceProvider);
/// await service.deleteBook(book, ref);
/// ```
final bookServiceProvider = Provider<BookService>((ref) {
  return BookService();
});
```

---

### 3. 使用示例

#### 示例 1: 在 Widget 中使用

```dart
import 'package:flutter_riverpod/legacy.dart';
import '../services/book_service.dart';

class BookListWidget extends ConsumerWidget {
  const BookListWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(bookListProvider);
    
    return ListView.builder(
      itemCount: books.length,
      itemBuilder: (context, index) {
        final book = books[index];
        return ListTile(
          title: Text(book.name),
          trailing: IconButton(
            icon: const Icon(Icons.delete),
            onPressed: () => _deleteBook(book, ref),
          ),
        );
      },
    );
  }

  void _deleteBook(Book book, WidgetRef ref) async {
    // 显示确认对话框
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除《${book.name}》吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    
    if (confirmed != true) return;
    
    try {
      // 调用 Service 删除书籍
      await ref.read(bookServiceProvider).deleteBook(book, ref);
      
      // 刷新列表
      ref.invalidate(bookListProvider);
      
      // 显示成功提示
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('删除成功')),
        );
      }
    } catch (e) {
      // 显示错误提示
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('删除失败: $e')),
        );
      }
    }
  }
}
```

#### 示例 2: 在 Notifier 中使用

```dart
class BookListNotifier extends StateNotifier<List<Book>> {
  final BookDao _bookDao = BookDao.instance;

  BookListNotifier() : super([]);

  Future<void> deleteBook(Book book, Ref ref) async {
    try {
      // 调用 Service 删除书籍
      await ref.read(bookServiceProvider).deleteBook(book, ref);
      
      // 更新列表状态
      state = state.where((b) => b.bookUrl != book.bookUrl).toList();
    } catch (e) {
      print('BookListNotifier.deleteBook - 失败: $e');
      rethrow;
    }
  }
}
```

#### 示例 3: 在 Service 中组合使用

```dart
class ExportBookService {
  final BookService _bookService = BookService();
  
  Future<void> exportAndDelete(Book book, Ref ref) async {
    try {
      // Step 1: 导出书籍
      await exportBook(book);
      
      // Step 2: 删除书籍（自动处理 ReadBook 状态）
      await _bookService.deleteBook(book, ref);
      
      print('ExportBookService - 导出并删除成功');
    } catch (e) {
      print('ExportBookService - 失败: $e');
      rethrow;
    }
  }
}
```

---

### 4. 与原项目对比

| 功能 | 原项目 | Flutter 项目 |
|------|--------|-------------|
| **位置** | Book.delete() | BookService.deleteBook() |
| **ReadBook 访问** | 直接访问 `ReadBook.book` | 通过 `ref.read(readBookProvider)` |
| **状态清除** | `ReadBook.book = null` | `ref.read(readBookProvider.notifier).closeBook()` |
| **数据库删除** | `appDb.bookDao.delete(this)` | `_bookDao.delete(book)` |
| **调用位置** | ViewModel / Activity | Widget / Notifier / Service |

**优势**：
- ✅ **职责更清晰** - Service 层专门处理业务逻辑
- ✅ **更易测试** - Service 可以独立测试
- ✅ **更可复用** - 多个地方可以调用同一个 Service
- ✅ **更符合 Flutter 最佳实践** - 使用 Riverpod 依赖注入

---

### 5. 架构图

```
┌─────────────────────────────────────┐
│         UI Layer (Widget)           │
│  - BookListWidget                   │
│  - BookDetailWidget                 │
└──────────────┬──────────────────────┘
               │ 调用
               ▼
┌─────────────────────────────────────┐
│       Service Layer                 │
│  - BookService ⭐ (新增)            │
│  - CacheBookService                 │
│  - DownloadService                  │
└──────────────┬──────────────────────┘
               │ 调用
               ▼
┌─────────────────────────────────────┐
│       Model Layer                   │
│  - ReadBookNotifier                 │
│  - WebBook                          │
└──────────────┬──────────────────────┘
               │ 调用
               ▼
┌─────────────────────────────────────┐
│         DAO Layer                   │
│  - BookDao                          │
│  - BookChapterDao                   │
└─────────────────────────────────────┘
```

---

## 🎯 总结

### ✅ 推荐方案

**创建 BookService**，原因：
1. ✅ 符合分层架构原则
2. ✅ 职责清晰，易于维护
3. ✅ 可复用，减少代码重复
4. ✅ 易于测试
5. ✅ 已有先例（项目已有多个 Service）

### 📝 实施步骤

1. **创建文件**: `lib/services/book_service.dart`
2. **实现方法**: `deleteBook()`, `saveBook()`, `migrateBook()` 等
3. **创建 Provider**: `bookServiceProvider`
4. **更新调用处**: 将直接调用 `book.delete()` 改为调用 `BookService.deleteBook()`
5. **测试验证**: 确保功能正常

### 🔧 book.dart 中的 TODO 状态

✅ **已更新注释**，明确说明：
- 无法在实体类中访问 ReadBook provider
- 需要在调用处（Service/Notifier/UI）处理
- 推荐使用 `BookService.deleteBook()`

---

## 📚 参考文档

1. [book_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/book_service.dart) - 待创建
2. [book.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/data/entities/book.dart) - Book 实体类
3. [read_book.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/read_book.dart) - ReadBook 模块
4. [cache_book_service.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/services/cache_book_service.dart) - Service 示例

---

**文档生成时间**: 2026-04-23  
**建议方案**: 创建 BookService  
**预计工作量**: 1-2小时  

**🎊 BookService 实施指南完成！🎊**
