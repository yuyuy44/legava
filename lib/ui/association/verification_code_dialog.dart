/// 验证码对话框 - 对应原项目 VerificationCodeDialog.kt (157行)
///
/// 功能：
/// - 显示图片验证码
/// - 用户输入验证码并提交
/// - Toolbar 菜单：确定、禁用书源、删除书源
/// - 点击图片放大查看（PhotoDialog）
library;

import 'package:legava/ui/widget/dialog/keyboard_safe_dialog.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../helpers/source/source_verification_help.dart';

import 'package:legava/helpers/image_loader.dart';

import '../widget/dialog/photo_dialog.dart';
import 'verification_code_view_model.dart';

import 'package:legava/utils/app_toast.dart';

/// 验证码对话框
class VerificationCodeDialog extends ConsumerStatefulWidget {
  /// 图片 URL
  final String imageUrl;

  /// 书源 origin
  final String sourceOrigin;

  /// 书源名称
  final String sourceName;

  /// 书源类型（1=书籍, 2=RSS）
  final int sourceType;

  const VerificationCodeDialog({
    super.key,
    required this.imageUrl,
    required this.sourceOrigin,
    required this.sourceName,
    this.sourceType = 1,
  });

  @override
  ConsumerState<VerificationCodeDialog> createState() =>
      _VerificationCodeDialogState();
}

class _VerificationCodeDialogState
    extends ConsumerState<VerificationCodeDialog> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(verificationCodeViewModelProvider(widget.imageUrl).notifier)
          .initData(
            sourceOrigin: widget.sourceOrigin,
            sourceName: widget.sourceName,
            sourceType: widget.sourceType,
          );
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(verificationCodeViewModelProvider(widget.imageUrl));
    final notifier = ref.read(
      verificationCodeViewModelProvider(widget.imageUrl).notifier,
    );

    return KeyboardSafeDialog(
      child: AlertDialog(
        title: Row(
          children: [
            Expanded(child: Text('input_verification_code'.getString(context))),
            PopupMenuButton<String>(
              onSelected: (result) {
                final notifier = ref.read(
                  verificationCodeViewModelProvider(widget.imageUrl).notifier,
                );
                switch (result) {
                  case 'ok':
                    unawaited(_submitCode(notifier));
                    break;
                  case 'disable':
                    unawaited(_disableSource(notifier));
                    break;
                  case 'delete':
                    unawaited(_confirmDelete(notifier));
                    break;
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'ok',
                  child: Text('confirm'.getString(context)),
                ),
                PopupMenuItem<String>(
                  value: 'disable',
                  child: Text('disable_book_source'.getString(context)),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: Text('delete_book_source'.getString(context)),
                ),
              ],
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 验证码图片
            GestureDetector(
              onTap: () => _showImagePreview(state.imageUrl),
              child: Container(
                width: double.infinity,
                height: 150,
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).dividerColor),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  // 上游用 OkHttpModelLoader.sourceOriginOption 带源 UA/Cookie；
                  // 本端用 RustNetworkImageProvider(sourceOrigin:) 生成等价 Referer，
                  // 裸 Image.network 会让需要登录的验证码图加载失败。
                  child: Image(
                    image: RustNetworkImageProvider(
                      state.imageUrl,
                      sourceOrigin: widget.sourceOrigin,
                    ),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Colors.red,
                              size: 48,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'load_failed'.getString(context),
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                        ),
                      );
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                              : null,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 验证码输入框
            TextField(
              controller: _codeController,
              decoration: InputDecoration(
                labelText: 'verification_code'.getString(context),
                hintText: 'input_image_verification_code'.getString(context),
                border: const OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.characters,
              // iOS 一次性验证码自动填充与「完成」键
              autofillHints: const [AutofillHints.oneTimeCode],
              textInputAction: TextInputAction.done,
              autocorrect: false,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () async {
              await _submitCode(notifier);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 提交验证码
  ///
  /// 对应原项目: VerificationCodeDialog.onMenuAdapterClick(R.id.menu_ok) L123-127
  Future<void> _submitCode(VerificationCodeViewModel notifier) async {
    final code = _codeController.text.trim();

    if (code.isEmpty) {
      if (!mounted) return;

      AppToast.showMessage(AppI18n.t('input_verification_code_prompt'));
      return;
    }

    try {
      // 保存验证码到缓存
      SourceVerificationHelp.setResult(widget.sourceOrigin, code);

      if (!mounted) return;

      AppToast.showMessage(AppI18n.t('verification_code_submitted'));

      Navigator.of(context).pop(code);
    } catch (e) {
      if (!mounted) return;

      AppToast.showMessage(I18nFmt.submitFailedFormat(e));
    }
  }

  /// 显示图片预览
  ///
  /// 对应原项目: VerificationCodeDialog.verificationCodeImageView.setOnClickListener L74-76
  void _showImagePreview(String imageUrl) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => PhotoDialog(src: imageUrl),
      ),
    );
  }

  /// 禁用书源
  ///
  /// 对应原项目: VerificationCodeDialog.onMenuAdapterClick(R.id.menu_disable_source) L129-133
  Future<void> _disableSource(VerificationCodeViewModel notifier) async {
    try {
      await notifier.disableSource();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.disableSourceFailedFormat(e));
      }
    }
  }

  /// 确认删除书源
  ///
  /// 对应原项目: VerificationCodeDialog.onMenuAdapterClick(R.id.menu_delete_source) L135-145
  Future<void> _confirmDelete(VerificationCodeViewModel notifier) async {
    final state = ref.read(verificationCodeViewModelProvider(widget.imageUrl));

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('warning'.getString(context)),
        content: Text(I18nFmt.confirmDeleteFormat(state.sourceName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await notifier.deleteSource();
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        if (mounted) {
          AppToast.showMessage(I18nFmt.deleteSourceFailedFormat(e));
        }
      }
    }
  }
}
