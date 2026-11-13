import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:legava/data/entities/book_highlight.dart';
import 'package:legava/data/entities/highlight_rule.dart';
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightFillShape, HighlightUnderlineKind
import 'package:legava/ui/book/read/highlight_preset_sheet.dart';
import 'package:legava/ui/book/toc/highlight_note_dialog.dart';
import 'package:legava/ui/highlight/edit/highlight_rule_edit_dialog.dart';
import 'package:legava/utils/app_i18n.dart';

/// 标注的编辑入口（复制 / 备注 / 样式 / 创建规则 / 分享 / 删除）
///
/// 阅读页（点击正文里的标注）与目录页（长按列表项）共用同一套：
/// 两处如果各写一份，行为迟早分叉——比如一处能改备注另一处不能。
///
/// 持久化交给调用方（[onSave] / [onDelete]），这里只负责交互与改动实体。
///
/// [bookName] 当前书名，「创建规则」时作为规则的默认作用范围
/// （对应原项目 HighlightRuleEditDialog.create(scope = ReadBook.book?.name)）。
Future<void> showHighlightEditSheet(
  BuildContext context, {
  required BookHighlight highlight,
  required Future<void> Function(BookHighlight highlight) onSave,
  required Future<void> Function(BookHighlight highlight) onDelete,
  String? bookName,
}) async {
  final action = await showModalBottomSheet<_EditAction>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      // 六个入口在矮屏/测试视口里会超出，顺带让它可滚（对应原项目
      // popupActionMenu 超出时也不截断）
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 复制标注文字（对应原项目 ACTION_HIGHLIGHT_COPY -> sendToClip）
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text(AppI18n.t('copy')),
              onTap: () => Navigator.of(context).pop(_EditAction.copy),
            ),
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
            // 用这条标注创建一个高亮规则：之后同书再出现同样的文字就自动高亮
            // （对应原项目 ACTION_HIGHLIGHT_CREATE_RULE）
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: Text(AppI18n.t('highlight_create_rule')),
              onTap: () => Navigator.of(context).pop(_EditAction.createRule),
            ),
            // 分享标注（内容 + 备注 + 出处），对应计划里「分享/导出入口」
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(AppI18n.t('share')),
              onTap: () => Navigator.of(context).pop(_EditAction.share),
            ),
            // 删除放在一级：上游 HighlightNoteDialog 底部就有删除按钮，
            // 埋进二级面板会让人以为"不能删"
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: Text(AppI18n.t('delete')),
              onTap: () => Navigator.of(context).pop(_EditAction.delete),
            ),
            const Divider(height: 1),
            // 关闭浮动编辑窗（对应上游关闭操作）
            ListTile(
              leading: const Icon(Icons.close),
              title: Text(AppI18n.t('close')),
              onTap: () => Navigator.of(context).pop(_EditAction.close),
            ),
            // 导出标注为文本/链接（对应上游导出后显示链接）
            ListTile(
              leading: const Icon(Icons.ios_share),
              title: Text(AppI18n.t('export')),
              onTap: () => Navigator.of(context).pop(_EditAction.export),
            ),
          ],
        ),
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

  if (action == _EditAction.copy) {
    await Clipboard.setData(ClipboardData(text: highlight.bookText));
    return;
  }

  if (action == _EditAction.share) {
    await _shareHighlight(highlight);
    return;
  }

  if (action == _EditAction.export) {
    await _exportHighlight(context, highlight);
    return;
  }

  if (action == _EditAction.close) return;

  if (action == _EditAction.createRule) {
    // 以标注新建规则：模式=标注文字，作用域=当前书名，样式=标注当前样式
    await showHighlightRuleEditDialog(
      context,
      rule: HighlightRule(
        name: highlight.chapterName,
        pattern: highlight.bookText,
        scope: (bookName != null && bookName.isNotEmpty) ? bookName : null,
        style: jsonEncode(highlight.styleObj().toJson()),
      ),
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
  if (result.cleared) {
    // 清除样式但保留这条标注（笔记不丢）
    highlight.applyStyle(const HighlightStyle());
    await onSave(highlight);
    return;
  }
  final style = result.style;
  if (style == null) return;
  highlight.applyStyle(style);
  await onSave(highlight);
}

/// 分享标注内容（对齐原项目 contentShare）：正文 + 备注 + 「书名 · 章节」出处
///
/// 计划项 C4「分享选中源（保留完整样式）」：分享文本里附上当前样式的
/// 可读描述（填充形状/颜色、下划线线型/粗细、删除线、加粗/斜体），
/// 让收到的人知道这条标注长什么样，而不只是文字内容。
Future<void> _shareHighlight(BookHighlight highlight) async {
  final buffer = StringBuffer(highlight.bookText);
  if (highlight.note.trim().isNotEmpty) {
    buffer.writeln();
    buffer.writeln('—— ${AppI18n.t('highlight_note')} ——');
    buffer.write(highlight.note.trim());
  }
  final source = [
    if (highlight.bookName.trim().isNotEmpty) highlight.bookName.trim(),
    if (highlight.chapterName.trim().isNotEmpty) highlight.chapterName.trim(),
  ].join(' · ');
  if (source.isNotEmpty) {
    buffer.writeln();
    buffer.write('—— $source ——');
  }
  final styleDesc = _describeStyle(highlight.styleObj());
  if (styleDesc.isNotEmpty) {
    buffer.writeln();
    buffer.write('—— $styleDesc ——');
  }
  await SharePlus.instance.share(ShareParams(text: buffer.toString()));
}

/// 导出标注为文本并显示链接（对应上游导出后显示链接）
///
/// 生成包含正文、备注、出处、样式描述的完整文本，复制到剪贴板后
/// 通过对话框显示，方便用户分享或保存。
Future<void> _exportHighlight(
  BuildContext context,
  BookHighlight highlight,
) async {
  final buffer = StringBuffer(highlight.bookText);
  if (highlight.note.trim().isNotEmpty) {
    buffer.writeln();
    buffer.writeln('—— ${AppI18n.t('highlight_note')} ——');
    buffer.write(highlight.note.trim());
  }
  final source = [
    if (highlight.bookName.trim().isNotEmpty) highlight.bookName.trim(),
    if (highlight.chapterName.trim().isNotEmpty) highlight.chapterName.trim(),
  ].join(' · ');
  if (source.isNotEmpty) {
    buffer.writeln();
    buffer.write('—— $source ——');
  }
  final styleDesc = _describeStyle(highlight.styleObj());
  if (styleDesc.isNotEmpty) {
    buffer.writeln();
    buffer.write('—— $styleDesc ——');
  }
  await Clipboard.setData(ClipboardData(text: buffer.toString()));
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(AppI18n.t('export')),
      content: SingleChildScrollView(
        child: SelectableText(
          buffer.toString(),
          style: const TextStyle(fontSize: 13),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(AppI18n.t('close')),
        ),
      ],
    ),
  );
}

/// 生成样式的可读描述（用于分享时保留完整样式信息）
String _describeStyle(HighlightStyle style) {
  final parts = <String>[];
  final fill = style.fill;
  if (fill != 0) {
    final shape = switch (style.fillShape) {
      null => 'rect',
      HighlightFillShape.rectangle => 'rect',
      HighlightFillShape.rounded => 'rounded',
      HighlightFillShape.marker => 'marker',
      HighlightFillShape.half => 'half',
      HighlightFillShape.baseline => 'baseline',
      HighlightFillShape.pill => 'pill',
    };
    parts.add(
      'fill:$shape/#${(fill & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
    );
  }
  final underline = style.underline;
  if (underline != null) {
    final kind = switch (underline.kind) {
      HighlightUnderlineKind.solid => 'solid',
      HighlightUnderlineKind.double => 'double',
      HighlightUnderlineKind.dotted => 'dotted',
      HighlightUnderlineKind.dashed => 'dashed',
      HighlightUnderlineKind.wavy => 'wavy',
      HighlightUnderlineKind.doubleDashed => 'doubleDashed',
    };
    parts.add('underline:$kind/${underline.width.toStringAsFixed(1)}');
  }
  if (style.strike != null) parts.add('strike');
  if (style.bold) parts.add('bold');
  if (style.italic) parts.add('italic');
  return parts.join(' ');
}

enum _EditAction { copy, note, style, createRule, share, export, close, delete }
