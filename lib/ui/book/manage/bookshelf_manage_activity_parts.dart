part of 'bookshelf_manage_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 BookshelfManageActivity 中的内联 showDialog/StatefulBuilder/AlertDialog 块，
// 抽成同一 library 的顶层私有函数 (part of)，减少母文件行数。
// 约定：跨 await 的 context 统一用 state.context / state.mounted 以规避
// use_build_context_synchronously；StatefulBuilder 的局部状态 (setDialogState) 内置。

/// 批量删除确认（对应原项目 alertDelSelection，带"删除原文件"选项）
Future<void> _confirmDeleteBooksImpl({
  required _BookshelfManageActivityState state,
  required List<Book> books,
}) async {
  // 检查是否有本地书籍
  final hasLocalBook = books.any((book) => book.isLocal);
  bool deleteOriginal = LocalConfig.deleteBookOriginal;

  final confirmed = await showDialog<bool>(
    context: state.context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text('delete'.getString(dialogContext)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppI18n.tFormat('confirm_delete_count_arg', [books.length])),
            // 对于本地书籍显示"删除原文件"选项（对应原项目 Line 325-341）
            if (hasLocalBook)
              CheckboxListTile(
                value: deleteOriginal,
                title: Text('delete_original_file'.getString(dialogContext)),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (value) {
                  setDialogState(() {
                    deleteOriginal = value ?? false;
                  });
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () {
              // 保存删除原文件选项（对应原项目 Line 338）
              if (hasLocalBook) {
                LocalConfig.deleteBookOriginal = deleteOriginal;
              }
              Navigator.pop(dialogContext, true);
            },
            child: Text('confirm'.getString(dialogContext)),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) return;
  await state._vm.deleteBooks(
    books,
    deleteOriginal: hasLocalBook ? LocalConfig.deleteBookOriginal : false,
  );
  state._vm.setSelectAll(false, state._displayBooks);
  // 删除后刷新书架
  if (state.mounted) {
    unawaited(state.ref.read(bookshelfViewModelProvider.notifier).loadBooks());
  }
}

/// 单本书删除确认（对应原项目 deleteBook Line 375-404）
Future<void> _confirmDeleteBookImpl({
  required _BookshelfManageActivityState state,
  required Book book,
}) async {
  bool deleteOriginal = LocalConfig.deleteBookOriginal;

  final confirmed = await showDialog<bool>(
    context: state.context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text('delete'.getString(dialogContext)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppI18n.tFormat('confirm_delete_book_arg', [book.name])),
            // 对于本地书籍显示"删除原文件"选项（对应原项目 Line 382-396）
            if (book.isLocal)
              CheckboxListTile(
                value: deleteOriginal,
                title: Text('delete_original_file'.getString(dialogContext)),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (value) {
                  setDialogState(() {
                    deleteOriginal = value ?? false;
                  });
                },
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () {
              // 保存删除原文件选项（对应原项目 Line 399-401）
              if (book.isLocal) {
                LocalConfig.deleteBookOriginal = deleteOriginal;
              }
              Navigator.pop(dialogContext, true);
            },
            child: Text('confirm'.getString(dialogContext)),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) return;
  await state._vm.deleteBook(
    book,
    deleteOriginal: book.isLocal ? LocalConfig.deleteBookOriginal : false,
  );
  // 删除后刷新书架
  if (state.mounted) {
    unawaited(state.ref.read(bookshelfViewModelProvider.notifier).loadBooks());
  }
}
