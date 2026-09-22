part of 'book_search_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

/// 搜索结束空结果提示对话框（对应原项目 searchFinishLiveData.observe Line 437-457）
void _showEmptyResultDialogImpl({
  required BuildContext context,
  required String message,
  required VoidCallback onConfirm,
}) {
  unawaited(showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('search_result_empty'.getString(context)),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('no'.getString(context)),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            onConfirm();
          },
          child: Text('yes'.getString(context)),
        ),
      ],
    ),
  ));
}

/// 清空搜索历史对话框（对应原项目 clearAllHistory）
Future<void> _clearHistoryImpl({
  required BuildContext context,
  required _SearchScreenState state,
}) async {
  unawaited(showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('clear_history'.getString(context)),
      content: Text('sure_clear_search_history'.getString(context)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () async {
            // 捕获 navigator，避免在 await 之后使用 context（对应原项目 final navigator = Navigator.of(context)）
            final navigator = Navigator.of(context);
            try {
              // 从数据库删除所有搜索历史
              await appDb.searchKeywordDao.deleteAll();
              if (state.mounted) {
                state._searchHistory.clear();
                state._requestRebuild();
                navigator.pop();
              }
            } catch (e) {
              debugPrint('清除搜索历史失败: $e');
              if (state.mounted) {
                navigator.pop();
              }
            }
          },
          child: Text('clear'.getString(context)),
        ),
      ],
    ),
  ));
}
