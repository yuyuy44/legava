/// 外部应用分享文件接收窗口
///
/// Android ACTION_SEND/SEND_MULTIPLE 与 iOS 打开方式都会把文件 URI 交给
/// 本页。用户可选「导入源/书/字体」（导入后关闭窗口），或
/// 「保存到内部文件管理器」（默认 legava/import，可改子目录）。
library;

import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/app_log.dart';
import '../../ui/app_router.dart';
import '../../ui/widget/empty_view.dart';
import '../../utils/app_i18n.dart';
import '../../utils/app_paths.dart';
import '../../utils/app_toast.dart';
import '../../utils/book_import_helper.dart';
import '../../view_models/local_book.dart';

/// 分享文件接收页
class SharedFilesActivity extends ConsumerStatefulWidget {
  const SharedFilesActivity({super.key, required this.uris});

  final List<String> uris;

  @override
  ConsumerState<SharedFilesActivity> createState() => _SharedFilesActivityState();
}

class _SharedFilesActivityState extends ConsumerState<SharedFilesActivity> {
  static const MethodChannel _saf = MethodChannel('com.legava.app/saf');

  final TextEditingController _folderController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _folderController.text = 'import';
  }

  @override
  void dispose() {
    _folderController.dispose();
    super.dispose();
  }

  /// 读取分享文件的字节：Android content:// 走 SAF，iOS/桌面普通路径
  Future<Uint8List> _readBytes(String uri) async {
    if (uri.startsWith('content://')) {
      final bytes = await _saf.invokeListMethod<int>('readBytes', {'uri': uri});
      if (bytes == null) throw Exception('SAF read failed');
      return Uint8List.fromList(bytes);
    }
    return File(Uri.decodeComponent(uri)).readAsBytes();
  }

  String _displayName(String uri) {
    if (uri.startsWith('content://')) {
      // Android content URI 通常带 : 或 / 分隔的文件名段
      final segments = uri.split(RegExp(r'[/:]'));
      for (var i = segments.length - 1; i >= 0; i--) {
        if (segments[i].contains('.')) return segments[i];
      }
      return uri.split('/').last;
    }
    return uri.split(Platform.pathSeparator).last;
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
      for (final uri in widget.uris) {
        final name = _displayName(uri);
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
        await target.writeAsBytes(await _readBytes(uri));
      }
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
      if (name.endsWith('.json') || name.endsWith('.url')) {
        // 书源/订阅源等 JSON：交给文件关联页的完整类型判定与对话框
        final text = String.fromCharCodes(bytes);
        if (!await _importJson(text)) return false;
      } else if (name.endsWith('.ttf') || name.endsWith('.otf')) {
        await _saveFont(bytes, _displayName(uri));
      } else if (isSupportedBookFile(name)) {
        // TXT/EPUB 等书籍：先落临时文件再走 LocalBookUtils.importFile
        if (!await _importBook(bytes, _displayName(uri))) return false;
      } else {
        // 其它可解析格式（umd/fb2/备份 zip 等）：复用文件关联页能力
        if (!await _importByAssociation(bytes, _displayName(uri))) return false;
      }
    }
    return true;
  }

  Future<bool> _importJson(String text) async {
    // 复用文件关联页的完整类型判定与导入对话框，避免重复实现
    final dir = await Directory.systemTemp.createTemp('legava_shared_json_');
    final file = File('${dir.path}${Platform.pathSeparator}shared.json');
    await file.writeAsString(text);
    final location = Uri(
      path: '/fileAssociation',
      queryParameters: {'path': file.path},
    ).toString();
    final result = await appRouter.push<bool>(location);
    return result ?? false;
  }

  Future<bool> _importByAssociation(Uint8List bytes, String name) async {
    final dir = await Directory.systemTemp.createTemp('legava_shared_other_');
    final file = File('${dir.path}${Platform.pathSeparator}$name');
    await file.writeAsBytes(bytes);
    final location = Uri(
      path: '/fileAssociation',
      queryParameters: {'path': file.path},
    ).toString();
    final result = await appRouter.push<bool>(location);
    return result ?? false;
  }

  Future<void> _saveFont(Uint8List bytes, String name) async {
    final dir = Directory(await AppPaths.fontDir);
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

  Future<bool> _importBook(Uint8List bytes, String name) async {
    try {
      final dir = await Directory.systemTemp.createTemp('legava_shared_book_');
      final temp = File('${dir.path}${Platform.pathSeparator}$name');
      await temp.writeAsBytes(bytes);
      // 避免与已有书籍 URL 冲突
      await LocalBookUtils.importFile(temp.path);
      return true;
    } catch (e) {
      AppLog().put('分享书籍导入失败', error: e);
      return false;
    }
  }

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
                  FilledButton.icon(
                    onPressed: _onImportPressed,
                    icon: const Icon(Icons.file_upload_outlined),
                    label: Text(AppI18n.t('import_and_close')),
                  ),
                  const SizedBox(height: 8),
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
