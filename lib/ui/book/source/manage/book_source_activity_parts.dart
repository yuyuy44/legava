part of 'book_source_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

/// 显示书源操作菜单（对应原项目 BookSourceAdapter.showMenu Line 164-206）
void _showSourceActionsImpl({
  required BuildContext context,
  required BookSourcePart source,
  required BookSourceManageNotifier notifier,
  required BookSourceManageState vmState,
}) {
  final isDefaultSort = vmState.sortType == BookSourceSort.defaultSort;

  unawaited(
    showModalBottomSheet(
      context: context,
      // 修复：将 builder 参数命名为 sheetContext，避免遮蔽外层 context
      // 外层 context 是 _showSourceActions 的 BuildContext 参数（State 的 context），
      // 在 Navigator.pop(sheetContext) 关闭底部菜单后，仍需使用外层 context
      // 调用 showDialog / Navigator.push / context.mounted 等。
      // 若使用 builder: (context) => 会遮蔽外层 context，pop 后 sheet context
      // 已销毁，导致后续 showDialog / Navigator.push 失败（书源无法删除/登录/搜索/调试）。
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 置顶（对应原项目 menu_top，仅在手动排序时显示）
            if (isDefaultSort)
              ListTile(
                leading: const Icon(Icons.vertical_align_top),
                title: Text('to_top'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (vmState.sortAscending) {
                    unawaited(notifier.topSource([source]));
                  } else {
                    unawaited(notifier.bottomSource([source]));
                  }
                },
              ),
            // 置底（对应原项目 menu_bottom，仅在手动排序时显示）
            if (isDefaultSort)
              ListTile(
                leading: const Icon(Icons.vertical_align_bottom),
                title: Text('to_bottom'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (vmState.sortAscending) {
                    unawaited(notifier.bottomSource([source]));
                  } else {
                    unawaited(notifier.topSource([source]));
                  }
                },
              ),
            // 登录（对应原项目 menu_login，仅在 hasLoginUrl 时显示）
            if (source.hasLoginUrl)
              ListTile(
                leading: const Icon(Icons.login),
                title: Text('login'.getString(context)),
                onTap: () {
                  Navigator.pop(sheetContext);
                  // 跳转到书源登录页面（对应原项目 SourceLoginActivity）
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SourceLoginActivity(
                        sourceKey: source.bookSourceUrl,
                        sourceType: 'bookSource',
                      ),
                    ),
                  );
                },
              ),
            // 搜索（对应原项目 menu_search）
            ListTile(
              leading: const Icon(Icons.search),
              title: Text('action_search'.getString(context)),
              onTap: () {
                Navigator.pop(sheetContext);
                // 跳转到搜索页面（对应原项目 SearchActivity + SearchScope）
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SearchScreen(
                      searchScope: SearchScope.fromBookSourcePart(source)
                          .toString(),
                    ),
                  ),
                );
              },
            ),
            // 调试
            ListTile(
              leading: const Icon(Icons.bug_report),
              title: Text('debug'.getString(context)),
              onTap: () {
                Navigator.pop(sheetContext);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => BookSourceDebugScreen(
                      bookSourceUrl: source.bookSourceUrl,
                    ),
                  ),
                );
              },
            ),
            // 删除
            ListTile(
              leading: Icon(
                Icons.delete,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                'action_del'.getString(context),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              onTap: () async {
                Navigator.pop(sheetContext);
                // 对应原项目 BookSourceActivity.del Line 709-716
                // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + bookSource.bookSourceName) ... }
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text('draw'.getString(context)),
                    content: Text(
                      I18nFmt.confirmDeleteWithName(source.bookSourceName),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: Text('no'.getString(context)),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: Text('yes'.getString(context)),
                      ),
                    ],
                  ),
                );

                if (confirmed == true && context.mounted) {
                  await notifier.deleteSources([source]);
                  if (context.mounted) {
                    AppToast.showMessage('deleted'.getString(context));
                  }
                  notifier.removeSourcesFromSelection([source]);
                }
              },
            ),
            // 启用/禁用发现（对应原项目 menu_enable_explore）
            if (source.hasExploreUrl)
              ListTile(
                leading: Icon(
                  source.enabledExplore ? Icons.explore_off : Icons.explore,
                ),
                title: Text(
                  source.enabledExplore
                      ? 'disable_explore'.getString(context)
                      : 'enable_explore'.getString(context),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  unawaited(
                    notifier.enableExploreSources(!source.enabledExplore, [
                      source,
                    ]),
                  );
                },
              ),
          ],
        ),
      ),
    ),
  );
}

/// 显示校验关键词输入对话框（对应原项目 Line 500-523）
///
/// 返回用户输入的校验关键词；[controller] 由调用方创建并在 finally 中 dispose。
Future<String?> _showCheckKeywordDialogImpl({
  required BuildContext context,
  required TextEditingController controller,
  required _BookSourceManageScreenState state,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('search_book_key'.getString(context)),
      content: TextField(
        controller: controller,
        decoration: InputDecoration(
          // 上游弹窗标题是「搜索书名、作者」、hint 是 "search word"；
          // 明确输入的是用于校验搜索规则的关键词，避免误以为是分类。
          hintText: 'check_keyword_hint'.getString(context),
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        // 校验配置按钮（对应原项目 neutralButton(R.string.check_source_config) Line 521）
        TextButton(
          onPressed: () {
            // 对齐上游：校验配置对话框叠在当前弹窗上，关闭后回到
            // 关键词输入框；不能先 pop，否则用户丢失已输入的关键词。
            state._showCheckSourceConfigDialog();
          },
          child: Text('check_config'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () {
            // 上游仅在输入非空时写入关键词配置
            if (controller.text.isNotEmpty) {
              CheckSource.keyword = controller.text;
              unawaited(CheckSource.putConfig());
            }
            Navigator.pop(dialogContext, controller.text);
          },
          child: Text('start_check'.getString(context)),
        ),
      ],
    ),
  );
}

/// 批量删除确认（对应原项目 BookSourceActivity.onClickSelectBarMainAction Line 429-433）
Future<void> _confirmBatchDeleteImpl({
  required BuildContext context,
  required BookSourceManageNotifier notifier,
  required List<BookSourcePart> selectedSources,
}) async {
  if (selectedSources.isEmpty) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('draw'.getString(context)),
      content: Text('del_msg'.getString(context)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('no'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text('yes'.getString(context)),
        ),
      ],
    ),
  );

  if (confirmed == true && context.mounted) {
    await notifier.deleteSources(selectedSources);
    if (!context.mounted) return;
    AppToast.showMessage(I18nFmt.deletedCountSources(selectedSources.length));
    // 只移除已删除项的选择，保留其它筛选下隐藏的跨筛选选择。
    notifier.removeSourcesFromSelection(selectedSources);
  }
}

/// 选中项添加到分组 - 分组名称输入对话框（对应原项目 selectionAddToGroups）
///
/// 返回用户输入的分组名；[controller] 由调用方创建并在 finally 中 dispose。
Future<String?> _showAddToGroupDialogImpl({
  required BuildContext context,
  required TextEditingController controller,
  required BookSourceManageState vmState,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('add_to_group_action'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'input_group_name_hint'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
          // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
          if (vmState.groups.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(),
            Text('existing_groups'.getString(context)),
            Wrap(
              spacing: 8,
              children: vmState.groups.map((group) {
                return ActionChip(
                  label: Text(group),
                  onPressed: () {
                    controller.text = group;
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text('confirm'.getString(context)),
        ),
      ],
    ),
  );
}

/// 选中项从分组移除 - 分组名称输入对话框（对应原项目 selectionRemoveFromGroups）
///
/// 返回用户输入的分组名；[controller] 由调用方创建并在 finally 中 dispose。
Future<String?> _showRemoveFromGroupDialogImpl({
  required BuildContext context,
  required TextEditingController controller,
  required BookSourceManageState vmState,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('remove_from_group'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'input_group_name_hint'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
          // 显示已有分组供选择（对应原项目 editView.setFilterValues(groups.toList())）
          if (vmState.groups.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(),
            Text('existing_groups'.getString(context)),
            Wrap(
              spacing: 8,
              children: vmState.groups.map((group) {
                return ActionChip(
                  label: Text(group),
                  onPressed: () {
                    controller.text = group;
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text('confirm'.getString(context)),
        ),
      ],
    ),
  );
}
