/// 打开 URL 确认 Activity - 对应原项目 OpenUrlConfirmActivity.kt (26行)
///
/// 功能：
/// - 接收 Intent 传递的 URL、MIME 类型、书源信息
/// - 显示 OpenUrlConfirmDialog 对话框
/// - 用户确认后执行相应操作
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/source_type.dart';
import 'open_url_confirm_dialog.dart';

import 'dart:async';

/// 打开 URL 确认 Activity
class OpenUrlConfirmActivity extends ConsumerStatefulWidget {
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
  ConsumerState<OpenUrlConfirmActivity> createState() =>
      _OpenUrlConfirmActivityState();
}

class _OpenUrlConfirmActivityState
    extends ConsumerState<OpenUrlConfirmActivity> {
  @override
  void initState() {
    super.initState();
    // 显示对话框（对应原项目 Line 21: showDialogFragment）
    // 在 initState 中只调用一次，避免 build 重复调用导致多次弹出
    if (widget.uri != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => OpenUrlConfirmDialog(
              uri: widget.uri!,
              mimeType: widget.mimeType,
              sourceOrigin: widget.sourceOrigin ?? '',
              sourceName: widget.sourceName ?? '',
              sourceType: widget.sourceType,
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 如果没有 URL，直接返回空页面（对应原项目 Line 22: finish()）
    if (widget.uri == null) {
      return Scaffold(body: EmptyView(text: 'invalid_url'.getString(context)));
    }

    return const Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.shrink(),
    );
  }
}
