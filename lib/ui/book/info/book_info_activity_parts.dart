part of 'book_info_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。

// ===================== 封面大图预览（长按封面） =====================
// 从 _BookInfoActivityState._buildArcHeader 内联 onLongPress 抽出的 PhotoDialog 预览弹窗
// （对应原项目 ivCover.setOnLongClickListener → PhotoDialog）。

void _showCoverPreviewImpl(
  BuildContext context,
  String coverUrl,
  String? sourceOrigin,
) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) =>
          PhotoDialog(src: coverUrl, sourceOrigin: sourceOrigin),
    ),
  );
}

// ===================== 上传确认弹窗（menu_upload） =====================
// 从 _BookInfoActivityState._handleMenuAction 'upload' 分支抽出的确认对话框。

Future<bool?> _confirmUploadImpl(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('dialog_title'.getString(context)),
      content: Text('confirm_upload'.getString(context)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text('confirm'.getString(context)),
        ),
      ],
    ),
  );
}

// ===================== 日志弹窗（menu_log） =====================
// 从 _BookInfoActivityState._handleMenuAction 'log' 分支抽出的日志对话框
// （独立 AppLogDialog 的一行委托）。

void _showAppLogImpl(BuildContext context) {
  unawaited(
    showDialog(context: context, builder: (context) => const AppLogDialog()),
  );
}

// ===================== 上传中加载弹窗 =====================
// 从 _BookInfoActivityState._uploadBook 抽出的加载中对话框（非阻塞，由调用方后续 pop）。

Future<void> _showUploadingDialogImpl(BuildContext context) async {
  unawaited(
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    AppI18n.t('uploading'),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// ===================== 换封面对话框 =====================
// 从 _BookInfoActivityState._changeCover 抽出的 ChangeCoverDialog（对应原项目 coverChangeTo）。
// onCoverSelected 需访问 State 的 _coverKey/_blurKey/ref/mounted，故通过 state 传入。

void _showChangeCoverDialogImpl({
  required BuildContext context,
  required Book book,
  required _BookInfoActivityState state,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => ChangeCoverDialog(
        bookName: book.name,
        bookAuthor: book.author,
        onCoverSelected: (coverUrl) async {
          if (!state.mounted) return;
          await state.ref
              .read(bookInfoViewModelProvider.notifier)
              .updateCover(coverUrl);
          if (!state.mounted) return;
          await Future.wait([
            state._coverKey.currentState?.reload() ?? Future<void>.value(),
            state._blurKey.currentState?.reload() ?? Future<void>.value(),
          ]);
        },
      ),
    ),
  );
}

// ===================== 分享二维码对话框 =====================
// 从 _BookInfoActivityState._showShareQrDialog 抽出的二维码分享对话框
// （对应原项目 shareWithQr）。可变局部量 qrKey 内置于本函数；通过 state 访问 mounted。

Future<void> _showShareQrDialogImpl({
  required BuildContext context,
  required String data,
  required String title,
  required _BookInfoActivityState state,
}) async {
  final qrKey = GlobalKey();
  await showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('share'.getString(dialogContext)),
      content: SizedBox(
        width: 200,
        height: 200,
        child: RepaintBoundary(
          key: qrKey,
          child: PrettyQrView.data(
            data: data,
            decoration: const PrettyQrDecoration(
              shape: PrettyQrSmoothSymbol(roundFactor: 0),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text('close'.getString(dialogContext)),
        ),
        TextButton(
          onPressed: () async {
            final navigator = Navigator.of(dialogContext);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await SharePlus.instance.share(
                ShareParams(text: data, title: title),
              );
              if (!state.mounted) return;
              navigator.pop();
            } catch (e) {
              if (!state.mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(AppI18n.tFormat('share_failed_with_arg', [e])),
                ),
              );
            }
          },
          child: Text('share_text'.getString(dialogContext)),
        ),
        TextButton(
          onPressed: () async {
            final navigator = Navigator.of(dialogContext);
            final messenger = ScaffoldMessenger.of(context);
            try {
              final boundary =
                  qrKey.currentContext?.findRenderObject()
                      as RenderRepaintBoundary?;
              if (boundary == null) {
                if (!state.mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('cannot_generate_qr'))),
                );
                return;
              }
              final image = await boundary.toImage(pixelRatio: 3.0);
              final byteData = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final pngBytes = byteData?.buffer.asUint8List();
              if (pngBytes == null || pngBytes.isEmpty) {
                if (!state.mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('text_too_long_for_qr'))),
                );
                return;
              }
              final tempDir = await getTemporaryDirectory();
              final file = File('${tempDir.path}/qr.png');
              await file.writeAsBytes(pngBytes);
              await SharePlus.instance.share(
                ShareParams(
                  files: [XFile(file.path)],
                  text: data,
                  subject: title,
                ),
              );
              if (!state.mounted) return;
              navigator.pop();
            } catch (e) {
              if (!state.mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(AppI18n.tFormat('share_failed_with_arg', [e])),
                ),
              );
            }
          },
          child: Text('share_qr'.getString(dialogContext)),
        ),
      ],
    ),
  );
}

// ===================== 设置源变量对话框 =====================
// 从 _BookInfoActivityState._setSourceVariable 抽出的 VariableDialog
// （对应原项目 menu_set_source_variable）。通过 state 访问 ref。

void _showSourceVariableDialogImpl({
  required BuildContext context,
  required _BookInfoActivityState state,
}) {
  final source = state.ref.read(bookInfoViewModelProvider).bookSource;
  if (source == null) return;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: 'set_source_variable'.getString(context),
        variableKey: source.bookSourceUrl,
        variable: source.getVariable(),
        comment: source.getDisplayVariableComment(
          'source_variable_js_hint'.getString(context),
        ),
        callback: _SourceVariableCallback(state.ref),
      ),
    ),
  );
}

// ===================== 设置书籍变量对话框 =====================
// 从 _BookInfoActivityState._setBookVariable 抽出的 VariableDialog
// （对应原项目 menu_set_book_variable）。通过 state 访问 ref。

void _setBookVariableDialogImpl({
  required BuildContext context,
  required _BookInfoActivityState state,
  required Book book,
}) {
  final source = state.ref.read(bookInfoViewModelProvider).bookSource;
  if (source == null) return;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: 'set_book_variable'.getString(context),
        variableKey: book.bookUrl,
        variable: book.getCustomVariable(),
        comment: source.getDisplayVariableComment(
          'book_variable_js_hint'.getString(context),
        ),
        callback: _BookVariableCallback(state.ref, book),
      ),
    ),
  );
}

// ===================== WebFile 下载选择 BottomSheet =====================
// 从 _BookInfoActivityState._showWebFileDownloadAlert 抽出的下载导入选择底部弹窗。
// 通过 state 访问 ref/webFiles，并回调 state._handleWebFileSelect。

Future<void> _showWebFileDownloadAlertImpl({
  required BuildContext context,
  required _BookInfoActivityState state,
  void Function(Book)? onClick,
}) async {
  final webFiles = state.ref.read(bookInfoViewModelProvider).webFiles;
  if (webFiles.isEmpty) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('unknown_error'.getString(context))));
    return;
  }
  await showModalBottomSheet(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'download_and_import_file_action'.getString(context),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Divider(height: 1),
          ...webFiles.map(
            (webFile) => ListTile(
              title: Text(webFile.name),
              onTap: () {
                Navigator.of(sheetContext).pop();
                unawaited(
                  state._handleWebFileSelect(webFile, onClick: onClick),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

// ===================== 不支持文件类型提示弹窗 =====================
// 从 _BookInfoActivityState._handleWebFileSelect else 分支抽出的提示对话框
// （对应原项目 alert）。通过 state 访问 ref/mounted；跨 await 的 context 改用 state.context。

Future<void> _showUnsupportedFileDialogImpl(
  BuildContext context,
  WebFile webFile,
  _BookInfoActivityState state,
) async {
  await showDialog(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('draw'.getString(context)),
      content: Text(
        AppI18n.tFormat('unsupported_file_type_with_name', [webFile.name]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text('no'.getString(context)),
        ),
        TextButton(
          onPressed: () async {
            Navigator.of(dialogContext).pop();
            await state.ref
                .read(bookInfoViewModelProvider.notifier)
                .importOrDownloadWebFile<String>(
                  webFile,
                  success: (filePath) async {
                    final result = await OpenFile.open(filePath);
                    if (!state.mounted) return;
                    if (result.type != ResultType.done) {
                      ScaffoldMessenger.of(state.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppI18n.tFormat('open_failed_with_arg', [
                              result.message,
                            ]),
                          ),
                        ),
                      );
                    }
                  },
                );
          },
          child: Text('open_fun'.getString(context)),
        ),
      ],
    ),
  );
}

// ===================== 解压后选择书籍 BottomSheet =====================
// 从 _BookInfoActivityState._showDecompressFileImportAlert 抽出的条目选择底部弹窗。
// 通过 state 访问 ref。

Future<void> _showDecompressFileImportAlertImpl({
  required BuildContext context,
  required _BookInfoActivityState state,
  required String archiveFilePath,
  required List<String> fileNames,
  void Function(Book)? onSuccess,
}) async {
  if (fileNames.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('no_archive_entries'.getString(context))),
    );
    return;
  }
  await showModalBottomSheet(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'import_select_book'.getString(context),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Divider(height: 1),
          ...fileNames.map(
            (name) => ListTile(
              title: Text(name),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await state.ref
                    .read(bookInfoViewModelProvider.notifier)
                    .importArchiveBook(
                      archiveFilePath,
                      name,
                      success: (book) => onSuccess?.call(book),
                    );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

// ===================== 分组选择对话框 =====================
// 从 _BookInfoActivityState._changeGroup 抽出的 GroupSelectDialog
// （对应原项目 tvChangeGroup）。返回选中的分组 id。

Future<int?> _showGroupSelectDialogImpl(BuildContext context, Book book) {
  return showDialog<int>(
    context: context,
    builder: (context) => GroupSelectDialog(groupId: book.group),
  );
}

// ===================== 删除确认对话框 =====================
// 从 _BookInfoActivityState._confirmDelete 抽出的删除确认对话框
// （对应原项目 deleteBook）。可变对话框状态（deleteOriginal）内置于本函数；
// 通过 state 访问 ref/mounted；跨 await 的 context 改用 state.context。

Future<void> _confirmDeleteImpl({
  required BuildContext context,
  required Book book,
  required _BookInfoActivityState state,
}) async {
  if (LocalConfig.bookInfoDeleteAlert) {
    // 显示确认对话框（带删除原文件选项）
    bool deleteOriginal = LocalConfig.deleteBookOriginal;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('sure_del'.getString(context)),
              // 对于本地书籍显示"同时删除原文件"选项（对应原项目 Line 586-596）
              if (book.isLocal)
                CheckboxListTile(
                  value: deleteOriginal,
                  title: Text('delete_original_file'.getString(context)),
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
              onPressed: () => Navigator.pop(context, false),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                // 保存删除原文件选项（对应原项目 Line 606-608）
                if (book.isLocal) {
                  LocalConfig.deleteBookOriginal = deleteOriginal;
                }
                Navigator.pop(context, true);
              },
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && state.mounted) {
      await state.ref
          .read(bookInfoViewModelProvider.notifier)
          .deleteBook(
            deleteOriginal: book.isLocal && LocalConfig.deleteBookOriginal,
          );
      if (state.mounted) {
        // 对应原项目 BookInfoActivity.kt:611-612 setResult(RESULT_OK); finish()
        // 传递 true 让调用方（书架）刷新
        Navigator.pop(state.context, true);
        ScaffoldMessenger.of(
          state.context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('deleted'))));
      }
    }
  } else {
    // 不显示确认提示，直接删除（对应原项目 Line 614-617）
    await state.ref
        .read(bookInfoViewModelProvider.notifier)
        .deleteBook(
          deleteOriginal: book.isLocal && LocalConfig.deleteBookOriginal,
        );
    if (state.mounted) {
      // 对应原项目 setResult(RESULT_OK); finish()
      Navigator.pop(state.context, true);
      ScaffoldMessenger.of(
        state.context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('deleted'))));
    }
  }
}

// ===================== 换源对话框 =====================
// 从 _BookInfoActivityState._changeSource 抽出的 ChangeSourceDialog。

void _showChangeSourceDialogImpl({
  required BuildContext context,
  required Book book,
}) {
  unawaited(
    showDialog(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: book),
    ),
  );
}
