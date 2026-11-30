part of 'book_source_debug_activity.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 BookSourceDebugScreen 中的内联 showDialog/AlertDialog 块，抽成同一 library 的
// 顶层私有函数 (part of)，减少母文件行数。
// 约定：context 统一用 state.context 以规避 use_build_context_synchronously。

/// 显示书源内容对话框（对应原项目 showSourceDialog）
void _showSourceDialogImpl({
  required _BookSourceDebugScreenState state,
  required String title,
  required String content,
}) {
  unawaited(
    showDialog(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: ConstrainedBox(
            // 给选择菜单留出空间：全选后工具栏锚点会落在文本底部，
            // 若内容贴满 AlertDialog 高度，菜单会被裁到屏幕外。
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.55,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 48),
              child: SelectableText(
                content.isEmpty ? 'no_data_label'.getString(context) : content,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                contextMenuBuilder: (menuContext, editableTextState) {
                  final media = MediaQuery.of(menuContext);
                  final anchors = editableTextState.contextMenuAnchors;
                  Offset clamp(Offset value) => Offset(
                    value.dx.clamp(8.0, media.size.width - 8.0),
                    value.dy.clamp(
                      media.padding.top + 48,
                      media.size.height - media.padding.bottom - 64,
                    ),
                  );
                  return AdaptiveTextSelectionToolbar.buttonItems(
                    buttonItems: editableTextState.contextMenuButtonItems,
                    anchors: TextSelectionToolbarAnchors(
                      primaryAnchor: clamp(anchors.primaryAnchor),
                      secondaryAnchor: anchors.secondaryAnchor == null
                          ? null
                          : clamp(anchors.secondaryAnchor!),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('close'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示帮助对话框（对应原项目 showHelp("debugHelp")）
void _showHelpDialogImpl({required _BookSourceDebugScreenState state}) {
  unawaited(
    showDialog(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text('help'.getString(context)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'book_source_debug'.getString(context),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text('debug_search_hint_bullet'.getString(context)),
              SelectableText(
                'system_demo_label'.getString(context),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_explore_hint_bullet'.getString(context)),
              SelectableText(
                'yuepiao_demo_url'.getString(context),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_detail_hint_bullet'.getString(context)),
              const SelectableText(
                '  https://m.qidian.com/book/1015609210',
                style: TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_toc_hint_bullet'.getString(context)),
              const SelectableText(
                '  ++https://www.zhaishuyuan.com/read/30394',
                style: TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_content_hint_bullet'.getString(context)),
              const SelectableText(
                '  --https://www.zhaishuyuan.com/chapter/30394/20940996',
                style: TextStyle(fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('dialog_confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}
