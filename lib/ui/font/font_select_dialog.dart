/// 字体选择对话框 - 对应原 Android 项目的 FontSelectDialog.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_paths.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_drop/file_selector.dart';
import 'package:legava/ui/file/internal_directory_picker.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/string_extensions.dart';

// AppStrings
import 'font_adapter.dart';

import 'package:legava/utils/app_toast.dart';

/// 字体选择对话框回调接口
abstract class FontSelectDialogCallback {
  void selectFont(String path);
  String get curFontPath;
}

/// 字体选择对话框
class FontSelectDialog extends ConsumerStatefulWidget {
  final FontSelectDialogCallback? callback;

  const FontSelectDialog({super.key, this.callback});

  @override
  ConsumerState<FontSelectDialog> createState() => _FontSelectDialogState();
}

class _FontSelectDialogState extends ConsumerState<FontSelectDialog> {
  // Dart RegExp 不支持 (?i) 内联标志，使用 caseInsensitive 参数
  static final RegExp _fontRegex = RegExp(r'.*\.[ot]tf', caseSensitive: false);

  List<FontItem> _fontItems = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadFonts());
  }

  /// 加载字体文件
  Future<void> _loadFonts() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 获取配置的字体文件夹路径
      final fontFolder = AppConfig.instance.fontFolder;

      if (fontFolder == null || fontFolder.isEmpty) {
        // 刻意偏离上游 FontSelectDialog.kt:182-192：上游自动 openFolder()，
        // 本端不自动弹（避免打开设置就被文件管理器打断），由标题栏按钮手动选。
        // 对齐审查请勿改回。
        if (mounted) {
          setState(() => _fontItems = []);
        }
        return;
      }

      // 加载字体文件
      await _loadFontFiles(fontFolder);
    } catch (e) {
      // 对应原项目 AppLog.put("加载字体文件失败\n${it.localizedMessage}", it)
      AppLog().put('加载字体失败\n$e', error: e);
      if (mounted) {
        AppToast.showMessage(I18nFmt.loadFontFailedFormat(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 加载指定路径的字体文件
  Future<void> _loadFontFiles(String folderPath) async {
    try {
      final dir = Directory(folderPath);

      if (!await dir.exists()) {
        throw Exception('字体文件夹不存在: $folderPath');
      }

      // 列出所有字体文件（.ttf 和 .otf）
      final fontFiles = await dir
          .list()
          .where((entity) => entity is File)
          .map((entity) => entity as File)
          .where((file) => _fontRegex.hasMatch(file.path))
          .map(
            (file) => FontItem(
              name: file.path.split(Platform.pathSeparator).last,
              path: file.path,
            ),
          )
          .toList();

      // 获取本地字体（应用内部字体目录）
      final localFonts = await _getLocalFonts();

      // 合并字体列表（去重）
      final mergedFonts = _mergeFontItems(fontFiles, localFonts);

      if (mounted) {
        setState(() {
          _fontItems = mergedFonts;
        });
      }
    } catch (e) {
      // 对应原项目 AppLog.put("加载字体文件失败\n${it.localizedMessage}", it)
      AppLog().put('加载字体文件失败\n$e', error: e);
      if (mounted) {
        AppToast.showMessage(I18nFmt.loadFontFileFailedFormat(e));
      }
    }
  }

  /// 获取本地字体（应用内部字体目录）
  Future<List<FontItem>> _getLocalFonts() async {
    try {
      // 同时扫两处：external/font（对应上游）与 AppPaths.fontDir
      // （外部分享/拖入导入的落点），否则导入成功却不在列表里。
      final dirs = <Directory>[Directory(await AppPaths.fontDir)];
      final externalDir = await getExternalStorageDirectory();
      if (externalDir != null) {
        dirs.add(Directory('${externalDir.path}/font'));
      }

      final fontFiles = <FontItem>[];
      final seen = <String>{};
      for (final dir in dirs) {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list()) {
          if (entity is! File || !_fontRegex.hasMatch(entity.path)) continue;
          final name = entity.path.split(Platform.pathSeparator).last;
          if (seen.add(name)) {
            fontFiles.add(FontItem(name: name, path: entity.path));
          }
        }
      }
      return fontFiles;
    } catch (e) {
      // 获取本地字体失败（原项目无日志）
      return [];
    }
  }

  /// 合并字体列表（去重并按中文排序）
  List<FontItem> _mergeFontItems(List<FontItem> items1, List<FontItem> items2) {
    final items = List<FontItem>.from(items1);

    for (final item2 in items2) {
      var isInFirst = false;
      for (final item1 in items1) {
        if (item2.name == item1.name) {
          isInFirst = true;
          break;
        }
      }
      if (!isInFirst) {
        items.add(item2);
      }
    }

    // 按名称排序（支持中文拼音排序，对应原项目 o1.name.cnCompare(o2.name)）
    items.sort((a, b) => a.name.cnCompare(b.name));

    return items;
  }

  /// 导入字体文件到应用字体目录（对应上游 FontImport.installFontFile）
  ///
  /// 上游做 ttf/otf 校验、临时文件写入、内容去重与唯一命名；
  /// Flutter 这里用 XFile.readAsBytes + 先写 .part 再 rename 等价实现。
  Future<void> _importFont() async {
    try {
      final files = await openFiles(
        acceptedTypeGroups: [
          const XTypeGroup(label: 'Fonts', extensions: ['ttf', 'otf']),
        ],
      );
      if (files.isEmpty || !mounted) return;

      // 与 _loadFonts 用同一目录，否则导入成功但列表里看不到
      final folder = AppConfig.instance.fontFolder;
      final fontDir = Directory(
        folder != null && folder.isNotEmpty ? folder : await AppPaths.fontDir,
      );
      if (!await fontDir.exists()) {
        await fontDir.create(recursive: true);
      }
      if (!mounted) return;
      final wrongFormatMsg = 'wrong_format'.getString(context);

      for (final file in files) {
        final name = file.name.replaceAll(r'\', '/').split('/').last.trim();
        if (!_fontRegex.hasMatch(name)) {
          AppToast.showMessage(wrongFormatMsg);
          continue;
        }
        final bytes = await file.readAsBytes();
        if (bytes.isEmpty) continue;

        var target = File('${fontDir.path}${Platform.pathSeparator}$name');
        if (await target.exists()) {
          // 内容相同则复用，否则生成 name (1).ttf 这样的唯一名
          // Uint8List 的 == 是引用比较，必须逐字节比对
          final existing = await target.readAsBytes();
          var same = existing.length == bytes.length;
          for (var i = 0; same && i < existing.length; i++) {
            same = existing[i] == bytes[i];
          }
          if (same) continue;
          final dot = name.lastIndexOf('.');
          final base = name.substring(0, dot);
          final ext = name.substring(dot);
          var index = 1;
          while (await target.exists()) {
            target = File(
              '${fontDir.path}${Platform.pathSeparator}$base ($index)$ext',
            );
            index++;
          }
        }
        final pending = File('${target.path}.part');
        await pending.writeAsBytes(bytes);
        await pending.rename(target.path);
      }

      if (!mounted) return;
      AppToast.showMessage('success'.getString(context));
      await _loadFonts();
    } catch (e) {
      AppLog().put('导入字体失败: $e', error: e);
      if (!mounted) return;
      AppToast.showMessage(
        e is ArgumentError
            ? 'wrong_format'.getString(context)
            : 'error_read_file'.getString(context),
      );
    }
  }

  /// 打开文件夹选择器（对应原项目 Line 126-133）
  Future<void> _openFolder() async {
    try {
      final String? selectedPath = await pickDirectory(context);

      if (!mounted) return;

      if (selectedPath != null) {
        // 保存选择的字体文件夹路径（对应原项目 Line 56, 67）
        AppConfig.instance.fontFolder = selectedPath;

        // 加载字体文件（对应原项目 Line 68, 148）
        await _loadFontFiles(selectedPath);
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.selectFolderFailedFormat(e));
    }
  }

  /// 显示系统字体选择菜单（对应原项目 Line 107-118）
  Future<void> _showSystemTypefaceMenu() async {
    // 系统字体列表（对应原项目 R.array.system_typefaces）
    final systemTypefaces = ['Default', 'Serif', 'Sans-serif', 'Monospace'];

    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('system_typeface'.getString(context)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: systemTypefaces.length,
            itemBuilder: (context, index) {
              final typeface = systemTypefaces[index];
              return ListTile(
                title: Text(typeface),
                onTap: () => Navigator.pop(context, typeface),
              );
            },
          ),
        ),
      ),
    );

    if (selected != null && mounted) {
      // 保存系统字体设置
      AppConfig.instance.systemTypefaces = selected;

      // 通知回调使用默认字体
      widget.callback?.selectFont('');

      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  /// 处理字体选择
  void _onFontSelect(FontItem fontItem) {
    widget.callback?.selectFont(fontItem.toString());

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.9,
        child: Column(
          children: [
            // 标题栏
            AppBar(
              title: Text('select_font'.getString(context)),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  icon: const Icon(Icons.font_download),
                  onPressed: _showSystemTypefaceMenu,
                  tooltip: 'system_typeface'.getString(context),
                ),
                // iOS 选文件夹走应用内文件管理器（与「导入」单文件不同）
                IconButton(
                  icon: const Icon(Icons.folder_open),
                  onPressed: _openFolder,
                  tooltip: 'other'.getString(context),
                ),
                // 对应上游 menu_import：导入字体到应用字体目录
                IconButton(
                  icon: const Icon(Icons.add_to_photos),
                  onPressed: _importFont,
                  tooltip: 'import_str'.getString(context),
                ),
              ],
            ),

            // 字体列表
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _fontItems.isEmpty
                  ? EmptyView(text: AppI18n.t('no_font_file_hint'))
                  : FontAdapter(
                      fonts: _fontItems,
                      curFontPath: widget.callback?.curFontPath ?? '',
                      callback: FontAdapterCallbackImpl(_onFontSelect),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 字体适配器回调实现
class FontAdapterCallbackImpl implements FontAdapterCallback {
  final void Function(FontItem) _callback;

  FontAdapterCallbackImpl(this._callback);

  @override
  void onFontSelect(FontItem fontItem) {
    _callback(fontItem);
  }
}
