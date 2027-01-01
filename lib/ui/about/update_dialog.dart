/// 更新对话框 - 对应原项目 UpdateDialog
///
/// 功能：
/// - 显示新版本信息
/// - 显示更新日志（Markdown 格式）
/// - 调用 PlatformUpdateHelper 触发平台特定下载安装流程
/// - 显示下载进度（Android 平台）
///
/// 对应原项目: io.legado.app.ui.about.UpdateDialog
library;

import 'package:legava/utils/app_toast.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/markdown_theme_bridge.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import 'package:url_launcher/url_launcher.dart';

import '../../helpers/config/local_config.dart';
import '../../helpers/update/android_update_helper.dart';
import '../../helpers/update/app_update.dart';
import '../../helpers/update/platform_update_helper.dart';
import '../../utils/app_i18n.dart';

/// 更新对话框
///
/// 对应原项目 UpdateDialog.kt:
/// - title: newVersion (版本号)
/// - body: updateBody (更新日志 Markdown)
/// - 菜单按钮: menu_download → 调用 Download.start(context, url, name)
///
/// Flutter 优化：
/// - 用按钮替代菜单，提供"取消"和"下载更新"两个明确动作
/// - 实时显示下载进度（AndroidUpdateHelper.progressStream）
/// - 自动调用 PlatformUpdateHelper 分发到各平台助手
class UpdateDialog extends StatefulWidget {
  /// 更新信息
  final UpdateInfo updateInfo;

  const UpdateDialog({super.key, required this.updateInfo});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  /// 当前下载进度（0.0 - 1.0），null 表示未开始下载
  double? _progress;

  /// 是否正在下载
  bool _downloading = false;

  /// 进度流订阅
  StreamSubscription<double>? _progressSub;

  @override
  void dispose() {
    unawaited(_progressSub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final updateInfo = widget.updateInfo;
    final title = '${AppI18n.t('new_version')} ${updateInfo.tagName}';
    final body = updateInfo.updateLog;

    // 上游 UpdateDialog.kt:88-110 的菜单项：多下载源、浏览器打开、忽略版本
    final sources = <String, String>{
      if (updateInfo.downloadUrl.isNotEmpty)
        'download_update': updateInfo.downloadUrl,
      if (updateInfo.backupDownloadUrl != null)
        'download_backup': updateInfo.backupDownloadUrl!,
      if (updateInfo.mirrorDownloadUrl != null)
        'download_mirror': updateInfo.mirrorDownloadUrl!,
      if (updateInfo.alternateMirrorDownloadUrl != null)
        'download_alternate_mirror': updateInfo.alternateMirrorDownloadUrl!,
    };
    final metadata = _buildMetadata(updateInfo);

    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text(title)),
          if (!updateInfo.isBeta)
            PopupMenuButton<String>(
              itemBuilder: (_) => [
                for (final entry in sources.entries)
                  PopupMenuItem(
                    value: entry.value,
                    child: Text(AppI18n.t(entry.key)),
                  ),
                PopupMenuItem(
                  value: '__open_browser',
                  child: Text(AppI18n.t('open_in_browser')),
                ),
                PopupMenuItem(
                  value: '__ignore',
                  child: Text(AppI18n.t('ignore_this_version')),
                ),
              ],
              onSelected: (value) => _onMenuSelected(value, updateInfo),
            ),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            if (metadata != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  metadata,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Expanded(
              child: body.isEmpty
                  ? EmptyView(text: AppI18n.t('update_log'))
                  : MarkdownBody(
                      data: body,
                      selectable: true,
                      styleSheet: markdownStyleSheet(Theme.of(context)),
                    ),
            ),
            if (_downloading && _progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: LinearProgressIndicator(value: _progress, minHeight: 6),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            // 下载进行中时取消下载（对应原项目 DownloadService.removeDownload）
            if (_downloading) {
              AndroidUpdateHelper.cancelDownload();
            }
            Navigator.pop(context);
          },
          child: Text(AppI18n.t('cancel')),
        ),
        ElevatedButton(
          onPressed: _downloading ? null : _startDownload,
          child: Text(AppI18n.t('download_update')),
        ),
      ],
    );
  }

  /// 菜单项处理（对齐上游 UpdateDialog.kt:88-110）
  Future<void> _onMenuSelected(String value, UpdateInfo info) async {
    if (value == '__ignore') {
      LocalConfig.ignoreUpdateVersion = info.tagName;
      _showSnackBar(AppI18n.t('ignore_this_version'));
      if (mounted) Navigator.pop(context);
      return;
    }
    if (value == '__open_browser') {
      final url = info.downloadUrl;
      if (url.isEmpty) return;
      try {
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      } catch (e) {
        _showSnackBar('${AppI18n.t('error')}: $e');
      }
      return;
    }
    // 其余值是下载源 URL
    unawaited(_startDownload(info.withDownloadUrl(value)));
  }

  /// 元数据副标题（size / createdAt），上游 formatUpdateMetadata
  String? _buildMetadata(UpdateInfo info) {
    final parts = <String>[];
    if (info.size > 0) {
      parts.add('${(info.size / 1024 / 1024).toStringAsFixed(1)} MB');
    }
    if (info.createdAt > 0) {
      final date = DateTime.fromMillisecondsSinceEpoch(info.createdAt);
      parts.add(
        '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}',
      );
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// 开始下载
  ///
  /// 对应原项目 UpdateDialog.kt:
  /// ```kotlin
  /// R.id.menu_download -> {
  ///     val url = arguments?.getString("url")
  ///     val name = arguments?.getString("name")
  ///     if (url != null && name != null) {
  ///         Download.start(requireContext(), url, name)
  ///         toastOnUi(R.string.download_start)
  ///     }
  /// }
  /// ```
  Future<void> _startDownload([UpdateInfo? info]) async {
    final target = info ?? widget.updateInfo;
    if (target.downloadUrl.isEmpty) {
      _showSnackBar(AppI18n.t('non_update_url'));
      return;
    }

    // 对应原项目 toastOnUi(R.string.download_start)
    _showSnackBar(AppI18n.t('download_start'));

    setState(() {
      _downloading = true;
      _progress = null;
    });

    // Android 平台订阅下载进度流
    if (Platform.isAndroid) {
      _progressSub = AndroidUpdateHelper.progressStream.listen(
        (progress) {
          if (!mounted) return;
          setState(() => _progress = progress);
        },
        onDone: () {
          if (!mounted) return;
          setState(() => _progress = 1.0);
        },
        onError: (e) {
          if (!mounted) return;
          _showSnackBar('${AppI18n.t('download_error')}: $e');
        },
      );
    }

    try {
      // 调用平台分发助手（对应原项目 Download.start）
      await PlatformUpdateHelper.handleUpdate(target);
      if (!mounted) return;
      // 下载安装流程已结束（Android 触发系统安装器，Windows 打开文件夹）
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      _showSnackBar('${AppI18n.t('download_error')}: $e');
    } finally {
      unawaited(_progressSub?.cancel());
      _progressSub = null;
      if (mounted) {
        setState(() => _downloading = false);
      }
    }
  }

  /// 显示 SnackBar（封装避免重复代码，使用 State.context 避免异步 gap）
  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppToast.constrainedMessage(message)));
  }
}
