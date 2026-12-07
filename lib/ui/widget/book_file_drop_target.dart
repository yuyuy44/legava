/// 书籍文件拖放区域 —— 可包裹任意页面，使其支持从外部拖入书籍文件导入
///
/// 用于「本地导入页」与「书架页」共用，保证两处拖放行为一致：
/// 复制到内部存储 → 入库 → 刷新书架。
///
/// 基于 desktop_drop（跨平台：桌面 / 移动端均可用）。
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart'; // getString 扩展
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_drop/desktop_drop.dart';
import 'package:path/path.dart' as p;

import 'package:legava/constants/app_log.dart';
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/utils/book_import_helper.dart';

/// 把纯文本拖入项落盘为 txt 文件。DropStringItem 没有 path，saveTo 对它无效。
/// 源 App（如 Shu）可能不给 suggestedName，必须补默认名，否则整条导入链静默失败。
Future<List<FileDropItem>> materializeDroppedStringItems(
  List<FileDropItem> items, {
  String fallbackName = 'dropped_book.txt',
}) async {
  final result = <FileDropItem>[];
  for (final item in items) {
    if (item is! DropStringItem ||
        item.mimeType == 'text/uri-list' ||
        item.value.trim().isEmpty) {
      result.add(item);
      continue;
    }
    var name = item.name.trim();
    if (name.isEmpty) {
      name = fallbackName;
    } else if (!name.toLowerCase().endsWith('.txt')) {
      final ext = p.extension(name);
      name = ext.isEmpty ? '$name.txt' : '${name.substring(0, name.length - ext.length)}.txt';
    }
    name = name.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_');
    try {
      final dir = await Directory.systemTemp.createTemp('legava_drop_txt_');
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      await file.writeAsBytes(await item.readAsBytes());
      result.add(FileDropItem.fileSystem(path: file.path));
    } catch (e) {
      AppLog().put('纯文本拖入落盘失败', error: e);
      result.add(item);
    }
  }
  return result;
}

/// 拖入书籍文件的容器
class BookFileDropTarget extends ConsumerStatefulWidget {
  const BookFileDropTarget({
    super.key,
    required this.child,
    this.onImported,
    this.enabled = true,
    this.onNonBookFiles,
  });

  /// 被包裹的页面内容
  final Widget child;

  /// 导入完成后的回调（供页面刷新自身的列表等）
  final Future<void> Function(List<String> importedPaths)? onImported;

  /// 是否启用拖放
  final bool enabled;

  /// 非书籍文件（源/字体/文本等）的处理器。
  /// 书架等页面传它把文件交给「接收分享」窗口；
  /// 为 null 时沿用旧的「不支持的文件类型」提示。
  final Future<void> Function(List<FileDropItem> items)? onNonBookFiles;

  @override
  ConsumerState<BookFileDropTarget> createState() => _BookFileDropTargetState();
}

class _BookFileDropTargetState extends ConsumerState<BookFileDropTarget> {
  bool _isDragOver = false;
  bool _isImporting = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return DropTarget(
      onDragEntered: (_) {
        if (_isImporting) return;
        if (mounted) setState(() => _isDragOver = true);
      },
      onDragExited: (_) {
        if (mounted) setState(() => _isDragOver = false);
      },
      onDrop: _handleDrop,
      child: Stack(
        children: <Widget>[
          widget.child,
          if (_isDragOver) _buildDragHintOverlay(),
        ],
      ),
    );
  }

  /// 拖拽悬停时的提示层
  Widget _buildDragHintOverlay() {
    final accent = Theme.of(context).colorScheme.primary;
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          color: accent.withValues(alpha: 0.12),
          alignment: Alignment.center,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.downloading, size: 48, color: accent),
              const SizedBox(height: 12),
              Text(
                'drop_file_to_import'.getString(context),
                style: TextStyle(color: accent, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 处理拖入
  ///
  /// 必须在 onDrop 内 await 完成落盘：回调返回后插件会释放会话并删除
  /// 暂存文件（iOS/Android 皆是），异步脱离回调会导致 File 复制失败。
  Future<void> _handleDrop(DropDetails details) async {
    if (_isImporting || !mounted) return;
    setState(() => _isImporting = true);
    try {
      await _importDropped(details.files);
    } catch (e, st) {
      // 绝不让异常冒泡到插件 onDrop：插件会 FlutterError.reportError，
      // release 下表现为拖入后闪退/无反应。记日志并给用户可见提示。
      AppLog().put('拖入书籍处理异常: $e\n$st', error: e);
      if (mounted) {
        AppToast.showMessage(AppI18n.t('book_import_failed'));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isImporting = false;
          _isDragOver = false;
        });
      }
    }
  }


  /// 导入一批拖入项并刷新书架
  Future<void> _importDropped(List<FileDropItem> items) async {
    // iOS 插件对 FileProvider 条目不会进入会崩溃的协调读，改发这个提示项
    final hints = items
        .where(
          (f) =>
              f is DropStringItem &&
              f.mimeType == 'application/x-legava-import-hint',
        )
        .toList();
    if (hints.isNotEmpty) {
      if (mounted) {
        AppToast.showMessage(AppI18n.t('drop_use_share_import'));
      }
      if (hints.length == items.length) return;
      items = items.where((f) => !hints.contains(f)).toList();
    }

    // 源 App（如 Shu）拖 txt 时只注册 public.plain-text，插件把它当
    // DropStringItem 返回（无 path、saveTo 无效）。先把文本内容按插件
    // 透传的 suggestedName 落盘为真实 .txt，再走统一的文件导入流程。
    items = await materializeDroppedStringItems(items);

    final unsupported = <String>[];
    final imported = <String>[];
    final nonBooks = <FileDropItem>[];

    // 先按扩展名分流：书籍走导入；其余交给宿主（接收分享窗口）
    for (final item in items) {
      if (!isSupportedBookFile(item.name)) nonBooks.add(item);
    }

    // 导入期间暂停数据库 watch 监听，避免读写锁竞争
    final notifier = ref.read(bookshelfViewModelProvider.notifier);
    var failCount = 0;
    try {
      notifier.stopListening();
      for (final item in items) {
        if (!isSupportedBookFile(item.name)) continue;
        try {
          final saved = await importDroppedItem(item);
          if (saved == null) {
            unsupported.add(item.name);
          } else {
            imported.add(saved);
          }
        } catch (e, st) {
          // 不能吞掉：否则表现为「拖入动画后无反应」，无从定位哪个文件失败
          failCount++;
          AppLog().put('拖入单本失败 ${item.name}: $e\n$st', error: e);
        }
      }
    } finally {
      // stopListening 后必须恢复，否则拖入失败也会让书架永久停止刷新
      notifier.startListening();
    }

    // 非书籍文件交给宿主处理（如接收分享窗口）
    if (nonBooks.isNotEmpty) {
      try {
        await widget.onNonBookFiles?.call(nonBooks);
      } catch (e) {
        AppLog().put('非书籍拖入处理失败', error: e);
      }
    }

    try {
      await notifier.loadBooks();
      if (!mounted) return;
      _showResultSnackBar(
        imported: imported,
        unsupported: unsupported,
        failCount: failCount,
      );
      if (imported.isNotEmpty) {
        await widget.onImported?.call(imported);
      }
    } catch (e) {
      // 刷新/回调失败不应冒泡到插件的 onDrop（会导致 releaseDropSession
      // 抛错甚至闪退），记日志即可。
      AppLog().put('拖入后刷新书架失败', error: e);
    }
  }

  void _showResultSnackBar({
    required List<String> imported,
    required List<String> unsupported,
    required int failCount,
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (imported.isNotEmpty || failCount > 0) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            I18nFmt.importCompleteArg('${imported.length}',
              '$failCount',),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    if (unsupported.isNotEmpty) {
      final ext = unsupported.first.split('.').last.toLowerCase();
      messenger.showSnackBar(
        SnackBar(
          content: Text(I18nFmt.unsupportedFileTypeFormat(ext)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}
