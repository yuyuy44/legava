/// 样式1书籍 Fragment - 对应原 Android 项目的 style1/books/BooksFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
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

  /// 下拉刷新（更新书籍目录）
  Future<void> onRefresh();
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
  State<BooksFragment> createState() => BooksFragmentState();
}

class BooksFragmentState extends State<BooksFragment> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void gotoTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// 下拉刷新回调
  Future<void> _handleRefresh() async {
    if (widget.callback is BooksFragmentCallback) {
      await (widget.callback as BooksFragmentCallback).onRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.books.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.book, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text('bookshelf_empty'.getString(context),
                style: const TextStyle(fontSize: 18, color: Colors.grey)),
          ],
        ),
      );
    }

    final BaseBooksAdapter adapter;
    if (widget.style == BookshelfStyle.grid) {
      adapter = BooksAdapterGrid(
        books: widget.books,
        callback: widget.callback,
        scrollController: _scrollController,
      );
    } else {
      adapter = BooksAdapterList(
        books: widget.books,
        callback: widget.callback,
        scrollController: _scrollController,
      );
    }

    // 包裹 RefreshIndicator 实现下拉刷新（对应原项目 SwipeRefreshLayout）
    return RefreshIndicator(
      onRefresh: _handleRefresh,
      child: adapter,
    );
  }
}
