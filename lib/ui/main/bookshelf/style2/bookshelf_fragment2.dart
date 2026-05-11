/// 样式2书架 Fragment - 对应原 Android 项目的 style2/BookshelfFragment2.kt
library;

import 'package:flutter/material.dart';
import '../style1/books/books_fragment.dart';
import '../style1/books/base_books_adapter.dart';

/// 样式2书架 Fragment 回调接口
abstract class BookshelfFragment2Callback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);

  /// 搜索
  void search();

  /// 分组编辑
  void editGroup();
}

/// 样式2书架 Fragment
class BookshelfFragment2 extends StatefulWidget {
  final List<BookItem> books;
  final BookshelfStyle style;
  final BookshelfFragment2Callback callback;

  const BookshelfFragment2({
    super.key,
    required this.books,
    required this.style,
    required this.callback,
  });

  @override
  State<BookshelfFragment2> createState() => _BookshelfFragment2State();
}

class _BookshelfFragment2State extends State<BookshelfFragment2> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: widget.callback.search,
          ),
          // 更多菜单
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'edit_group':
                  widget.callback.editGroup();
                  break;
                case 'change_style':
                  // TODO: 切换展示样式
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'edit_group', child: Text('编辑分组')),
              const PopupMenuItem(value: 'change_style', child: Text('切换样式')),
            ],
          ),
        ],
      ),
      body: BooksFragment(
        books: widget.books,
        style: widget.style,
        callback: widget.callback,
      ),
    );
  }
}
