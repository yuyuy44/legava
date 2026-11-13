/// 验证码 Activity - 对应原项目 VerificationCodeActivity.kt (29行)
///
/// 功能：
/// - 接收 Intent 传递的图片 URL、书源信息
/// - 显示 VerificationCodeDialog 对话框
/// - 用户输入验证码后提交
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../constants/source_type.dart';
import 'verification_code_dialog.dart';

import 'dart:async';

/// 验证码 Activity
class VerificationCodeActivity extends ConsumerStatefulWidget {
  /// 图片 URL
  final String? imageUrl;

  /// 书源标识
  final String? sourceOrigin;

  /// 书源名称
  final String? sourceName;

  /// 书源类型
  final int sourceType;

  const VerificationCodeActivity({
    super.key,
    this.imageUrl,
    this.sourceOrigin,
    this.sourceName,
    this.sourceType = SourceType.book,
  });

  @override
  ConsumerState<VerificationCodeActivity> createState() =>
      _VerificationCodeActivityState();
}

class _VerificationCodeActivityState
    extends ConsumerState<VerificationCodeActivity> {
  @override
  void initState() {
    super.initState();
    // 显示对话框（对应原项目 Line 23-25: showDialogFragment）
    // 在 initState 中只调用一次，避免 build 重复调用导致多次弹出
    if (widget.imageUrl != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => VerificationCodeDialog(
              imageUrl: widget.imageUrl!,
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
    // 如果没有图片 URL，直接返回空页面（对应原项目 Line 26: finish()）
    if (widget.imageUrl == null) {
      return Scaffold(
        body: EmptyView(text: 'invalid_image_url'.getString(context)),
      );
    }

    return const Scaffold(
      backgroundColor: Colors.transparent,
      body: SizedBox.shrink(),
    );
  }
}
