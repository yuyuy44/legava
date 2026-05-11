/// 样式2网格书籍适配器 - 对应原 Android 项目的 style2/BooksAdapterGrid.kt
library;

import '../style1/books/books_adapter_grid.dart' as style1_grid;

// 注意：不导出类型，避免与 style1 冲突

/// 样式2网格书籍适配器
///
/// 注意：当前实现与 style1 相同，如需差异化可在此扩展
class BooksAdapterGrid extends style1_grid.BooksAdapterGrid {
  const BooksAdapterGrid({
    super.key,
    required super.books,
    required super.callback,
  });
}
