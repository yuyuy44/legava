part of 'cache_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

// ===================== 删除全部缓存确认对话框 =====================
// 从 _CacheActivityState 的清空缓存按钮 onPressed 抽出的二次确认 AlertDialog。

AlertDialog _buildDeleteAllCacheConfirmDialog(BuildContext dialogContext) {
  return AlertDialog(
    title: Text('draw'.getString(dialogContext)),
    content: Text('del_msg'.getString(dialogContext)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, false),
        child: Text('no'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, true),
        child: Text('yes'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 缓存下载方式确认对话框 =====================
// 从 _CacheActivityState._startAllCache 抽出的缓存方式选择 AlertDialog
// （对应原项目 sureCacheBook）。

AlertDialog _buildSureCacheBookDialog(BuildContext dialogContext) {
  return AlertDialog(
    title: Text('cache_download'.getString(dialogContext)),
    content: Text('select_cache_method_tip'.getString(dialogContext)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, 'cancel'),
        child: Text('cancel'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, 'after'),
        child: Text('cache_unread'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () => Navigator.pop(dialogContext, 'all'),
        child: Text('cache_all'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 导出类型选择对话框 =====================
// 从 _CacheActivityState._showExportTypeDialog 抽出的导出类型 SimpleDialog
// （对应原项目 showExportTypeConfig）。选中回调交由调用方处理（写入配置 + 关闭 + 刷新）。

SimpleDialog _buildExportTypeDialog({
  required BuildContext dialogContext,
  required ValueChanged<int> onSelect,
}) {
  const exportTypes = ['txt', 'epub'];
  return SimpleDialog(
    title: Text('export_type'.getString(dialogContext)),
    children: exportTypes.asMap().entries.map((entry) {
      return SimpleDialogOption(
        onPressed: () => onSelect(entry.key),
        child: Row(
          children: [
            if (AppConfig.instance.exportType == entry.key)
              const Icon(Icons.check, size: 18),
            if (AppConfig.instance.exportType == entry.key)
              const SizedBox(width: 8),
            Text(entry.value.toUpperCase()),
          ],
        ),
      );
    }).toList(),
  );
}

// ===================== 字符集配置对话框 =====================
// 从 _CacheActivityState._showCharsetConfigDialog 抽出的字符集输入 AlertDialog
// （对应原项目 showCharsetConfig）。确认逻辑交由调用方处理（写入配置 + 关闭 + 刷新）。

AlertDialog _buildCharsetConfigDialog({
  required BuildContext dialogContext,
  required TextEditingController controller,
  required VoidCallback onConfirm,
}) {
  const charsets = ['UTF-8', 'GBK', 'GB2312', 'BIG5'];
  return AlertDialog(
    title: Text('set_charset'.getString(dialogContext)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'charset_name'.getString(dialogContext),
            labelText: 'charset'.getString(dialogContext),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: charsets.map((cs) {
            return ActionChip(
              label: Text(cs),
              onPressed: () {
                controller.text = cs;
              },
            );
          }).toList(),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: Text('cancel'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: onConfirm,
        child: Text('confirm'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 导出文件名配置对话框 =====================
// 从 _CacheActivityState._showExportFileNameDialog 抽出的文件名输入 AlertDialog
// （对应原项目 alertExportFileName）。

AlertDialog _buildExportFileNameDialog({
  required BuildContext dialogContext,
  required TextEditingController controller,
}) {
  return AlertDialog(
    title: Text('export_filename'.getString(dialogContext)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('available_vars_name_author'.getString(dialogContext)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'filename_js_script'.getString(dialogContext),
            labelText: 'filename_config'.getString(dialogContext),
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: Text('cancel'.getString(dialogContext)),
      ),
      TextButton(
        onPressed: () {
          AppConfig.instance.bookExportFileName = controller.text;
          Navigator.pop(dialogContext);
        },
        child: Text('confirm'.getString(dialogContext)),
      ),
    ],
  );
}

// ===================== 导出全部对话框 =====================
// 从 _CacheActivityState._showExportAllDialog 抽出的导出全部设置 StatefulBuilder 对话框
// （对应原项目 CacheActivity.exportAll）。可变对话框状态（charset/useReplace/noChapterName）
// 内置于本函数，随 StatefulBuilder 重建；通过 state 访问 ref/mounted。

Future<void> _showExportAllDialogImpl({
  required BuildContext context,
  required String exportType,
  required _CacheActivityState state,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  String charset = AppConfig.instance.exportCharset;
  bool useReplace = AppConfig.instance.exportUseReplace;
  bool noChapterName = AppConfig.instance.exportNoChapterName;
  await showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(
          AppI18n.tFormat('export_all_as_arg', [exportType.toUpperCase()]),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                dense: true,
                title: Text(AppI18n.tFormat('charset_arg', [charset])),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  final selected = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: Text('select_charset'.getString(context)),
                      children: ['UTF-8', 'GBK', 'GB2312', 'BIG5']
                          .map(
                            (cs) => SimpleDialogOption(
                              onPressed: () => Navigator.pop(context, cs),
                              child: Text(cs),
                            ),
                          )
                          .toList(),
                    ),
                  );
                  if (selected != null) {
                    AppConfig.instance.exportCharset = selected;
                    setDialogState(() => charset = selected);
                  }
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text('use_replace_rule'.getString(context)),
                value: useReplace,
                contentPadding: EdgeInsets.zero,
                onChanged: (value) {
                  AppConfig.instance.exportUseReplace = value;
                  setDialogState(() => useReplace = value);
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text('exclude_chapter_name'.getString(context)),
                value: noChapterName,
                contentPadding: EdgeInsets.zero,
                onChanged: (value) {
                  AppConfig.instance.exportNoChapterName = value;
                  setDialogState(() => noChapterName = value);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.folder),
                title: Text('select_folder'.getString(context)),
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  Navigator.pop(dialogContext);
                  final result = await showDialog<String>(
                    context: context,
                    builder: (context) => FilePickerDialog(
                      mode: HandleFileContract.dir,
                      title: 'select_export_dir'.getString(context),
                      callback: _ExportFilePickerCallback((path) {
                        Navigator.pop(context, path);
                      }),
                    ),
                  );
                  if (result != null && state.mounted) {
                    final notifier = state.ref.read(
                      cacheViewModelProvider.notifier,
                    );
                    final exportCompleteMsg = 'export_complete'.getString(state.context);
                    try {
                      await notifier.exportAll(result, exportType);
                      if (!state.mounted) return;
                      messenger.showSnackBar(
                        SnackBar(content: Text(exportCompleteMsg)),
                      );
                    } catch (e) {
                      if (!state.mounted) return;
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_failed_arg', [e]),
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== 选择导出目录对话框 =====================
// 从 _CacheActivityState._selectExportFolder 抽出的目录选择对话框
// （对应原项目 selectExportFolder）。

Future<void> _selectExportFolderImpl({
  required BuildContext context,
  required _CacheActivityState state,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final result = await showDialog<String>(
    context: context,
    builder: (context) => FilePickerDialog(
      mode: HandleFileContract.dir,
      title: 'select_export_dir'.getString(context),
      callback: _ExportFilePickerCallback((path) {
        Navigator.pop(context, path);
      }),
    ),
  );
  if (result != null && state.mounted) {
    AppConfig.instance.exportBookPath = result;
    messenger.showSnackBar(
      SnackBar(
        content: Text(AppI18n.tFormat('export_dir_set_arg', [result])),
      ),
    );
  }
}

// ===================== 导出单本书对话框 =====================
// 从 _CacheActivityState._showExportDialog 抽出的导出设置 StatefulBuilder 对话框
// （对应原项目 CacheActivity.export）。可变对话框状态内置于本函数；通过 state 访问
// ref/mounted，并在启用自定义导出时回调 state._showConfigExportSectionDialog。

Future<void> _showExportDialogImpl({
  required BuildContext context,
  required Book book,
  required String exportType,
  required _CacheActivityState state,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  String charset = AppConfig.instance.exportCharset;
  bool useReplace = AppConfig.instance.exportUseReplace;
  bool noChapterName = AppConfig.instance.exportNoChapterName;
  await showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(
          AppI18n.tFormat('export_book_as_arg', [
            book.name,
            exportType.toUpperCase(),
          ]),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                dense: true,
                title: Text(AppI18n.tFormat('charset_arg', [charset])),
                trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  final selected = await showDialog<String>(
                    context: context,
                    builder: (context) => SimpleDialog(
                      title: Text('select_charset'.getString(context)),
                      children: ['UTF-8', 'GBK', 'GB2312', 'BIG5']
                          .map(
                            (cs) => SimpleDialogOption(
                              onPressed: () => Navigator.pop(context, cs),
                              child: Text(cs),
                            ),
                          )
                          .toList(),
                    ),
                  );
                  if (selected != null) {
                    AppConfig.instance.exportCharset = selected;
                    setDialogState(() => charset = selected);
                  }
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text('use_replace_rule'.getString(context)),
                value: useReplace,
                contentPadding: EdgeInsets.zero,
                onChanged: (value) {
                  AppConfig.instance.exportUseReplace = value;
                  setDialogState(() => useReplace = value);
                },
              ),
              SwitchListTile(
                dense: true,
                title: Text('exclude_chapter_name'.getString(context)),
                value: noChapterName,
                contentPadding: EdgeInsets.zero,
                onChanged: (value) {
                  AppConfig.instance.exportNoChapterName = value;
                  setDialogState(() => noChapterName = value);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.folder),
                title: Text('select_folder'.getString(context)),
                contentPadding: EdgeInsets.zero,
                onTap: () async {
                  Navigator.pop(dialogContext);
                  final result = await showDialog<String>(
                    context: context,
                    builder: (context) => FilePickerDialog(
                      mode: HandleFileContract.dir,
                      title: 'select_export_dir'.getString(context),
                      callback: _ExportFilePickerCallback((path) {
                        Navigator.pop(context, path);
                      }),
                    ),
                  );
                  if (result != null && state.mounted) {
                    AppConfig.instance.exportBookPath = result;
                    if (enableCustomExport()) {
                      unawaited(state._showConfigExportSectionDialog(
                        state.context,
                        book,
                        result,
                      ));
                    } else {
                      final notifier = state.ref.read(
                        cacheViewModelProvider.notifier,
                      );
                      final exportFailedMsg = 'export_failed'.getString(state.context);
                      final outputPath = await notifier.exportBook(
                        book,
                        result,
                        exportType,
                      );
                      if (!state.mounted) return;
                      if (outputPath != null) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              AppI18n.tFormat('export_success_arg', [
                                outputPath,
                              ]),
                            ),
                          ),
                        );
                      } else {
                        messenger.showSnackBar(
                          SnackBar(content: Text(exportFailedMsg)),
                        );
                      }
                    }
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

// ===================== 自定义导出章节范围对话框 =====================
// 从 _CacheActivityState._showConfigExportSectionDialog 抽出的章节范围配置
// StatefulBuilder 对话框（对应原项目 configExportSection）。控制器与可变对话框状态
// 内置于本函数；通过 state 访问 ref/mounted。仅当启用自定义导出且为 EPUB 时调用。

Future<void> _showConfigExportSectionDialogImpl({
  required BuildContext context,
  required Book book,
  required String exportPath,
  required _CacheActivityState state,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  bool isAllExport = false;
  final epubSizeController = TextEditingController(text: '1');
  final scopeController = TextEditingController();
  final fileNameController = TextEditingController(
    text: AppConfig.instance.episodeExportFileName ?? '',
  );
  String? scopeError;
  String? fileNameHelper;
  try {
    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('select_chapter_export'.getString(context)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioGroup<bool>(
                  groupValue: isAllExport,
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() {
                        isAllExport = value;
                        if (value) {
                          scopeError = null;
                        }
                      });
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RadioListTile<bool>(
                        dense: true,
                        title: Text('export_all'.getString(context)),
                        value: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      RadioListTile<bool>(
                        dense: true,
                        title: Text('select_export'.getString(context)),
                        value: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: epubSizeController,
                  enabled: !isAllExport,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'epub_chapter_count'.getString(context),
                    hintText: '1',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: scopeController,
                  enabled: !isAllExport,
                  decoration: InputDecoration(
                    labelText: 'chapter_scope'.getString(context),
                    hintText: isAllExport ? '' : '1-5,8,10-18',
                    errorText: scopeError,
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: fileNameController,
                  enabled: !isAllExport,
                  decoration: InputDecoration(
                    labelText: 'filename_rule'.getString(context),
                    helperText: fileNameHelper,
                    helperMaxLines: 2,
                    isDense: true,
                    suffixIcon: !isAllExport
                        ? IconButton(
                            icon: const Icon(Icons.preview, size: 20),
                            tooltip: 'preview_filename'.getString(context),
                            onPressed: () {
                              final jsStr = fileNameController.text;
                              if (tryParesExportFileName(jsStr) &&
                                  jsStr.isNotEmpty) {
                                final preview = book.getExportFileName(
                                  'epub',
                                  1,
                                  jsStr,
                                );
                                setDialogState(() {
                                  fileNameHelper = AppI18n.tFormat(
                                    'parse_result_arg',
                                    [preview],
                                  );
                                });
                              } else {
                                setDialogState(() {
                                  fileNameHelper = 'Error';
                                });
                              }
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) {},
                ),
                const SizedBox(height: 4),
                Text(
                  'available_vars_name_author_epub_index'.getString(context),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).hintColor,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () async {
                if (isAllExport) {
                  Navigator.pop(dialogContext);
                  final notifier = state.ref.read(
                    cacheViewModelProvider.notifier,
                  );
                  final exportFailedMsg = 'export_failed'.getString(context);
                  try {
                    final outputPath = await notifier.exportBook(
                      book,
                      exportPath,
                      'epub',
                    );
                    if (!state.mounted) return;
                    if (outputPath != null) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('export_success_arg', [
                              outputPath,
                            ]),
                          ),
                        ),
                      );
                    } else {
                      messenger.showSnackBar(
                        SnackBar(content: Text(exportFailedMsg)),
                      );
                    }
                  } catch (e) {
                    if (!state.mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          AppI18n.tFormat('export_failed_arg', [e]),
                        ),
                      ),
                    );
                  }
                  return;
                }
                final epubScope = scopeController.text.trim();
                if (!verificationField(epubScope)) {
                  setDialogState(() {
                    scopeError = 'input_correct_scope'.getString(context);
                  });
                  return;
                }
                final jsStr = fileNameController.text;
                if (jsStr.isNotEmpty && tryParesExportFileName(jsStr)) {
                  AppConfig.instance.episodeExportFileName = jsStr;
                }
                final epubSize =
                    int.tryParse(epubSizeController.text.trim()) ?? 1;
                Navigator.pop(dialogContext);
                final notifier = state.ref.read(
                  cacheViewModelProvider.notifier,
                );
                final exportFailedMsg = 'export_failed'.getString(context);
                try {
                  final outputPath = await notifier.exportBook(
                    book,
                    exportPath,
                    'epub',
                    epubSize: epubSize,
                    epubScope: epubScope,
                  );
                  if (!state.mounted) return;
                  if (outputPath != null) {
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          AppI18n.tFormat('export_success_arg', [outputPath]),
                        ),
                      ),
                    );
                  } else {
                    messenger.showSnackBar(
                      SnackBar(content: Text(exportFailedMsg)),
                    );
                  }
                } catch (e) {
                  if (!state.mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        AppI18n.tFormat('export_failed_arg', [e]),
                      ),
                    ),
                  );
                }
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  } finally {
    epubSizeController.dispose();
    scopeController.dispose();
    fileNameController.dispose();
  }
}
