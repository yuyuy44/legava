/// 网络导入 Screen - 对应原项目 OnLineImportActivity.kt (115行)
///
/// 功能：
/// - 网络一键导入
/// - 格式: legado://import/{path}?src={url}
/// - 根据路径类型显示不同的导入对话框
library;

import 'package:legava/utils/app_toast.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';

import 'add_to_bookshelf_dialog.dart';
import 'import_dict_rule_dialog.dart';
import 'import_http_tts_dialog.dart';
import 'import_theme_dialog.dart';
import 'on_line_import_view_model.dart';
import 'import_book_source_dialog.dart';
import 'import_replace_rule_dialog.dart';
import 'import_rss_source_dialog.dart';
import 'import_txt_toc_rule_dialog.dart';
import '../auto_task/import_auto_task_dialog.dart';

/// 网络导入 Screen
class OnLineImportActivity extends ConsumerStatefulWidget {
  /// URL
  final String url;

  const OnLineImportActivity({super.key, required this.url});

  @override
  ConsumerState<OnLineImportActivity> createState() =>
      _OnLineImportActivityState();
}

class _OnLineImportActivityState extends ConsumerState<OnLineImportActivity> {
  @override
  void initState() {
    super.initState();
    // 初始化时处理导入
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_handleImport());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('import_on_line'.getString(context))),
      body: const Center(child: CircularProgressIndicator()),
    );
  }

  /// 处理导入
  ///
  /// 对应原项目: OnLineImportActivity.onActivityCreated() L22-103
  Future<void> _handleImport() async {
    try {
      // 如果是直接的 HTTP/HTTPS URL，自动判断类型并导入
      if (widget.url.startsWith('http://') ||
          widget.url.startsWith('https://')) {
        await _determineType(widget.url);
        return;
      }

      // 解析 legado:// 或 yuedu:// 协议的 URL
      final uri = Uri.parse(widget.url);
      final srcUrl = uri.queryParameters['src'];

      if (srcUrl == null || srcUrl.isEmpty) {
        if (!mounted) return;
        Navigator.of(context).pop();
        return;
      }

      // 根据路径类型处理
      final path = uri.path;

      switch (path) {
        case '/bookSource':
          await _showImportDialog(ImportBookSourceDialog(source: srcUrl));
          break;
        case '/rssSource':
          await _showImportDialog(ImportRssSourceDialog(source: srcUrl));
          break;
        case '/replaceRule':
          await _showImportDialog(ImportReplaceRuleDialog(source: srcUrl));
          break;
        case '/textTocRule':
          await _showImportDialog(ImportTxtTocRuleDialog(source: srcUrl));
          break;
        case '/httpTTS':
          await _showImportDialog(ImportHttpTtsDialog(source: srcUrl));
          break;
        case '/dictRule':
          await _showImportDialog(ImportDictRuleDialog(source: srcUrl));
          break;
        case '/theme':
          await _showImportDialog(ImportThemeDialog(source: srcUrl));
          break;
        case '/autoTask':
          await _showImportDialog(ImportAutoTaskDialog(source: srcUrl));
          break;
        case '/readConfig':
          // 导入阅读配置
          await _importReadConfig(srcUrl);
          break;
        case '/addToBookshelf':
          await _showImportDialog(AddToBookshelfDialog(bookUrl: srcUrl));
          break;
        case '/importonline':
          await _handleImportOnline(uri.host, srcUrl);
          break;
        default:
          // 自动判断类型
          await _determineType(srcUrl);
          break;
      }
    } catch (e) {
      if (!mounted) return;

      _showErrorDialog(AppI18n.t('error'), e.toString());
    }
  }

  /// 处理网络导入
  Future<void> _handleImportOnline(String host, String url) async {
    switch (host) {
      case 'booksource':
        await _showImportDialog(ImportBookSourceDialog(source: url));
        break;
      case 'rsssource':
        await _showImportDialog(ImportRssSourceDialog(source: url));
        break;
      case 'replace':
        await _showImportDialog(ImportReplaceRuleDialog(source: url));
        break;
      default:
        await _determineType(url);
        break;
    }
  }

  /// 自动判断类型并导入
  ///
  /// 对应原项目: OnLineImportViewModel.determineType() L78-109
  /// 根据判断的类型显示对应的导入对话框
  Future<void> _determineType(String url) async {
    try {
      final notifier = ref.read(onLineImportViewModelProvider.notifier);
      final importType = await notifier.determineType(url);

      if (!mounted) return;

      if (importType == null) {
        _showErrorDialog(
          AppI18n.t('error'),
          AppI18n.t('unrecognized_import_type'),
        );
        return;
      }

      // 根据类型显示对应的导入对话框
      switch (importType) {
        case 'bookSource':
          await _showImportDialog(ImportBookSourceDialog(source: url));
          break;
        case 'rssSource':
          await _showImportDialog(ImportRssSourceDialog(source: url));
          break;
        case 'replaceRule':
          await _showImportDialog(ImportReplaceRuleDialog(source: url));
          break;
        case 'httpTTS':
          await _showImportDialog(ImportHttpTtsDialog(source: url));
          break;
        case 'dictRule':
          await _showImportDialog(ImportDictRuleDialog(source: url));
          break;
        case 'txtRule':
          await _showImportDialog(ImportTxtTocRuleDialog(source: url));
          break;
        case 'theme':
          await _showImportDialog(ImportThemeDialog(source: url));
          break;
        case 'readConfig':
          await _importReadConfig(url);
          break;
        default:
          _showErrorDialog(
            AppI18n.t('error'),
            I18nFmt.unsupportedImportTypeFormat(importType),
          );
          break;
      }
    } catch (e) {
      if (!mounted) return;

      _showErrorDialog(AppI18n.t('error'), e.toString());
    }
  }

  /// 导入阅读配置
  Future<void> _importReadConfig(String url) async {
    try {
      final notifier = ref.read(onLineImportViewModelProvider.notifier);
      final bytes = await notifier.getBytes(url);
      if (bytes == null || !mounted) return;

      // 上游 confirmReadConfigImport()：导入阅读配置会覆盖现有设置，先确认
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('import'.getString(ctx)),
          content: Text('confirm_read_config_import'.getString(ctx)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('cancel'.getString(ctx)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('ok'.getString(ctx)),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) {
        // 取消时按上游 cancelReadConfigImport() 清掉待导入状态
        notifier.cancelReadConfigImport();
        return;
      }

      await notifier.importReadConfig(bytes);
      if (!mounted) return;
      _showSuccessDialog(
        AppI18n.t('success'),
        AppI18n.t('import_layout_success'),
      );
    } catch (e) {
      if (!mounted) return;

      _showErrorDialog(AppI18n.t('error'), e.toString());
    }
  }

  /// 显示导入对话框
  Future<void> _showImportDialog(Widget dialog) async {
    if (!mounted) return;

    await showDialog(context: context, builder: (context) => dialog);

    if (!mounted) return;
    Navigator.of(context).pop();
  }

  /// 显示成功对话框
  void _showSuccessDialog(String title, String message) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: AppToast.constrainedMessage(message),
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

  /// 显示错误对话框
  void _showErrorDialog(String title, String message) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: AppToast.constrainedMessage(message),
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
