import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/utils/app_i18n.dart';

/// 编辑标注（对应原项目 HighlightNoteDialog）
///
/// 可改划中的文本与备注，也可删除。章节名只读。
///
/// 返回 true 表示内容有变更（调用方据此刷新列表），false 表示删除，
/// null 表示取消。
///
/// 持久化交给调用方（[onSave] / [onDelete]），对话框只负责编辑：全局的 appDb
/// 单例在测试里无法替换，直接依赖它会让这个对话框**没法测**。
///
/// 返回 true 表示内容有变更，false 表示删除，null 表示取消。
Future<bool?> showHighlightNoteDialog(
  BuildContext context,
  BookHighlight highlight, {
  required Future<void> Function(BookHighlight highlight) onSave,
  required Future<void> Function(BookHighlight highlight) onDelete,
}) =>
    showDialog<bool>(
      context: context,
      builder: (_) => _HighlightNoteDialog(
        highlight: highlight,
        onSave: onSave,
        onDelete: onDelete,
      ),
    );

class _HighlightNoteDialog extends StatefulWidget {
  const _HighlightNoteDialog({
    required this.highlight,
    required this.onSave,
    required this.onDelete,
  });

  final BookHighlight highlight;
  final Future<void> Function(BookHighlight highlight) onSave;
  final Future<void> Function(BookHighlight highlight) onDelete;

  @override
  State<_HighlightNoteDialog> createState() => _HighlightNoteDialogState();
}

class _HighlightNoteDialogState extends State<_HighlightNoteDialog> {
  late final TextEditingController _textController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.highlight.bookText);
    _noteController = TextEditingController(text: widget.highlight.note);
  }

  @override
  void dispose() {
    _textController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    widget.highlight
      ..bookText = _textController.text
      ..note = _noteController.text;
    await widget.onSave(widget.highlight);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    await widget.onDelete(widget.highlight);
    if (!mounted) return;
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: double.maxFinite,
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            AppBar(
              title: Text(AppI18n.t('highlight')),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.save),
                  tooltip: AppI18n.t('ok'),
                  onPressed: () => unawaited(_save()),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 章节名：只读，帮助用户确认改的是哪一条
                    Text(
                      widget.highlight.chapterName,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _textController,
                      decoration: InputDecoration(
                        labelText: AppI18n.t('content'),
                        border: const OutlineInputBorder(),
                      ),
                      maxLines: 3,
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _noteController,
                      decoration: InputDecoration(
                        labelText: AppI18n.t('highlight_note'),
                        border: const OutlineInputBorder(),
                      ),
                      maxLines: 5,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => unawaited(_delete()),
                    icon: const Icon(Icons.delete),
                    label: Text('action_del'.getString(context)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('cancel'.getString(context)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
