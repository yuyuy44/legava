/// 打开 URL 确认 Activity - 对应原项目 OpenUrlConfirmActivity.kt (26行)
///
/// 功能：
/// - 接收 Intent 传递的 URL、MIME 类型、书源信息
/// - 显示 OpenUrlConfirmDialog 对话框
/// - 用户确认后执行相应操作
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../constants/source_type.dart';
import 'open_url_confirm_dialog.dart';

/// 打开 URL 确认 Activity
class OpenUrlConfirmActivity extends ConsumerWidget {
  /// URL
  final String? uri;

  /// MIME 类型
  final String? mimeType;

  /// 书源标识
  final String? sourceOrigin;

  /// 书源名称
  final String? sourceName;

  /// 书源类型
  final int sourceType;

  const OpenUrlConfirmActivity({
    super.key,
    this.uri,
    this.mimeType,
    this.sourceOrigin,
    this.sourceName,
    this.sourceType = SourceType.book,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 如果没有 URL，直接返回空页面（对应原项目 Line 22: finish()）
    if (uri == null) {
      return const Scaffold(body: Center(child: Text('无效的 URL')));
    }

    // 显示对话框（对应原项目 Line 21: showDialogFragment）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => OpenUrlConfirmDialog(
          uri: uri!,
          mimeType: mimeType,
          sourceOrigin: sourceOrigin ?? '',
          sourceName: sourceName ?? '',
          sourceType: sourceType,
        ),
      );
    });

    return const Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.shrink(),
    );
  }
}
