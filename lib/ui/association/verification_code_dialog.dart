/// 验证码对话框 - 对应原项目 VerificationCodeDialog.kt (157行)
///
/// 功能：
/// - 显示图片验证码
/// - 用户输入验证码并提交
/// - Toolbar 菜单：确定、禁用书源、删除书源
/// - 点击图片放大查看（PhotoDialog）
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../helpers/source/source_verification_help.dart';
import '../widget/dialog/photo_dialog.dart';
import 'verification_code_view_model.dart';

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
          .read(verificationCodeProvider.notifier)
          .initData(
            imageUrl: widget.imageUrl,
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
    final state = ref.watch(verificationCodeProvider);
    final notifier = ref.read(verificationCodeProvider.notifier);

    return AlertDialog(
      title: const Text('输入验证码'),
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
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(4),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Image.network(
                  state.imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 48,
                          ),
                          const SizedBox(height: 8),
                          Text('加载失败', style: TextStyle(color: Colors.red)),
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
            decoration: const InputDecoration(
              labelText: '验证码',
              hintText: '请输入图片中的验证码',
              border: OutlineInputBorder(),
            ),
            textCapitalization: TextCapitalization.characters,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () async {
            await _submitCode(notifier);
          },
          child: const Text('确定'),
        ),
      ],
    );
  }

  /// 提交验证码
  ///
  /// 对应原项目: VerificationCodeDialog.onMenuAdapterClick(R.id.menu_ok) L123-127
  Future<void> _submitCode(VerificationCodeViewModel notifier) async {
    final code = _codeController.text.trim();

    if (code.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('请输入验证码')));
      return;
    }

    try {
      // 保存验证码到缓存
      SourceVerificationHelp.setResult(widget.sourceOrigin, code);

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('验证码已提交')));

      Navigator.of(context).pop(code);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('提交失败: $e')));
    }
  }

  /// 显示图片预览
  ///
  /// 对应原项目: VerificationCodeDialog.verificationCodeImageView.setOnClickListener L74-76
  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => PhotoDialog(src: imageUrl),
    );
  }

  /// 显示菜单
  Future<void> _showMenu() async {
    final state = ref.read(verificationCodeProvider);
    final notifier = ref.read(verificationCodeProvider.notifier);

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        MediaQuery.of(context).size.width - 50,
        kToolbarHeight,
        0,
        0,
      ),
      items: [
        const PopupMenuItem<String>(value: 'ok', child: Text('确定')),
        const PopupMenuItem<String>(value: 'disable', child: Text('禁用书源')),
        const PopupMenuItem<String>(value: 'delete', child: Text('删除书源')),
      ],
    );

    if (result == null || !mounted) return;

    switch (result) {
      case 'ok':
        await _submitCode(notifier);
        break;
      case 'disable':
        await _disableSource(notifier);
        break;
      case 'delete':
        await _confirmDelete(notifier);
        break;
    }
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('禁用书源失败: $e')));
      }
    }
  }

  /// 确认删除书源
  ///
  /// 对应原项目: VerificationCodeDialog.onMenuAdapterClick(R.id.menu_delete_source) L135-145
  Future<void> _confirmDelete(VerificationCodeViewModel notifier) async {
    final state = ref.read(verificationCodeProvider);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('警告'),
        content: Text('确定删除\n${state.sourceName}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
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
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('删除书源失败: $e')));
        }
      }
    }
  }
}
