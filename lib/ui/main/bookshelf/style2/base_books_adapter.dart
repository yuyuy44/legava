/// 样式2基础书籍适配器 - 对应原 Android 项目的 style2/BaseBooksAdapter.kt
library;

import 'package:material_ui/material_ui.dart';

import '../style1/books/base_books_adapter.dart'
    show BookItem, BaseBooksAdapterCallback;

// 注意：不导出类型，避免与 style1 冲突
// 如需使用 BookItem 和 BaseBooksAdapterCallback，请直接从 style1 导入

/// 样式2基础书籍适配器（抽象基类）
///
/// 回调沿用 style1 的 BaseBooksAdapterCallback（见上方 import），
/// 本文件不再重复声明一份同构接口。
abstract class BaseBooksAdapter extends StatefulWidget {
  final List<BookItem> books;
  final BaseBooksAdapterCallback callback;

  const BaseBooksAdapter({
    super.key,
    required this.books,
    required this.callback,
  });
}
