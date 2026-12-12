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

/// 规范化 MIME/UTI：去掉 `;charset=...` 等参数并统一大小写。
String normalizedDropMimeType(String mimeType) {
  final raw = mimeType.toLowerCase().trim();
  final separator = raw.indexOf(';');
  return (separator < 0 ? raw : raw.substring(0, separator)).trim();
}

/// URI 列表是链接，不是可保存的文本文件内容。
bool isDropUriListItem(FileDropItem item) {
  if (item is! DropStringItem) return false;
  final mimeType = normalizedDropMimeType(item.mimeType);
  return mimeType == 'text/uri-list' || mimeType == 'public.url';
}

/// 已物化的拖放内容。临时文件必须在 onDrop 完成前复制到正式目录，
/// 随后清理本函数创建的临时目录，避免长期堆积。
class MaterializedDropItems {
  MaterializedDropItems(this.items, this._temporaryDirectories);

  final List<FileDropItem> items;
  final List<Directory> _temporaryDirectories;

  Future<void> dispose() async {
    for (final directory in _temporaryDirectories) {
      try {
        if (await directory.exists()) {
          await directory.delete(recursive: true);
        }
      } catch (e) {
        AppLog().put('清理拖放临时目录失败: ${directory.path}', error: e);
      }
    }
  }
}

/// 将可识别的文本拖放项物化为临时文件；URI 列表保持为链接。
Future<MaterializedDropItems> materializeDroppedStringItems(
  List<FileDropItem> items, {
  String fallbackName = 'dropped_book.txt',
}) async {
  final result = <FileDropItem>[];
  final temporaryDirectories = <Directory>[];

  for (final item in items) {
    if (item is! DropStringItem || item.value.trim().isEmpty) {
      result.add(item);
      continue;
    }

    final mimeType = normalizedDropMimeType(item.mimeType);
    // URI 列表是链接而不是文件内容，保持原样交给接收流程。
    if (mimeType == 'text/uri-list' || mimeType == 'public.url') {
      result.add(item);
      continue;
    }

    // 将可识别的文本 representation 保存为对应扩展名，避免 HTML/RTF
    // 被错误标成 TXT；纯文本始终使用 .txt，不信任来源提供的扩展名。
    const extensionByMime = <String, String>{
      'text/plain': '.txt',
      'public.plain-text': '.txt',
      'public.utf8-plain-text': '.txt',
      'text/html': '.html',
      'public.html': '.html',
      'text/rtf': '.rtf',
      'application/rtf': '.rtf',
      'public.rtf': '.rtf',
      'text/markdown': '.md',
      'text/x-markdown': '.md',
      'public.markdown': '.md',
    };
    final targetExtension = extensionByMime[mimeType];
    if (targetExtension == null) {
      result.add(item);
      continue;
    }

    var name = item.name.trim();
    if (name.isEmpty) name = fallbackName;
    name = name.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_').trim();
    if (name.isEmpty) name = fallbackName;
    final extension = p.extension(name);
    if (extension.toLowerCase() != targetExtension) {
      name = extension.isEmpty
          ? '$name$targetExtension'
          : '${name.substring(0, name.length - extension.length)}$targetExtension';
    }

    try {
      final directory = await Directory.systemTemp.createTemp(
        'legava_drop_text_',
      );
      temporaryDirectories.add(directory);
      final file = File(p.join(directory.path, name));
      await file.writeAsBytes(await item.readAsBytes(), flush: true);
      result.add(FileDropItem.fileSystem(path: file.path));
    } catch (e) {
      AppLog().put('文本拖入落盘失败', error: e);
      // 物化失败时保留原项，交由后续流程明确处理，而不是静默丢弃。
      result.add(item);
    }
  }

  return MaterializedDropItems(result, temporaryDirectories);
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
    // DropStringItem 没有文件路径；先物化为临时 TXT，并在所有导入/转交完成后清理。
    final materialized = await materializeDroppedStringItems(items);
    try {
      items = materialized.items;
      await _importMaterializedItems(items);
    } finally {
      await materialized.dispose();
    }
  }

  Future<void> _importMaterializedItems(List<FileDropItem> items) async {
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
      // startListening() 的 watch 首帧已经刷新书架；不要再 loadBooks()
      // 触发第二次全量查询。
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
            I18nFmt.importCompleteArg('${imported.length}', '$failCount'),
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
