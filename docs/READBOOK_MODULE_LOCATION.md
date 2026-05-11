# ReadBook 模块位置说明

## 📋 概述

本文档说明 ReadBook 模块在原项目和 Flutter 项目中的位置、架构差异以及使用方法。

---

## 📍 模块位置

### 原项目（Kotlin - Android）

**路径**: `legado/app/src/main/java/io/legado/app/model/ReadBook.kt`

**模块**: **model** 模块

**类型**: 
```kotlin
object ReadBook : CoroutineScope by MainScope() {
    var book: Book? = null
    // ... 其他属性和方法
}
```

**特点**:
- ✅ Kotlin `object` 单例模式
- ✅ 直接访问：`ReadBook.book`
- ✅ 实现 `CoroutineScope`，支持协程
- ✅ 管理阅读状态、章节加载、进度保存等

---

### Flutter 项目

**路径**: `legado_flutter/lib/models/read_book.dart`

**模块**: **models** 模块

**类型**:
```dart
// 状态类
class ReadBookState {
  final Book? book;
  final int durChapterIndex;
  // ... 其他状态
}

// Notifier
class ReadBookNotifier extends StateNotifier<ReadBookState> {
  // ... 业务逻辑
}

// Provider
final readBookProvider = StateNotifierProvider<ReadBookNotifier, ReadBookState>(
  (ref) => ReadBookNotifier(),
);
```

**特点**:
- ✅ Riverpod 状态管理
- ✅ 响应式更新
- ✅ 通过 provider 访问：`ref.watch(readBookProvider)`
- ✅ 不可变状态，使用 `copyWith` 更新

---

## 💡 架构差异对比

| 特性 | 原项目 (Kotlin) | Flutter 项目 |
|------|----------------|-------------|
| **架构模式** | 单例对象 (object) | Riverpod Provider |
| **状态管理** | 可变状态 (`var book`) | 不可变状态 (`final book`) |
| **访问方式** | `ReadBook.book` | `ref.watch(readBookProvider).book` |
| **更新方式** | `ReadBook.book = newBook` | `state = state.copyWith(book: newBook)` |
| **线程安全** | 需要手动处理 | Riverpod 自动处理 |
| **依赖注入** | 无 | 通过 provider 注入 |
| **测试友好** | 较难 mock | 易于测试和 mock |

---

## 🔧 在 book.dart 中使用 ReadBook

### 问题场景

在 `Book.delete()` 方法中，需要检查并清除当前阅读的书籍：

```dart
// 原项目逻辑
fun delete() {
    if (ReadBook.book?.bookUrl == bookUrl) {
        ReadBook.book = null
    }
    appDb.bookDao.delete(this)
}
```

### Flutter 实现挑战

❌ **无法直接在实体类中访问 provider**
- `Book` 是数据实体类
- Riverpod provider 需要在 Widget 树或 Notifier 中访问
- 实体类不应该依赖 UI 层的状态管理

### 解决方案

✅ **在调用处处理阅读状态清除**

```dart
// book.dart - 实体类方法
@Deprecated('Use BookDao.delete() instead')
Future<void> delete() async {
  try {
    // TODO: 在 UI 层或 Service 层检查并清除当前阅读状态
    // 由于这是实体类方法，无法直接访问 provider
    
    // 删除书籍
    await BookDao.instance.delete(this);
  } catch (e) {
    print('Book.delete - 删除失败: $e');
    rethrow;
  }
}
```

```dart
// UI 层或 Service 层 - 正确的处理方式
Future<void> deleteBook(Book book, WidgetRef ref) async {
  // 1. 检查是否是当前阅读的书籍
  final readBookState = ref.read(readBookProvider);
  if (readBookState.book?.bookUrl == book.bookUrl) {
    // 2. 清除阅读状态
    ref.read(readBookProvider.notifier).closeBook();
  }
  
  // 3. 删除书籍
  await book.delete();
}
```

---

## 📝 使用示例

### 1. 读取当前阅读的书籍

```dart
// ❌ 错误：不能在实体类中直接访问
class Book {
  void someMethod() {
    final currentBook = ReadBook.book; // 编译错误
  }
}

// ✅ 正确：在 Widget 或 Notifier 中访问
class MyWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readBookState = ref.watch(readBookProvider);
    final currentBook = readBookState.book;
    
    return Text(currentBook?.name ?? '未阅读');
  }
}
```

### 2. 更新阅读状态

```dart
// ❌ 错误：不能直接修改
ReadBook.book = newBook; // 编译错误

// ✅ 正确：通过 notifier 更新
ref.read(readBookProvider.notifier).openBook(newBook);
```

### 3. 关闭书籍

```dart
// ✅ 正确方式
ref.read(readBookProvider.notifier).closeBook();
```

---

## 🎯 最佳实践

### 1. 分层职责

| 层级 | 职责 | 示例 |
|------|------|------|
| **Entity** | 数据模型 | `Book`, `BookChapter` |
| **DAO** | 数据库操作 | `BookDao`, `BookChapterDao` |
| **Model/Notifier** | 业务逻辑 + 状态管理 | `ReadBookNotifier` |
| **UI** | 界面展示 + 用户交互 | `ConsumerWidget` |

### 2. 访问规则

- ✅ **UI 层** → 可以访问任何 provider
- ✅ **Notifier** → 可以访问其他 provider（通过 `ref`）
- ❌ **Entity** → 不应访问 provider
- ❌ **DAO** → 不应访问 provider

### 3. 状态清除的正确位置

```dart
// ✅ 推荐：在 Service 层或 UI 层处理
class BookService {
  Future<void> deleteBook(Book book, WidgetRef ref) async {
    // 检查并清除阅读状态
    final readBookState = ref.read(readBookProvider);
    if (readBookState.book?.bookUrl == book.bookUrl) {
      ref.read(readBookProvider.notifier).closeBook();
    }
    
    // 删除书籍
    await BookDao.instance.delete(book);
  }
}

// ✅ 或者在 UI 层处理
class BookListWidget extends ConsumerWidget {
  void _deleteBook(Book book, WidgetRef ref) async {
    // 检查并清除阅读状态
    final readBookState = ref.read(readBookProvider);
    if (readBookState.book?.bookUrl == book.bookUrl) {
      ref.read(readBookProvider.notifier).closeBook();
    }
    
    // 删除书籍
    await book.delete();
    
    // 刷新列表
    ref.invalidate(bookListProvider);
  }
}
```

---

## 📊 总结

### ReadBook 模块位置

| 项目 | 路径 | 模块 |
|------|------|------|
| 原项目 | `app/src/main/java/io/legado/app/model/ReadBook.kt` | **model** |
| Flutter | `lib/models/read_book.dart` | **models** |

### 关键要点

✅ **ReadBook 已完整实现**
- 使用 Riverpod 状态管理
- 提供完整的阅读功能
- 支持章节加载、进度保存等

✅ **架构更优**
- 响应式更新
- 更好的测试性
- 更清晰的职责分离

✅ **使用注意事项**
- 不能在实体类中直接访问 provider
- 需要在 UI 层或 Service 层处理阅读状态
- 遵循分层架构原则

---

## 📝 参考文档

1. [read_book.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/read_book.dart) - Flutter 实现
2. [ReadBook.kt](file://c:/Users/yuyuy/Desktop/legado/legado/app/src/main/java/io/legado/app/model/ReadBook.kt) - 原项目参考
3. [book.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/data/entities/book.dart) - Book 实体类

---

**文档生成时间**: 2026-04-23  
**模块状态**: ✅ **已完整实现**  
**架构模式**: Riverpod StateNotifier  

**🎊 ReadBook 模块说明完成！🎊**
