/// 样式1书籍 Fragment - 对应原 Android 项目的 style1/books/BooksFragment.kt
library;

import 'package:flutter/material.dart';
import 'base_books_adapter.dart';
import 'books_adapter_grid.dart';
import 'books_adapter_list.dart';

/// 书架展示样式枚举
enum BookshelfStyle {
  grid, // 网格视图
  list, // 列表视图
}

/// 样式1书籍 Fragment 回调接口
abstract class BooksFragmentCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);
}

/// 样式1书籍 Fragment
class BooksFragment extends StatefulWidget {
  final List<BookItem> books;
  final BookshelfStyle style;
  final dynamic callback; // 使用 dynamic 以支持多种回调类型

  const BooksFragment({
    super.key,
    required this.books,
    required this.style,
    required this.callback,
  });

  @override
  State<BooksFragment> createState() => _BooksFragmentState();
}

class _BooksFragmentState extends State<BooksFragment> {
  @override
  Widget build(BuildContext context) {
    if (widget.books.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.book, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('暂无书籍', style: TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    // 根据样式选择适配器
    final BaseBooksAdapter adapter;
    if (widget.style == BookshelfStyle.grid) {
      adapter = BooksAdapterGrid(
        books: widget.books,
        callback: widget.callback,
      );
    } else {
      adapter = BooksAdapterList(
        books: widget.books,
        callback: widget.callback,
      );
    }

    return adapter;
  }
}
