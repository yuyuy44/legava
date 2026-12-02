/// 书籍文件拖放区域 —— 可包裹任意页面，使其支持从外部拖入书籍文件导入
///
/// 用于「本地导入页」与「书架页」共用，保证两处拖放行为一致：
/// 复制到内部存储 → 入库 → 刷新书架。
///
/// 基于 desktop_drop（跨平台：桌面 / 移动端均可用）。
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart'; // getString 扩展
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_drop/desktop_drop.dart';

import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/utils/book_import_helper.dart';

/// 拖入书籍文件的容器
class BookFileDropTarget extends ConsumerStatefulWidget {
  const BookFileDropTarget({
    super.key,
    required this.child,
    this.onImported,
    this.enabled = true,
  });

  /// 被包裹的页面内容
  final Widget child;

  /// 导入完成后的回调（供页面刷新自身的列表等）
  final Future<void> Function(List<String> importedPaths)? onImported;

  /// 是否启用拖放
  final bool enabled;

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
    if (_isImporting) return;
    setState(() => _isImporting = true);
    try {
      await _importDropped(details.files);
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
    final unsupported = <String>[];
    final imported = <String>[];

    // 导入期间暂停数据库 watch 监听，避免读写锁竞争
    ref.read(bookshelfViewModelProvider.notifier).stopListening();

    var failCount = 0;
    for (final item in items) {
      try {
        final saved = await importDroppedItem(item);
        if (saved == null) {
          unsupported.add(item.name);
        } else {
          imported.add(saved);
        }
      } catch (_) {
        failCount++;
      }
    }

    ref.read(bookshelfViewModelProvider.notifier).startListening();
    await ref.read(bookshelfViewModelProvider.notifier).loadBooks();

    if (!mounted) return;
    _showResultSnackBar(
      imported: imported,
      unsupported: unsupported,
      failCount: failCount,
    );
    if (imported.isNotEmpty) {
      await widget.onImported?.call(imported);
    }
  }

  void _showResultSnackBar({
    required List<String> imported,
    required List<String> unsupported,
    required int failCount,
  }) {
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
