part of 'book_source_edit_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 BookSourceEditActivity 中的内联 showDialog/AlertDialog 块，抽成同一 library 的
// 顶层私有函数 (part of)，减少母文件行数。
// 约定：跨 await 的 context 一律直接用 state.context，使分析器将 state.context 与
// state.mounted 关联以规避 use_build_context_synchronously；mounted 检查用 state.mounted。

/// 二维码分享（对应原项目 menu_share_qr）
void _shareSourceQrImpl({
  required _BookSourceEditActivityState state,
  required BookSourceEditViewModel notifier,
}) {
  try {
    final source = notifier.buildCurrentSource();
    final jsonStr = jsonEncode(source.toJson());

    final qrKey = GlobalKey();

    unawaited(showDialog(
      context: state.context,
      builder: (dialogContext) => AlertDialog(
        title: Text('book_source_qr'.getString(state.context)),
        content: SizedBox(
          width: 200,
          height: 200,
          child: RepaintBoundary(
            key: qrKey,
            child: PrettyQrView.data(
              data: jsonStr,
              decoration: const PrettyQrDecoration(
                shape: PrettyQrSmoothSymbol(roundFactor: 0),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('close'.getString(state.context)),
          ),
          TextButton(
            onPressed: () async {
              final navigator = Navigator.of(dialogContext);
              final messenger = ScaffoldMessenger.of(state.context);
              try {
                final boundary =
                    qrKey.currentContext?.findRenderObject()
                        as RenderRepaintBoundary?;
                if (boundary == null) {
                  if (!state.mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        'cannot_generate_qr'.getString(state.context),
                      ),
                    ),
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
                    SnackBar(
                      content: Text(
                        'qr_image_generate_failed'.getString(state.context),
                      ),
                    ),
                  );
                  return;
                }
                final tempDir = await getTemporaryDirectory();
                final file = File('${tempDir.path}/qr_code.png');
                await file.writeAsBytes(pngBytes);
                await SharePlus.instance.share(
                  ShareParams(
                    files: [XFile(file.path)],
                    subject: source.bookSourceName,
                  ),
                );
                if (!state.mounted) return;
                navigator.pop();
              } catch (e) {
                if (!state.mounted) return;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(AppI18n.tFormat('share_failed_arg', [e])),
                  ),
                );
              }
            },
            child: Text('share'.getString(state.context)),
          ),
        ],
      ),
    ));
  } catch (e) {
    if (!state.mounted) return;
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(content: Text(AppI18n.tFormat('generate_qr_failed_arg', [e]))),
    );
  }
}

/// 退出确认对话框（对应原项目 onBackPressed -> AlertDialog exit）
Future<void> _showExitConfirmDialogImpl({
  required _BookSourceEditActivityState state,
}) async {
  final result = await showDialog<bool>(
    context: state.context,
    builder: (context) => AlertDialog(
      title: Text(AppI18n.t('exit')),
      content: Text(AppI18n.t('exit_no_save')),
      actions: [
        // negativeButton "否" - 退出页面
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(AppI18n.t('no')),
        ),
        // positiveButton "是" - 留下继续编辑
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(AppI18n.t('yes')),
        ),
      ],
    ),
  );

  if (result == true && state.mounted) {
    Navigator.of(state.context).pop();
  }
}
