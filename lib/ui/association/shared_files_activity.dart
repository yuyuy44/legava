/// 外部应用分享文件接收窗口
///
/// Android ACTION_SEND/SEND_MULTIPLE 与 iOS 打开方式都会把文件 URI 交给
/// 本页。用户可选「导入源/书/字体」（导入后关闭窗口），或
/// 「保存到内部文件管理器」（默认 legava/import，可改子目录）。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_log.dart';
import '../../helpers/config/app_config.dart';
import '../../ui/app_router.dart';
import 'import_data_dialog.dart' show showImportDataDialog;
import 'association_import_helper.dart';
import '../../utils/book_import_helper.dart' show isSupportedBookFile;
import '../../ui/widget/empty_view.dart';
import '../../utils/app_i18n.dart';
import '../../helpers/storage/backup_json.dart';
import '../../utils/app_paths.dart';
import '../../utils/app_toast.dart';

/// 把分享 URI 转成可打开的本地路径。
///
/// iOS 分享的路径可能含裸 `%`（如 `100%完成.txt`），直接 decodeComponent
/// 会抛「Illegal percent encoding」；file:// 也要先按 URI 规则转换。
String localPathFromSharedUri(String uri) {
  if (uri.startsWith('file://')) {
    try {
      return Uri.parse(uri).toFilePath();
    } catch (_) {
      return uri.substring(7);
    }
  }
  try {
    return Uri.decodeComponent(uri);
  } catch (_) {
    return uri;
  }
}

/// 已知格式文件是否可导入（供内部文件管理器入口判定）。
///
/// .txt / .json 按内容判定（可能是书籍，也可能是纯文本书源），其余按扩展名。
bool isKnownImportableFile(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.zip') ||
      lower.endsWith('.ttf') ||
      lower.endsWith('.otf') ||
      lower.endsWith('.json') ||
      lower.endsWith('.txt')) {
    return true;
  }
  return isSupportedBookFile(lower);
}

/// 已知格式文件的通用导入入口，供分享接收页与内部文件管理器共用。
///
/// 分流规则与分享导入完全一致：zip 走备份恢复确认、字体落字体目录、
/// 其余（14 种书籍 + 9 类 JSON 源）交文件关联页按内容判定。
/// 内部文件管理器已有真实路径时传 [existingPath]，避免重复复制大文件。
Future<bool> importKnownFormatFile(
  BuildContext context, {
  required Uint8List bytes,
  required String name,
  String? existingPath,
}) async {
  final lower = name.toLowerCase();
  if (lower.endsWith('.zip') || isBackupFileName(name)) {
    return _importSharedBackup(
      context,
      bytes,
      name,
      existingPath: existingPath,
    );
  }
  if (lower.endsWith('.ttf') || lower.endsWith('.otf')) {
    await _saveSharedFont(bytes, name);
    return true;
  }
  return _importSharedByAssociation(
    context,
    bytes,
    name,
    existingPath: existingPath,
  );
}

Future<bool> _importSharedBackup(
  BuildContext context,
  Uint8List bytes,
  String name, {
  String? existingPath,
}) async {
  if (existingPath != null) {
    await showImportDataDialog(context, type: 'backup', source: existingPath);
    return true;
  }
  final dir = await Directory.systemTemp.createTemp('legava_shared_zip_');
  try {
    final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes);
    if (!context.mounted) return false;
    await showImportDataDialog(context, type: 'backup', source: file.path);
    return true;
  } finally {
    await _deleteSharedTempDirectory(dir);
  }
}

Future<bool> _importSharedByAssociation(
  BuildContext context,
  Uint8List bytes,
  String name, {
  String? existingPath,
}) async {
  if (existingPath != null) {
    final location = Uri(
      path: '/fileAssociation',
      queryParameters: {'path': existingPath},
    ).toString();
    final result = await appRouter.push<bool>(location);
    return result ?? false;
  }
  final dir = await Directory.systemTemp.createTemp('legava_shared_other_');
  try {
    final safeName = name.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes);
    final location = Uri(
      path: '/fileAssociation',
      queryParameters: {'path': file.path},
    ).toString();
    final result = await appRouter.push<bool>(location);
    return result ?? false;
  } finally {
    await _deleteSharedTempDirectory(dir);
  }
}

Future<void> _deleteSharedTempDirectory(Directory dir) async {
  try {
    if (await dir.exists()) await dir.delete(recursive: true);
  } catch (e) {
    AppLog().put('清理分享临时目录失败: ${dir.path}', error: e);
  }
}

Future<void> _saveSharedFont(Uint8List bytes, String name) async {
  // 与字体设置页 _importFont 用同一目录，导入后列表可见
  final folder = AppConfig.instance.fontFolder;
  final dir = Directory(
    folder != null && folder.isNotEmpty ? folder : await AppPaths.fontDir,
  );
  if (!await dir.exists()) await dir.create(recursive: true);
  var target = File('${dir.path}${Platform.pathSeparator}$name');
  if (await target.exists()) {
    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final ext = dot > 0 ? name.substring(dot) : '';
    var i = 1;
    while (await target.exists()) {
      target = File('${dir.path}${Platform.pathSeparator}$base ($i)$ext');
      i++;
    }
  }
  await target.writeAsBytes(bytes);
}

/// 分享文件接收页
class SharedFilesActivity extends ConsumerStatefulWidget {
  const SharedFilesActivity({
    super.key,
    required this.uris,
    this.cleanupOnExit = false,
  });

  final List<String> uris;

  /// uris 是本端预先复制到沙盒的临时副本（拖拽落盘 / iOS inbox），
  /// 退出时清理，避免「取消不保存」仍在内部文件留下文件。
  final bool cleanupOnExit;

  @override
  ConsumerState<SharedFilesActivity> createState() =>
      _SharedFilesActivityState();
}

class _SharedFilesActivityState extends ConsumerState<SharedFilesActivity> {
  static const MethodChannel _saf = MethodChannel('com.legava.app/saf');

  final TextEditingController _folderController = TextEditingController();
  bool _busy = false;
  String? _error;

  /// 检测到的可导入类型对应的按钮文案（null = 无可导入内容，隐藏按钮）
  String? _importLabel;

  @override
  void initState() {
    super.initState();
    _folderController.text = 'import';
    unawaited(_detectImportType());
  }

  /// 根据文件内容检测导入类型，决定按钮文案。
  /// 不能只按扩展名：.txt 可能是书也可能是纯文本书源。
  Future<void> _detectImportType() async {
    String? label;
    try {
      for (final uri in widget.uris) {
        final name = _displayName(uri).toLowerCase();
        if (name.endsWith('.zip') || isBackupFileName(name)) {
          label = AppI18n.t('restore_backup');
          break;
        }
        if (name.endsWith('.ttf') || name.endsWith('.otf')) {
          label = AppI18n.t('import_font');
          continue;
        }
        final bytes = await _readBytes(uri);
        // iOS 分享的 JSON 可能带 UTF-8 BOM，而 String.trimLeft 不去除 \uFEFF
        final decoded = utf8.decode(bytes, allowMalformed: true);
        final trimmed =
            (decoded.startsWith('\uFEFF') ? decoded.substring(1) : decoded)
                .trimLeft();
        if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
          final decoded = jsonDecode(trimmed);
          final type = decoded is Map<String, dynamic>
              ? AssociationImportHelper.detectType(decoded)
              : decoded is List && decoded.isNotEmpty
              ? AssociationImportHelper.detectType(
                  decoded.first as Map<String, dynamic>,
                )
              : null;
          label = type == null ? null : _labelForType(type);
          break;
        }
        if (isSupportedBookFile(name)) {
          label = AppI18n.t('import_book');
          break;
        }
      }
    } catch (_) {
      label = null;
    }
    if (mounted) setState(() => _importLabel = label);
  }

  /// 类型 → 按钮文案（复用各类导入对话框已有的 i18n key）
  String _labelForType(String type) => switch (type) {
    'bookSource' => AppI18n.t('import_book_source'),
    'rssSource' => AppI18n.t('import_rss_source'),
    'replaceRule' => AppI18n.t('import_replace_rule'),
    'theme' => AppI18n.t('import_theme'),
    'dictRule' => AppI18n.t('import_dict_rule'),
    'txtRule' => AppI18n.t('import_txt_toc_rule'),
    'httpTTS' => AppI18n.t('import_http_tts'),
    'highlightRule' => AppI18n.t('import_highlight_rule'),
    'autoTask' => AppI18n.t('import_auto_task'),
    'bookshelf' => AppI18n.t('import_bookshelf'),
    _ => AppI18n.t('import'),
  };

  @override
  void dispose() {
    _folderController.dispose();
    // 拖拽落盘 / iOS inbox 都是本端预先复制的临时副本。窗口退出时文件已
    // 读完（导入/保存都另写了目标位置），清掉它们，否则「取消不保存」
    // 也会在内部 import 目录留下文件并永久堆积。
    if (widget.cleanupOnExit) {
      for (final uri in widget.uris) {
        unawaited(_deleteTempFile(uri));
      }
    }
    super.dispose();
  }

  Future<void> _deleteTempFile(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // 清理失败不影响主流程（下次启动可再清）
    }
  }

  /// 读取分享文件的字节：Android content:// 走 SAF，iOS/桌面普通路径
  Future<Uint8List> _readBytes(String uri) async {
    if (uri.startsWith('content://')) {
      final bytes = await _saf.invokeListMethod<int>('readBytes', {'uri': uri});
      if (bytes == null) throw Exception('SAF read failed');
      return Uint8List.fromList(bytes);
    }
    return File(localPathFromSharedUri(uri)).readAsBytes();
  }

  /// 从 URI 提取安全文件名。content:// 可能没有可读名字，
  /// 此时用 content 的 document id 兜底，保证不落空名。
  String _displayName(String uri) {
    String raw;
    if (uri.startsWith('content://')) {
      final parsed = Uri.tryParse(uri);
      raw = parsed?.queryParameters['display_name'] ?? '';
      if (raw.isEmpty) {
        final segments = uri.split(RegExp(r'[/:]'));
        for (var i = segments.length - 1; i >= 0; i--) {
          if (segments[i].contains('.')) {
            raw = segments[i];
            break;
          }
        }
      }
      if (raw.isEmpty) {
        final parts = parsed?.pathSegments.where((s) => s.isNotEmpty).toList();
        raw = (parts != null && parts.isNotEmpty) ? parts.last : 'shared_file';
      }
    } else {
      raw = localPathFromSharedUri(uri).split(Platform.pathSeparator).last;
    }
    // 去掉路径分隔符与 Windows 非法字符，避免写盘失败
    final safe = raw.replaceAll(RegExp(r'[\\/:*?"<>|\r\n]'), '_').trim();
    return safe.isEmpty ? 'shared_file' : safe;
  }

  /// 保存到内部文件管理器（默认 legava/import，可改子目录）
  Future<void> _saveToInternalFolder() async {
    final sub = _folderController.text.trim().isEmpty
        ? 'import'
        : _folderController.text.trim();
    if (sub.contains('..') || sub.contains('/') || sub.contains('\\')) {
      AppToast.showMessage(AppI18n.t('invalid_folder_name'));
      return;
    }
    setState(() => _busy = true);
    try {
      final root = await AppPaths.root;
      final dir = Directory('$root${Platform.pathSeparator}$sub');
      if (!await dir.exists()) await dir.create(recursive: true);
      var saved = 0;
      for (final uri in widget.uris) {
        try {
          final name = _displayName(uri);
          var target = File('${dir.path}${Platform.pathSeparator}$name');
          if (await target.exists()) {
            final dot = name.lastIndexOf('.');
            final base = dot > 0 ? name.substring(0, dot) : name;
            final ext = dot > 0 ? name.substring(dot) : '';
            var i = 1;
            while (await target.exists()) {
              target = File(
                '${dir.path}${Platform.pathSeparator}$base ($i)$ext',
              );
              i++;
            }
          }
          await target.writeAsBytes(await _readBytes(uri));
          saved++;
        } catch (e) {
          // 单个文件失败不影响其余文件
          AppLog().put('保存单个分享文件失败: $uri', error: e);
        }
      }
      if (saved == 0) throw StateError('没有文件保存成功');
      if (mounted) {
        AppToast.showMessage(AppI18n.t('save_success'));
        Navigator.of(context).pop();
      }
    } catch (e) {
      AppLog().put('保存分享文件失败', error: e);
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 导入：按文件类型分流。返回是否处理成功。
  Future<bool> _importFiles() async {
    for (final uri in widget.uris) {
      final name = _displayName(uri).toLowerCase();
      final bytes = await _readBytes(uri);
      if (name.endsWith('.zip')) {
        // 备份 zip：落临时文件后直接弹恢复确认框
        if (!await _importBackup(bytes, _displayName(uri))) return false;
      } else if (name.endsWith('.ttf') || name.endsWith('.otf')) {
        await _saveFont(bytes, _displayName(uri));
      } else {
        // 其余一律交给文件关联页按**内容**判定：
        // .txt 可能是书也可能是纯文本书源，按扩展名猜会判错。
        // fileAssociation 已覆盖 14 种书籍格式 + 9 类 JSON 源。
        if (!await _importByAssociation(bytes, _displayName(uri))) return false;
      }
    }
    return true;
  }

  /// 备份 zip：直接弹恢复确认框（fileAssociation 不处理二进制 zip）
  Future<bool> _importBackup(Uint8List bytes, String name) =>
      _importSharedBackup(context, bytes, name);

  Future<bool> _importByAssociation(Uint8List bytes, String name) =>
      _importSharedByAssociation(context, bytes, name);

  Future<void> _saveFont(Uint8List bytes, String name) =>
      _saveSharedFont(bytes, name);

  Future<void> _onImportPressed() async {
    setState(() => _busy = true);
    try {
      final ok = await _importFiles();
      if (mounted && ok) Navigator.of(context).pop();
    } catch (e) {
      AppLog().put('分享文件导入失败', error: e);
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppI18n.t('receive_shared_files'))),
      body: _busy
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppI18n.t('shared_files_count'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: widget.uris.isEmpty
                        ? EmptyView(text: AppI18n.t('no_file_data'))
                        : ListView.builder(
                            itemCount: widget.uris.length,
                            itemBuilder: (context, i) => ListTile(
                              leading: const Icon(Icons.insert_drive_file),
                              title: Text(_displayName(widget.uris[i])),
                              subtitle: Text(widget.uris[i]),
                            ),
                          ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  TextField(
                    controller: _folderController,
                    decoration: InputDecoration(
                      labelText: AppI18n.t('save_folder'),
                      hintText: 'import',
                      prefixIcon: const Icon(Icons.folder_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_importLabel != null)
                    FilledButton.icon(
                      onPressed: _onImportPressed,
                      icon: const Icon(Icons.file_upload_outlined),
                      label: Text(_importLabel!),
                    ),
                  if (_importLabel != null) const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saveToInternalFolder,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(AppI18n.t('save_to_internal_folder')),
                  ),
                ],
              ),
            ),
    );
  }
}
