/// 验证码 Activity - 对应原项目 VerificationCodeActivity.kt (29行)
///
/// 功能：
/// - 接收 Intent 传递的图片 URL、书源信息
/// - 显示 VerificationCodeDialog 对话框
/// - 用户输入验证码后提交
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../constants/source_type.dart';
import 'verification_code_dialog.dart';

/// 验证码 Activity
class VerificationCodeActivity extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    // 如果没有图片 URL，直接返回空页面（对应原项目 Line 26: finish()）
    if (imageUrl == null) {
      return const Scaffold(body: Center(child: Text('无效的图片 URL')));
    }

    // 显示对话框（对应原项目 Line 23-25: showDialogFragment）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => VerificationCodeDialog(
          imageUrl: imageUrl!,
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
