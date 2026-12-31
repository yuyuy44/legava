/// 文件关联 Screen - FileAssociationActivity.kt (220行)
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
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../constants/app_log.dart';
import '../../helpers/storage/backup_json.dart';
import 'association_import_helper.dart';
import '../../utils/book_import_helper.dart'
    show importBookFile, kSupportedBookExtensions;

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

import 'package:legava/utils/app_i18n.dart';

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
  bool _success = false;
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
                  Icon(
                    _success ? Icons.check_circle_outline : Icons.error_outline,
                    size: 64,
                    color: _success ? Colors.green : Colors.red,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _success
                        ? AppI18n.t('success')
                        : (_errorMessage ?? 'unknown_error'.getString(context)),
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
  /// : FileAssociationActivity.onActivityCreated() L62-129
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
  /// : FileAssociationViewModel.dispatchIntent() L19-43
  Future<void> _handleLocalFile(String filePath) async {
    try {
      // 本地路径由本页直接分流；不要再调 dispatchIntent，否则 JSON 会
      // 被 viewmodel 先导入一次，再在这里导入第二次。
      final displayPath = filePath.startsWith('file://')
          ? Uri.parse(filePath).toFilePath()
          : filePath;
      final fileName = displayPath.split(RegExp(r'[\\/]')).last;

      // 备份单文件（含 config.xml / videoConfig.xml）优先于 xml 书籍规则分流
      if (isBackupFileName(fileName)) {
        AppLog().put('分享导入识别为单份备份文件: $fileName');
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _success = true;
          _errorMessage = null;
        });
        _showImportDialog('backup', displayPath);
        return;
      }

      // 先按扩展名分流：EPUB/MOBI/PDF 等二进制文件不需要 UTF-8 解码，
      // 更不能被整本 decode 成巨大字符串后再判断是不是 JSON。
      if (_isBookFile(fileName)) {
        await _importBookFile(displayPath);
        return;
      }

      // 普通路径 / file:// / Android content:// 都通过读取助手读取文本。
      String content = '';
      try {
        content = await AssociationImportHelper.importFromUri(filePath);
      } catch (_) {
        // 读不出来时按不支持类型处理
      }
      final trimmed = content.trimLeft();
      AppLog().put(
        '分享导入读取文件: $fileName, 字节数=${content.length}, 前缀=${trimmed.isEmpty ? '' : trimmed.substring(0, trimmed.length < 24 ? trimmed.length : 24)}',
      );

      if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
        await _importJsonText(content);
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
    // 与拖拽导入共用同一份扩展名集合，避免两处列表割裂
    return kSupportedBookExtensions.any(
      (ext) => fileName.toLowerCase().endsWith('.$ext'),
    );
  }

  /// 导入已读取的 JSON 文本
  Future<void> _importJsonText(String content) async {
    try {
      final notifier = ref.read(fileAssociationViewModelProvider.notifier);
      await notifier.importJsonText(content);
      // 不依赖 Riverpod 监听器：直接读取解析结果并同步弹出导入对话框，
      // 避免 iOS 真机上 keepAlive provider 状态通知时机导致对话框丢失。
      final importData = ref.read(fileAssociationViewModelProvider).importData;
      if (importData == null || importData.isEmpty) {
        throw StateError('未识别的导入类型');
      }
      final entry = importData.entries.first;
      AppLog().put('分享导入识别类型: ${entry.key}');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _success = true;
        _errorMessage = null;
      });
      _showImportDialog(entry.key, entry.value);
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
      // 跨平台统一先复制到内部 books 目录再入库；临时 inbox 文件退出即删，
      // 直接把 inbox 路径写进书籍表会导致重启后文件不存在。
      final book = await importBookFile(filePath);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _success = true;
        _errorMessage = null;
      });

      // 显示成功提示；点「完成」后直接回到书架，同时关闭接收分享窗口。
      // 不跳书籍详情页：分享导入的冷启动场景没有书架作为返回目标。
      _showSuccessDialog(
        AppI18n.t('success'),
        I18nFmt.bookImportedFormat(book.name),
        onConfirm: () => context.go('/'),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _success = false;
        _errorMessage = I18nFmt.importBookFailedFormat(e);
      });
    }
  }

  /// 显示成功对话框
  void _showSuccessDialog(
    String title,
    String message, {
    required VoidCallback onConfirm,
  }) {
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                onConfirm();
              },
              child: Text('confirm'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示导入对话框
  ///
  /// : FileAssociationActivity.successLive L73-82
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
        // ImportDataDialog：书单导入前先确认
        unawaited(
          showImportDataDialog(
            context,
            type: 'bookshelf',
            source: json,
            jsonText: json,
          ).then((_) => _finishImport()),
        );
        return;
      case 'backup':
        // 分享的备份 zip：确认后走 Restore.restore
        unawaited(
          showImportDataDialog(
            context,
            type: 'backup',
            source: json,
          ).then((_) => _finishImport()),
        );
        return;
      default:
        // 不支持的类型，显示错误提示（同时给底层页一个明确文案，不落「未知错误」）
        final message = I18nFmt.unsupportedImportTypeFormat(type);
        if (mounted) {
          setState(() {
            _isLoading = false;
            _success = false;
            _errorMessage = message;
          });
        }
        _showErrorDialog(AppI18n.t('error'), message);
        return;
    }

    // 显示对话框；对齐上游各 Import*Dialog 的 finishOnDismiss = true：
    // 对话框关闭即结束本页，避免底层残留「未知错误」页（iOS 分享尤其明显）。
    unawaited(
      showDialog(context: context, builder: (_) => dialog).then((_) {
        _finishImport();
      }),
    );
  }

  /// 导入对话框关闭后清理状态并结束本页，同时把成功结果交回分享接收页。
  void _finishImport() {
    ref.read(fileAssociationViewModelProvider.notifier).clearImportData();
    if (!mounted) return;
    context.pop(true);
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
}
