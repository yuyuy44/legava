/// 文件关联 Screen - 对应原项目 FileAssociationActivity.kt (220行)
///
/// 功能：
/// - 文件关联处理
/// - 权限请求
/// - 书籍导入（需要选择保存目录）
/// - 各种导入对话框的显示
/// - 在线导入跳转
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'association_import_helper.dart';

import 'package:legava/ui/association/import_book_source_dialog.dart';
import 'package:legava/ui/association/import_dict_rule_dialog.dart';
import 'package:legava/ui/association/import_http_tts_dialog.dart';
import 'package:legava/ui/association/import_replace_rule_dialog.dart';
import 'package:legava/ui/association/import_rss_source_dialog.dart';
import 'package:legava/ui/association/import_theme_dialog.dart';
import 'package:legava/ui/association/import_txt_toc_rule_dialog.dart';
import 'package:legava/ui/association/on_line_import_activity.dart';
import 'package:legava/ui/auto_task/import_auto_task_dialog.dart';
import 'package:legava/ui/highlight/import_highlight_rule_dialog.dart';

import 'import_data_dialog.dart';

import 'package:path_provider/path_provider.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../constants/prefer_key.dart';
import '../../helpers/config/app_config.dart';
import '../../view_models/local_book.dart';
import 'file_association_view_model.dart';

/// 文件关联 Screen
class FileAssociationActivity extends ConsumerStatefulWidget {
  /// 文件路径或 URL
  final String filePath;

  const FileAssociationActivity({super.key, required this.filePath});

  @override
  ConsumerState<FileAssociationActivity> createState() =>
      _FileAssociationActivityState();
}

class _FileAssociationActivityState
    extends ConsumerState<FileAssociationActivity> {
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // 初始化时处理文件
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_handleFileAssociation());
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 监听 importData 状态变化，显示对应的导入对话框
    ref.listen(fileAssociationViewModelProvider, (previous, next) {
      if (next.importData != null && next.importData != previous?.importData) {
        final entry = next.importData!.entries.first;
        final type = entry.key;
        final json = entry.value;

        // 根据类型显示对应的对话框
        _showImportDialog(type, json);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('file_association'.getString(context))),
      body: Center(
        child: _isLoading
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('processing_file'.getString(context)),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text(
                    _errorMessage ?? 'unknown_error'.getString(context),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('back'.getString(context)),
                  ),
                ],
              ),
      ),
    );
  }

  /// 处理文件关联
  ///
  /// 对应原项目: FileAssociationActivity.onActivityCreated() L62-129
  Future<void> _handleFileAssociation() async {
    try {
      // 判断是本地文件还是在线 URL
      if (widget.filePath.startsWith('http://') ||
          widget.filePath.startsWith('https://')) {
        // 在线导入
        await _handleOnlineImport(widget.filePath);
      } else {
        // 本地文件
        await _handleLocalFile(widget.filePath);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = I18nFmt.cannotOpenFileFormat(e);
      });
    }
  }

  /// 处理在线导入
  Future<void> _handleOnlineImport(String url) async {
    if (!mounted) return;

    // 跳转到 OnLineImportScreen
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => OnLineImportActivity(url: url)),
    );
  }

  /// 处理本地文件
  ///
  /// 对应原项目: FileAssociationViewModel.dispatchIntent() L19-43
  Future<void> _handleLocalFile(String filePath) async {
    try {
      // 本地路径由本页直接分流；不要再调 dispatchIntent，否则 JSON 会
      // 被 viewmodel 先导入一次，再在这里导入第二次。
      final displayPath = filePath.startsWith('file://')
          ? Uri.parse(filePath).toFilePath()
          : filePath;
      final fileName = displayPath.split(RegExp(r'[\\/]')).last;

      // 统一走读取助手：普通路径 / file:// / Android content:// 都能读。
      String content = '';
      try {
        content = await AssociationImportHelper.importFromUri(filePath);
      } catch (_) {
        // 读不出来时继续按书籍文件判断
      }
      final trimmed = content.trimLeft();

      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        await _importJsonText(content);
      } else if (_isBookFile(fileName)) {
        await _importBookFile(displayPath);
      } else {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _errorMessage = I18nFmt.unsupportedFileTypeFormat(fileName);
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = I18nFmt.processFileFailedFormat(e);
      });
    }
  }

  /// 判断是否为书籍文件
  bool _isBookFile(String fileName) {
    // 支持的书籍文件扩展名（对齐原项目 AppPattern.bookFileRegex）
    final bookExtensions = [
      '.epub',
      '.pdf',
      '.txt',
      '.mobi',
      '.umd',
      '.azw3',
      '.azw',
      '.fb2',
      '.html',
      '.htm',
      '.xml',
      '.xhtml',
      '.mht',
      '.mhtml',
    ];
    return bookExtensions.any((ext) => fileName.toLowerCase().endsWith(ext));
  }

  /// 导入已读取的 JSON 文本
  Future<void> _importJsonText(String content) async {
    try {
      final notifier = ref.read(fileAssociationViewModelProvider.notifier);
      // importJsonText 会触发 onImportSuccess，进而设置 importData 状态；
      // didChangeDependencies 中的监听器会自动显示对应导入对话框。
      await notifier.importJsonText(content);

      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = I18nFmt.importJsonFailedFormat(e);
      });
    }
  }

  /// 导入书籍文件
  Future<void> _importBookFile(String filePath) async {
    try {
      // 1. 检查是否已设置默认书籍目录（对应原项目 Line 134-145）
      final defaultBookTreeUri = AppConfig.instance.prefs.getString(
        PreferKey.defaultBookTreeUri,
      );

      if (defaultBookTreeUri == null || defaultBookTreeUri.isEmpty) {
        // 2. 如果没有默认目录，显示目录选择对话框（对应原项目 localBookTreeSelect）
        if (!mounted) return;
        final confirmed = await _showDirectorySelectionDialog();
        if (!confirmed) return;

        // 使用系统默认目录（对应原项目 Line 134-145）
        // 跨平台实现：使用 path_provider 获取应用文档目录
        final appDocDir = await getApplicationDocumentsDirectory();
        final defaultDir = appDocDir.path;

        // 保存默认目录配置
        unawaited(
          AppConfig.instance.prefs.setString(
            PreferKey.defaultBookTreeUri,
            defaultDir,
          ),
        );
      }

      // 3. 调用 LocalBookUtils.importFile 导入书籍（对应原项目 Line 153, 177, 195）
      final book = await LocalBookUtils.importFile(filePath);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      // 4. 跳转到书籍详情页（对应原项目 Line 93-94）
      // 使用 go_router 导航到书籍详情页
      if (!mounted) return;

      // 显示成功提示
      _showSuccessDialog(
        AppI18n.t('success'),
        I18nFmt.bookImportedFormat(book.name),
      );

      // 延迟关闭对话框并跳转到书籍详情页
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        // 先关闭当前对话框
        Navigator.of(context).pop();
        // 再关闭 FileAssociationActivity
        Navigator.of(context).pop();
        // 跳转到书籍详情页
        unawaited(context.push('/book/${Uri.encodeComponent(book.bookUrl)}'));
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = I18nFmt.importBookFailedFormat(e);
      });
    }
  }

  /// 显示成功对话框
  void _showSuccessDialog(String title, String message) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示导入对话框
  ///
  /// 对应原项目: FileAssociationActivity.successLive L73-82
  void _showImportDialog(String type, String json) {
    Widget dialog;

    switch (type) {
      case 'bookSource':
        dialog = ImportBookSourceDialog(source: json);
        break;
      case 'rssSource':
        dialog = ImportRssSourceDialog(source: json);
        break;
      case 'replaceRule':
        dialog = ImportReplaceRuleDialog(source: json);
        break;
      case 'theme':
        dialog = ImportThemeDialog(source: json);
        break;
      case 'dictRule':
        dialog = ImportDictRuleDialog(source: json);
        break;
      case 'txtRule':
        dialog = ImportTxtTocRuleDialog(source: json);
        break;
      case 'httpTTS':
        dialog = ImportHttpTtsDialog(source: json);
        break;
      case 'highlightRule':
        dialog = ImportHighlightRuleDialog(initialText: json);
        break;
      case 'autoTask':
        dialog = ImportAutoTaskDialog(source: json);
        break;
      case 'bookshelf':
        // 上游 ImportDataDialog：书单导入前先确认
        unawaited(
          showImportDataDialog(
            context,
            type: 'bookshelf',
            source: json,
            jsonText: json,
          ),
        );
        return;
      case 'backup':
        // 分享的备份 zip：确认后走 Restore.restore
        unawaited(showImportDataDialog(context, type: 'backup', source: json));
        return;
      default:
        // 不支持的类型，显示错误提示
        _showErrorDialog(
          AppI18n.t('error'),
          I18nFmt.unsupportedImportTypeFormat(type),
        );
        return;
    }

    // 显示对话框
    unawaited(
      showDialog(context: context, builder: (_) => dialog).then((_) {
        // 对话框关闭后，清空 importData 状态
        ref.read(fileAssociationViewModelProvider.notifier).clearImportData();
      }),
    );
  }

  /// 显示错误对话框
  void _showErrorDialog(String title, String message) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示目录选择对话框
  ///
  /// 对应原项目: FileAssociationActivity.localBookTreeSelect L41-52
  ///
  /// 原项目逻辑:
  /// - 用户选择目录树(treeUri)成功 -> 保存 defaultBookTreeUri, 调用 importBook(treeUri, uri)
  /// - 用户未选择目录树(treeUri == null) -> 读取 storageHelp.md 作为 toastOnUi 提示, 调用 importBook(null, uri)
  ///
  /// Flutter 实现: 由于跨平台目录选择器需要 FilePickerDialog, 此处先显示 storageHelp.md 内容的
  /// 确认对话框, 用户确认后通过 path_provider 获取应用文档目录作为默认存储位置.
  Future<bool> _showDirectorySelectionDialog() async {
    // 加载 storageHelp.md 内容（对应原项目 Line 47: String(assets.open("storageHelp.md").readBytes())）
    final storageHelp = await _loadStorageHelp();

    if (!mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('select_book_dir'.getString(dialogContext)),
        content: SizedBox(
          width: double.maxFinite,
          height: 240,
          child: SingleChildScrollView(
            child: MarkdownBody(
              data: storageHelp,
              selectable: true,
              styleSheet: MarkdownStyleSheet(p: const TextStyle(fontSize: 14)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('resume'.getString(dialogContext)),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  /// 加载 storageHelp.md 内容（对应原项目 assets.open("storageHelp.md").readBytes()）
  ///
  /// 加载失败时返回兜底提示文本
  Future<String> _loadStorageHelp() async {
    try {
      return await rootBundle.loadString('assets/docs/storageHelp.md');
    } catch (_) {
      return AppI18n.t('storage_help_fallback');
    }
  }
}
