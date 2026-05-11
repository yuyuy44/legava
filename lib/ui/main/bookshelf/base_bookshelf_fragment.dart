/// 基础书架 Fragment - 对应原 Android 项目的 BaseBookshelfFragment.kt
library;

import 'package:flutter/material.dart';
import 'style1/books/base_books_adapter.dart';
import 'style1/books/books_fragment.dart' as books_frag;

// 导出 BookshelfStyle 枚举
export 'style1/books/books_fragment.dart' show BookshelfStyle;

/// 基础书架 Fragment 回调接口
abstract class BaseBookshelfFragmentCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);

  /// 搜索
  void search();

  /// 分组编辑
  void editGroup();
}

/// 基础书架 Fragment
class BaseBookshelfFragment extends StatefulWidget {
  final List<BookItem> books;
  final books_frag.BookshelfStyle style;
  final BaseBookshelfFragmentCallback callback;

  const BaseBookshelfFragment({
    super.key,
    required this.books,
    required this.style,
    required this.callback,
  });

  @override
  State<BaseBookshelfFragment> createState() => _BaseBookshelfFragmentState();
}

class _BaseBookshelfFragmentState extends State<BaseBookshelfFragment> {
  @override
  Widget build(BuildContext context) {
    // TODO: 实现完整的 BaseBookshelfFragment 逻辑
    // 对应原项目: BaseBookshelfFragment.kt (10.8KB)
    // 包括：
    // - TabLayout 管理（分组标签）
    // - ViewPager2 / PageView（切换不同分组）
    // - SearchView 集成
    // - 分组编辑对话框
    // - 批量操作功能

    return books_frag.BooksFragment(
      books: widget.books,
      style: widget.style,
      callback: widget.callback,
    );
  }
}
