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

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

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

    return AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            Expanded(
              child: body.isEmpty
                  ? EmptyView(text: AppI18n.t('update_log'))
                  : MarkdownBody(
                      data: body,
                      selectable: true,
                      styleSheet:
                          MarkdownStyleSheet.fromTheme(Theme.of(context)),
                    ),
            ),
            if (_downloading && _progress != null)
              Padding(
                padding: const EdgeInsets.only(top: 8.0),
                child: LinearProgressIndicator(
                  value: _progress,
                  minHeight: 6,
                ),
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
  Future<void> _startDownload() async {
    if (widget.updateInfo.downloadUrl.isEmpty) {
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
      await PlatformUpdateHelper.handleUpdate(widget.updateInfo);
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }
}
