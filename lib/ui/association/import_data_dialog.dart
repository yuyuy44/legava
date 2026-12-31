/// 书架/备份分享数据导入确认（对应上游 ImportDataDialog.kt）
///
/// 上游在 FileAssociationViewModel.importData() 里对
/// bookshelf=importBookshelfJson / backup=Restore.restoreOrThrow 分派；
/// 本端复用 BookshelfViewModel.importBookshelfByJson 与 Restore.restore。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_log.dart';
import '../../helpers/storage/restore.dart';
import '../../utils/app_i18n.dart';
import '../../utils/app_toast.dart';
import '../config/restore_content_dialog.dart';
import '../main/bookshelf/bookshelf_view_model.dart';
import 'association_import_helper.dart';

/// 显示导入确认对话框；[type] 为 bookshelf 或 backup，[source] 为 URI/路径。
Future<void> showImportDataDialog(
  BuildContext context, {
  required String type,
  required String source,
  String? jsonText,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        ImportDataDialog(type: type, source: source, jsonText: jsonText),
  );
}

class ImportDataDialog extends ConsumerStatefulWidget {
  const ImportDataDialog({
    super.key,
    required this.type,
    required this.source,
    this.jsonText,
  });

  final String type;
  final String source;

  /// 已读取的书架 JSON（分享的 bookshelf 类型走这条，避免重复读 URI）
  final String? jsonText;

  @override
  ConsumerState<ImportDataDialog> createState() => _ImportDataDialogState();
}

class _ImportDataDialogState extends ConsumerState<ImportDataDialog> {
  bool _importing = false;

  String get _displayName {
    final s = widget.source;
    final name = s.contains('/') ? s.split('/').last : s;
    return Uri.tryParse(name)?.pathSegments.lastOrNull ?? name;
  }

  Future<void> _confirm() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      if (widget.type == 'bookshelf') {
        final text =
            widget.jsonText ??
            await AssociationImportHelper.importFromUri(widget.source);
        await ref
            .read(bookshelfViewModelProvider.notifier)
            .importBookshelfByJson(text);
      } else if (widget.type == 'backup') {
        // Restore.restore 接受本地 zip 或单份备份文件；content:// 先落临时文件
        final path = await AssociationImportHelper.saveToTempFile(
          widget.source,
        );
        final isZip = path.toLowerCase().endsWith('.zip');
        if (!mounted) return;
        final selected = isZip
            ? await showRestoreContentSelectionDialog(context)
            : null;
        if (!mounted || (isZip && selected == null)) return;
        await Restore.restore(backupFile: path, selectedContentKeys: selected);
      } else {
        throw StateError('Unsupported import: $widget.type');
      }
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      AppLog().put('导入分享数据失败\n$e', error: e);
      if (!mounted) return;
      AppToast.showMessage('${AppI18n.t('error')}: $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final backup = widget.type == 'backup';
    return AlertDialog(
      title: Text(
        backup
            ? AppI18n.t('restore_confirmation')
            : AppI18n.t('import_bookshelf'),
      ),
      content: Text(
        backup
            ? '$_displayName\n${AppI18n.t('restore_confirmation')}'
            : _displayName,
      ),
      actions: [
        TextButton(
          onPressed: _importing ? null : () => Navigator.pop(context),
          child: Text(AppI18n.t('cancel')),
        ),
        TextButton(
          onPressed: _importing ? null : _confirm,
          child: Text(_importing ? AppI18n.t('importing') : AppI18n.t('ok')),
        ),
      ],
    );
  }
}
