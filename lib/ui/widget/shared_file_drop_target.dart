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
import 'book_file_drop_target.dart'
    show isDropUriListItem, materializeDroppedStringItems;

/// 把非书籍拖入项落盘到系统临时目录，再弹统一接收窗口。
///
/// 这里不能写入用户可见的 `legava/import`：接收窗口用 `temp=1` 清理入站
/// 副本，若源文件就放在 import，用户选择保存到同一目录会产生 `(1)` 副本。
/// 书架页与本地导入页共用，避免两处行为分叉。
Future<void> handleNonBookDropToSharedFiles(List<FileDropItem> items) =>
    _saveItemsAndOpenSharedFiles(items);

Future<void> _saveItemsAndOpenSharedFiles(List<FileDropItem> items) async {
  final materialized = await materializeDroppedStringItems(
    items,
    fallbackName: 'dropped_text.txt',
  );
  Directory? stagingDirectory;
  var sharedFilesOpened = false;
  try {
    stagingDirectory = await Directory.systemTemp.createTemp(
      'legava_shared_drop_',
    );
    final dir = stagingDirectory;
    final paths = <String>[];
    for (final item in materialized.items) {
      // URI 列表是链接，不能被保存成 dropped_file 伪装成文件。
      if (isDropUriListItem(item)) continue;
      var safeName = item.name
          .replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_')
          .trim();
      if (safeName.isEmpty || safeName == '.' || safeName == '..') {
        safeName = 'dropped_file';
      }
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
    sharedFilesOpened = true;
    final route = appRouter.push<void>(
      Uri(
        path: '/sharedFiles',
        queryParameters: {'uris': paths.join('\n'), 'temp': '1'},
      ).toString(),
    );
    // 文件读取与复制已在 onDrop 返回前完成；这里只等待接收窗口关闭以清目录。
    unawaited(
      route.whenComplete(() async {
        try {
          if (await dir.exists()) await dir.delete(recursive: true);
        } catch (e) {
          AppLog().put('清理拖放暂存目录失败: ${dir.path}', error: e);
        }
      }),
    );
  } finally {
    await materialized.dispose();
    final dir = stagingDirectory;
    if (!sharedFilesOpened && dir != null) {
      try {
        if (await dir.exists()) await dir.delete(recursive: true);
      } catch (e) {
        AppLog().put('清理拖放暂存目录失败: ${dir.path}', error: e);
      }
    }
  }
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
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.12),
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
      // 统一复用落盘逻辑；所有 provider 读取和复制均在 onDrop 返回前完成。
      await _saveItemsAndOpenSharedFiles(details.files);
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
