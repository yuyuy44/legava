part of 'book_source_activity.dart';

/// 本地文件导入（对应原项目 importDoc Line 111-115）
///
/// `.js` 文件为单文件 JS 书源（对应上游 js 文件进入导入流程），
/// 读取后直接走 JsSourceUpsert 保存；其余走声明式导入对话框。
Future<void> _importFromLocalFile(BuildContext context) async {
  try {
    // 使用 file_selector 选择文件（对应原项目 HandleFileContract）
    final typeGroup = XTypeGroup(
      label: 'book_source_file'.getString(context),
      extensions: ['txt', 'json', 'js'],
    );
    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null) return;

    if (!context.mounted) return;

    // JS 单文件书源：直接保存（对应上游 js 导入流程）
    if (file.path.toLowerCase().endsWith('.js')) {
      await _importJsSourceFile(context, file.path);
      return;
    }

    // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(uri.toString()))）
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: file.path),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppToast.constrainedMessage(I18nFmt.selectFileFailedArg(e)),
      ),
    );
  }
}

/// 导入本地 JS 单文件书源文件（对应上游 js 文件导入）
Future<void> _importJsSourceFile(BuildContext context, String path) async {
  try {
    final text = await File(path).readAsString();
    final source = await JsSourceUpsert.save(text);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppToast.constrainedMessage(AppI18n.t('import_success')),
      ),
    );
    // 导入后进入 JS 编辑页（对应上游导入后直接编辑）
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => JsSourceEditPage(sourceUrl: source.bookSourceUrl),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: AppToast.constrainedMessage(e.toString())),
    );
  }
}

/// 二维码导入（对应原项目 qrResult.launch Line 107-110）
Future<void> _importFromQrCode(BuildContext context) async {
  try {
    final result = await QrCodeResult.launch(context);
    if (result == null || result.isEmpty) return;

    if (!context.mounted) return;

    // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(it))）
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: result),
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(I18nFmt.scanQrFailedArg(e))));
  }
}

/// 显示导入书源对话框（对应原项目 showImportDialog Line 587-615）
Future<void> _showImportDialog(BuildContext context) async {
  final url = await showDialog<String>(
    context: context,
    builder: (dialogContext) => ImportUrlDialog(
      title: AppI18n.t('import_book_source'),
      hintText: AppI18n.t('input_book_source_url_json'),
      cacheKey: 'bookSourceRecordKey',
    ),
  );

  if (url != null && url.isNotEmpty && context.mounted) {
    // 显示导入对话框
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => ImportBookSourceDialog(source: url),
      ),
    );
  }
}

/// 导出选中书源到文件（对应原项目 menu_export_selection Line 468-483）
Future<void> _exportSelectionToFile(
  BuildContext context,
  BookSourceManageNotifier notifier,
  BookSourceManageState state,
) async {
  if (state.visibleSelectedSources.isEmpty) {
    if (!context.mounted) return;
    AppToast.showMessage('please_select_book_source'.getString(context));
    return;
  }

  try {
    // 保存到临时文件
    final filePath = await notifier.saveSelectedToFile();
    if (filePath == null || !context.mounted) {
      if (context.mounted) {
        AppToast.showMessage('export_failed'.getString(context));
      }
      return;
    }

    // 读取 JSON 内容
    final file = File(filePath);
    final jsonContent = await file.readAsString();

    // 桌面弹保存对话框；移动端写入导出目录（与「分享选中」语义区分）。
    final savedPath = await saveExportText(
      content: jsonContent,
      suggestedName: 'bookSource.json',
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (savedPath == null || !context.mounted) return; // 用户取消
    if (Platform.isAndroid || Platform.isIOS) {
      // 移动端没有保存对话框，必须把落盘路径告诉用户
      AppToast.showMessage(I18nFmt.exportSuccessPathArg(savedPath));
    } else {
      AppToast.showMessage(
        I18nFmt.exportedCountSources(state.visibleSelectedSources.length),
      );
    }
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(I18nFmt.exportFailedArg(e))));
  }
}

/// 分享选中书源（对应原项目 menu_share_source Line 484-491）
Future<void> _shareSelection(
  BuildContext context,
  BookSourceManageNotifier notifier,
  BookSourceManageState state,
) async {
  if (state.visibleSelectedSources.isEmpty) {
    if (!context.mounted) return;
    AppToast.showMessage('please_select_book_source'.getString(context));
    return;
  }

  try {
    // 保存到临时文件
    final filePath = await notifier.saveSelectedToFile();
    if (filePath == null || !context.mounted) return;

    // 使用 share_plus 分享文件（对应原项目 share(it)）
    final result = SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        text: 'book_source_share'.getString(context),
      ),
    );

    // share_plus 返回 ShareResult
    await result;
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(I18nFmt.shareFailedArg(e))));
  }
}

/// 导出选中书源为分享口令并复制到剪贴板（B#6 分享口令体系）
///
/// 对每个选中的书源，使用 [SourceSharePassphrase.encode] 将其 URL 编码为口令，
/// 多个口令以换行符分隔后复制到剪贴板。
///
/// 有效期由用户选择（对应上游 sourceSharePassphraseButton 的有效期选择），
/// 0 表示永久有效；文案走 i18n（曾硬编码中文）。
Future<void> _exportPassphraseSelection(
  BuildContext context,
  BookSourceManageNotifier notifier,
  BookSourceManageState state,
) async {
  final selectedSources = state.visibleSelectedSources;
  if (selectedSources.isEmpty) {
    if (!context.mounted) return;
    AppToast.showMessage('please_select_book_source'.getString(context));
    return;
  }

  // 有效期选择（对应上游有效期选择对话框）
  final expiryDays = await showDialog<int>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: Text('share_passphrase'.getString(dialogContext)),
      children: [
        for (final days in const [1, 7, 30, 365, 0])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, days),
            child: Text(
              days == 0
                  ? 'share_passphrase_forever'.getString(dialogContext)
                  : I18nFmt.sharePassphraseDaysArg(days),
            ),
          ),
      ],
    ),
  );
  if (expiryDays == null || !context.mounted) return;

  final passphrases = <String>[];
  var hasUnsafe = false;

  for (final source in selectedSources) {
    final url = source.bookSourceUrl;
    if (url.isEmpty) continue;
    try {
      final passphrase = SourceSharePassphrase.encode(
        url,
        SharePassphraseType.bookSource,
        expiryDays,
      );
      passphrases.add(passphrase);
    } catch (_) {
      hasUnsafe = true;
    }
  }

  if (passphrases.isEmpty) {
    if (!context.mounted) return;
    AppToast.showMessage('share_passphrase_unsafe'.getString(context));
    return;
  }

  await Clipboard.setData(ClipboardData(text: passphrases.join('\n')));

  if (!context.mounted) return;
  final message = hasUnsafe
      ? AppI18n.t('share_passphrase_partial_copied')
      : AppI18n.t('share_passphrase_copied');
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: AppToast.constrainedMessage(message)));
}
