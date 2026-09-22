part of 'rss_source_edit_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 RssSourceEditActivity 中的内联 showDialog/AlertDialog 块，抽成同一 library 的
// 顶层私有函数 (part of)，减少母文件行数。
// 约定：跨 await 的 context 统一用 state.context / state.mounted 以规避
// use_build_context_synchronously；builder 内的 context 为对话框自身 context，同步使用安全。

/// 显示退出未保存确认对话框（对应原项目 RssSourceEditActivity.kt:98-104）
void _showExitConfirmDialogImpl({required _RssSourceEditActivityState state}) {
  unawaited(showDialog(
    context: state.context,
    builder: (context) => AlertDialog(
      title: Text('exit'.getString(context)),
      content: Text('exit_no_save'.getString(context)),
      actions: [
        // 否（退出页面）
        TextButton(
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(state.context).pop(false);
          },
          child: Text('no'.getString(context)),
        ),
        // 是（继续编辑，仅关闭对话框）
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('yes'.getString(context)),
        ),
      ],
    ),
  ));
}

/// 二维码分享（对应原项目 menu_share_qr / 'share_qr' case）
void _shareSourceQrImpl({required _RssSourceEditActivityState state}) {
  final source = state._getSourceFromUI();
  final jsonStr = jsonEncode(source.toJson());

  final qrKey = GlobalKey();

  unawaited(showDialog(
    context: state.context,
    builder: (context) => AlertDialog(
      // R.string.share_rss_source = "分享 RSS 源"
      title: Text('share_rss_source'.getString(context)),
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
          onPressed: () => Navigator.of(context).pop(),
          child: Text('close'.getString(context)),
        ),
        TextButton(
          onPressed: () async {
            // 提前捕获 Navigator 与 messenger（dialog context 同步获取）
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              // 将 Widget 转换为图片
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
                format: ImageByteFormat.png,
              );
              final pngBytes = byteData?.buffer.asUint8List();

              if (pngBytes == null || pngBytes.isEmpty) {
                if (!state.mounted) return;
                messenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('tip_qr_image_failed'))),
                );
                return;
              }

              // 保存到临时文件
              final tempDir = await getTemporaryDirectory();
              final file = File('${tempDir.path}/qr_code.png');
              await file.writeAsBytes(pngBytes);

              // 分享图片
              await SharePlus.instance.share(
                ShareParams(
                  files: [XFile(file.path)],
                  subject: source.sourceName,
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
          child: Text('share'.getString(context)),
        ),
      ],
    ),
  ));
}
