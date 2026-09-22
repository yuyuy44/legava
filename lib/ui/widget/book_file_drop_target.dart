/// 书籍文件拖放区域 —— 可包裹任意页面，使其支持从外部拖入书籍文件导入
///
/// 用于「本地导入页」与「书架页」共用，保证两处拖放行为一致：
/// 复制到内部存储 → 入库 → 刷新书架。
///
/// 基于 super_drag_and_drop（跨平台：桌面 / 移动端均可用）。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart'; // getString 扩展
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:super_drag_and_drop/super_drag_and_drop.dart';

import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart';
import 'package:legava/utils/app_i18n.dart';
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
  ConsumerState<BookFileDropTarget> createState() =>
      _BookFileDropTargetState();
}

class _BookFileDropTargetState extends ConsumerState<BookFileDropTarget> {
  bool _isDragOver = false;
  bool _isImporting = false;

  /// 待导入的路径队列
  ///
  /// getValue 的回调逐个异步到达，需先累积再批量导入，避免漏掉多文件中的后续文件。
  final List<String> _pendingPaths = <String>[];

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    return DropRegion(
      formats: const <DataFormat>[Formats.fileUri, Formats.plainTextFile],
      hitTestBehavior: HitTestBehavior.opaque,
      onDropOver: (event) {
        if (_isImporting) return DropOperation.none;
        final ops = event.session.allowedOperations;
        // 不同平台/来源允许的操作不同：Windows 拖入文件常只报 move，
        // 若只接受 copy 会导致整个拖放被拒绝。
        if (ops.contains(DropOperation.copy)) return DropOperation.copy;
        if (ops.contains(DropOperation.move)) return DropOperation.move;
        if (ops.contains(DropOperation.link)) return DropOperation.link;
        return DropOperation.none;
      },
      onDropEnter: (_) {
        if (mounted) setState(() => _isDragOver = true);
      },
      onDropLeave: (_) {
        if (mounted) setState(() => _isDragOver = false);
      },
      onPerformDrop: _handleDrop,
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
  /// onPerformDrop 的回调会阻塞平台线程、必须尽快返回，
  /// 因此这里只收集路径，实际导入放到异步执行。
  Future<void> _handleDrop(PerformDropEvent event) async {
    for (final item in event.session.items) {
      final reader = item.dataReader;
      if (reader == null) continue;
      if (!reader.canProvide(Formats.fileUri)) continue;

      // 关键：getValue 的回调是**异步**触发的，并非同步返回。
      // 必须在回调内部启动导入——若在回调外先收集列表再判断，
      // 此刻列表仍为空，会表现为「拖入有特效但没有任何文件被导入」。
      reader.getValue<Uri>(
        Formats.fileUri,
        (uri) {
          final filePath = uri?.toFilePath();
          if (filePath == null) return;
          unawaited(_enqueueImport(filePath));
        },
        onError: (_) {},
      );
    }
  }

  /// 将路径加入待导入队列；若当前没有导入在进行则启动处理
  ///
  /// 多文件时回调会逐个到达，用队列确保所有文件都被处理。
  Future<void> _enqueueImport(String filePath) async {
    _pendingPaths.add(filePath);
    if (_isImporting) return; // 已有导入在跑，路径已入队，由后续批次处理

    setState(() => _isImporting = true);
    try {
      while (_pendingPaths.isNotEmpty) {
        final batch = List<String>.from(_pendingPaths);
        _pendingPaths.clear();
        await _importDropped(batch);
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

  /// 导入一批文件并刷新书架
  Future<void> _importDropped(List<String> paths) async {
    final unsupported = <String>[];
    final imported = <String>[];

    // 导入期间暂停数据库 watch 监听，避免读写锁竞争
    // （与文件选择器导入流程保持一致）
    ref.read(bookshelfViewModelProvider.notifier).stopListening();

    var failCount = 0;
    for (final filePath in paths) {
      if (!isSupportedBookFile(filePath)) {
        unsupported.add(filePath);
        continue;
      }
      try {
        await importBookFile(filePath);
        imported.add(filePath);
      } catch (e) {
        // 单本失败不中断其余文件
        failCount++;
        continue;
      }
    }

    ref.read(bookshelfViewModelProvider.notifier).startListening();
    await ref.read(bookshelfViewModelProvider.notifier).loadBooks();

    if (!mounted) return;

    // 注意：_isImporting / _isDragOver 的复位统一在 _enqueueImport 的 finally 中处理，
    // 否则多文件导入时第二批会因状态被提前复位而异常。
    _showResultSnackBar(
      imported: imported,
      unsupported: unsupported,
      failCount: failCount,
    );

    // 通知页面刷新自身列表（如导入页需重新加载目录）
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
            AppI18n.tFormat(
              'import_complete_arg',
              ['${imported.length}', '$failCount'],
            ),
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
    if (unsupported.isNotEmpty) {
      final ext = unsupported.first.split('.').last.toLowerCase();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('unsupported_file_type_format', [ext]),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}
