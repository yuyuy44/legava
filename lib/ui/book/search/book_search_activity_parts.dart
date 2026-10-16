part of 'book_search_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

/// 搜索结果过滤词编辑对话框（对应原项目 showSearchResultFilterDialog）
///
/// 过滤词存在 [PreferKey.searchResultFilter]；保存后立即对当前列表重放过滤。
Future<void> _showSearchResultFilterDialogImpl({
  required _SearchScreenState state,
}) async {
  final controller = TextEditingController(
    text: AppConfig.instance.searchResultFilter,
  );
  final result = await showDialog<bool>(
    context: state.context,
    builder: (ctx) => AlertDialog(
      title: Text('search_result_filter'.getString(ctx)),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 6,
        minLines: 3,
        keyboardType: TextInputType.multiline,
        decoration: InputDecoration(
          hintText: 'search_result_filter_hint'.getString(ctx),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('cancel'.getString(ctx)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text('confirm'.getString(ctx)),
        ),
      ],
    ),
  );
  if (result != true || !state.mounted) {
    controller.dispose();
    return;
  }
  final filter = controller.text.trim();
  controller.dispose();
  AppConfig.instance.searchResultFilter = filter;
  // 对当前列表重放过滤（对应原项目 adapter.setItems(filterSearchResults(...))）
  state._searchResults = filterSearchResults(state._allSearchResults, filter);
  state._requestRebuild();
}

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

/// 搜索进度行：细进度条 + 「已搜索/总数」文本
///
/// 对应原项目 activity_book_search.xml 的 refreshProgressBar + tvSearchProgress，
/// 上游在 SearchActivity 里设置
/// `refreshProgressBar.setDurProgress(searched); tvSearchProgress.text = "$searched/$total"`。
///
/// 单独拆成 ConsumerWidget：只订阅 searchModelProvider 的进度字段，
/// 每个书源搜完只重建这一行，不牵连同屏的结果列表。
class _SearchProgressRow extends ConsumerWidget {
  const _SearchProgressRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(searchModelProvider);
    final searched = state.searchedSourceCount;
    final total = state.totalSourceCount;
    // 总数未知（还没拿到书源列表）时只显示已搜索数，避免 "3/0" 误导
    final text = total > 0 ? '$searched/$total' : '$searched';

    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 2),
      child: Row(
        children: [
          Expanded(
            child: LinearProgressIndicator(
              // 总数未知时用循环动画（对应原项目 maxProgress=0 的未定态）
              value: total > 0 ? (searched / total).clamp(0.0, 1.0) : null,
              minHeight: 2,
            ),
          ),
          const SizedBox(width: 8),
          Text(text, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}
