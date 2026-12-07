/// 通用文件拖放区域：拖入的任何文件都交给「接收分享」窗口处理
///
/// 用于书架/文件管理器之外的页面（发现/RSS/我的等）。
/// 基于 desktop_drop，与 BookFileDropTarget 同一套插件，行为一致。
library;

import 'dart:async';
import 'dart:io';

import 'package:file_drop/desktop_drop.dart';
import 'package:material_ui/material_ui.dart';

import '../app_router.dart' show appRouter;
import '../../constants/app_log.dart';
import '../../utils/app_i18n.dart';
import '../../utils/app_paths.dart';
import '../../utils/app_toast.dart';
import 'book_file_drop_target.dart' show materializeDroppedStringItems;

/// iOS 插件对无法安全读取的 FileProvider 条目发来的提示项：不落盘，只提示换入口。
List<FileDropItem> _filterImportHints(List<FileDropItem> items) {
  final hints = items
      .where(
        (f) =>
            f is DropStringItem &&
            f.mimeType == 'application/x-legava-import-hint',
      )
      .toList();
  if (hints.isEmpty) return items;
  AppToast.showMessage(AppI18n.t('drop_use_share_import'));
  return items.where((f) => !hints.contains(f)).toList();
}

/// 把非书籍拖入项落盘到 legava/import，再弹统一接收窗口。
/// 书架页与本地导入页共用，避免两处行为分叉。
Future<void> handleNonBookDropToSharedFiles(List<FileDropItem> items) async {
  items = _filterImportHints(items);
  if (items.isEmpty) return;
  items = await materializeDroppedStringItems(
    items,
    fallbackName: 'dropped_text.txt',
  );
  final dir = Directory(
    '${await AppPaths.root}${Platform.pathSeparator}import',
  );
  if (!await dir.exists()) await dir.create(recursive: true);
  final paths = <String>[];
  for (final item in items) {
    final safeName = item.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    var target = File('${dir.path}${Platform.pathSeparator}$safeName');
    if (await target.exists()) {
      final dot = safeName.lastIndexOf('.');
      final base = dot > 0 ? safeName.substring(0, dot) : safeName;
      final ext = dot > 0 ? safeName.substring(dot) : '';
      var i = 1;
      while (await target.exists()) {
        target = File('${dir.path}${Platform.pathSeparator}$base ($i)$ext');
        i++;
      }
    }
    await item.saveTo(target.path);
    paths.add(target.path);
  }
  if (paths.isEmpty) return;
  unawaited(
    appRouter.push<void>(
      Uri(
        path: '/sharedFiles',
        queryParameters: {'uris': paths.join('\n'), 'temp': '1'},
      ).toString(),
    ),
  );
}

class SharedFileDropTarget extends StatefulWidget {
  const SharedFileDropTarget({super.key, required this.child});

  final Widget child;

  @override
  State<SharedFileDropTarget> createState() => _SharedFileDropTargetState();
}

class _SharedFileDropTargetState extends State<SharedFileDropTarget> {
  bool _dragOver = false;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return DropTarget(
      onDragEntered: (_) {
        if (_busy || !mounted) return;
        setState(() => _dragOver = true);
      },
      onDragExited: (_) {
        if (mounted) setState(() => _dragOver = false);
      },
      onDrop: _handleDrop,
      child: Stack(
        children: [
          widget.child,
          if (_dragOver)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: Theme.of(context).colorScheme.primary.withValues(
                    alpha: 0.12,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.file_upload_outlined, size: 48),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _handleDrop(DropDetails details) async {
    if (_busy || details.files.isEmpty) return;
    setState(() => _busy = true);
    try {
      // 回调返回后插件会删暂存文件，必须先落盘
      final dir = Directory(
        '${await AppPaths.root}${Platform.pathSeparator}import',
      );
      if (!await dir.exists()) await dir.create(recursive: true);
      final paths = <String>[];
      final files = await materializeDroppedStringItems(
        _filterImportHints(details.files),
        fallbackName: 'dropped_text.txt',
      );
      for (final item in files) {
        var target = File('${dir.path}${Platform.pathSeparator}${item.name}');
        if (await target.exists()) {
          final dot = item.name.lastIndexOf('.');
          final base = dot > 0 ? item.name.substring(0, dot) : item.name;
          final ext = dot > 0 ? item.name.substring(dot) : '';
          var i = 1;
          while (await target.exists()) {
            target = File('${dir.path}${Platform.pathSeparator}$base ($i)$ext');
            i++;
          }
        }
        await item.saveTo(target.path);
        paths.add(target.path);
      }
      if (paths.isEmpty) return;
      unawaited(
        appRouter.push<void>(
          Uri(
            path: '/sharedFiles',
            queryParameters: {'uris': paths.join('\n'), 'temp': '1'},
          ).toString(),
        ),
      );
    } catch (e) {
      AppLog().put('拖入文件处理失败', error: e);
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _dragOver = false;
        });
      }
    }
  }
}
