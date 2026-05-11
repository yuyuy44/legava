/// 样式1基础书籍适配器 - 对应原 Android 项目的 style1/books/BaseBooksAdapter.kt
library;

import 'package:flutter/material.dart';

/// 书籍项数据模型
class BookItem {
  final String bookUrl;
  final String name;
  final String author;
  final String? coverUrl;
  final int durChapterIndex;
  final int totalChapterNum;
  final bool isLocal;

  const BookItem({
    required this.bookUrl,
    required this.name,
    required this.author,
    this.coverUrl,
    this.durChapterIndex = 0,
    this.totalChapterNum = 0,
    this.isLocal = false,
  });
}

/// 样式1基础书籍适配器回调接口
abstract class BaseBooksAdapterCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);
}

/// 样式1基础书籍适配器（抽象基类）
abstract class BaseBooksAdapter extends StatefulWidget {
  final List<BookItem> books;
  final BaseBooksAdapterCallback callback;

  const BaseBooksAdapter({
    super.key,
    required this.books,
    required this.callback,
  });
}
