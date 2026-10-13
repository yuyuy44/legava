import 'package:flutter/material.dart';

import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/ui/book/read/highlight_preset_sheet.dart';
import 'package:legava/ui/book/toc/highlight_note_dialog.dart';
import 'package:legava/utils/app_i18n.dart';

/// 标注的编辑入口（备注 / 样式 / 删除）
///
/// 阅读页（点击正文里的标注）与目录页（长按列表项）共用同一套：
/// 两处如果各写一份，行为迟早分叉——比如一处能改备注另一处不能。
///
/// 持久化交给调用方（[onSave] / [onDelete]），这里只负责交互与改动实体。
Future<void> showHighlightEditSheet(
  BuildContext context, {
  required BookHighlight highlight,
  required Future<void> Function(BookHighlight highlight) onSave,
  required Future<void> Function(BookHighlight highlight) onDelete,
}) async {
  final action = await showModalBottomSheet<_EditAction>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: Text(AppI18n.t('highlight_note')),
            onTap: () => Navigator.of(context).pop(_EditAction.note),
          ),
          ListTile(
            leading: const Icon(Icons.palette),
            title: Text(AppI18n.t('highlight_style')),
            onTap: () => Navigator.of(context).pop(_EditAction.style),
          ),
          // 删除放在一级：上游 HighlightNoteDialog 底部就有删除按钮，
          // 埋进二级面板会让人以为"不能删"
          ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(AppI18n.t('delete')),
            onTap: () => Navigator.of(context).pop(_EditAction.delete),
          ),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;

  if (action == _EditAction.delete) {
    await onDelete(highlight);
    return;
  }

  if (action == _EditAction.note) {
    await showHighlightNoteDialog(
      context,
      highlight,
      onSave: onSave,
      onDelete: onDelete,
    );
    return;
  }

  final result = await showHighlightPresetSheet(
    context,
    current: highlight.styleObj(),
  );
  if (result == null || !context.mounted) return;
  if (result.deleted) {
    await onDelete(highlight);
    return;
  }
  final style = result.style;
  if (style == null) return;
  highlight.applyStyle(style);
  await onSave(highlight);
}

enum _EditAction { note, style, delete }
