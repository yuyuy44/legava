/// 样式2基础书籍适配器 - 对应原 Android 项目的 style2/BaseBooksAdapter.kt
library;

import 'package:flutter/material.dart';
import '../style1/books/base_books_adapter.dart'
    show BookItem, BaseBooksAdapterCallback;

// 注意：不导出类型，避免与 style1 冲突
// 如需使用 BookItem 和 BaseBooksAdapterCallback，请直接从 style1 导入

/// 样式2基础书籍适配器回调接口（对应原项目 BaseBooksAdapter.CallBack）
abstract class Style2BooksAdapterCallback {
  /// 点击项目（Book 或 BookGroup）
  void onItemClick(dynamic item);

  /// 长按项目（Book 或 BookGroup）
  void onItemLongClick(dynamic item);

  /// 是否有更新（对应原项目 isUpdate）
  bool isUpdate(String bookUrl);

  /// 获取列表项（对应原项目 getItems）
  List<dynamic> getItems();
}

/// 样式2基础书籍适配器（抽象基类）
abstract class BaseBooksAdapter extends StatefulWidget {
  final List<BookItem> books;
  final BaseBooksAdapterCallback callback;

  const BaseBooksAdapter({
    super.key,
    required this.books,
    required this.callback,
  });
}
