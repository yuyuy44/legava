/// RSS 源编辑主页面 - 对应原项目的 RssSourceEditActivity.kt
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legado_flutter/ui/rss/source/debug/rss_source_debug_activity.dart';
import 'package:legado_flutter/ui/widget/dialog/text_dialog.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';
import 'package:share_plus/share_plus.dart';
import 'rss_source_edit_view_model.dart';

/// RSS 源编辑主页面
class RssSourceEditActivity extends ConsumerStatefulWidget {
  final String? sourceUrl; // null 表示新建

  const RssSourceEditActivity({super.key, this.sourceUrl});

  @override
  ConsumerState<RssSourceEditActivity> createState() =>
      _RssSourceEditActivityState();
}

class _RssSourceEditActivityState extends ConsumerState<RssSourceEditActivity> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _sourceNameController;
  late TextEditingController _sourceUrlController;
  late TextEditingController _sourceIconController;
  late TextEditingController _sourceGroupController;
  late TextEditingController _sourceCommentController;
  late TextEditingController _sortUrlController;
  late TextEditingController _loginUrlController;
  late TextEditingController _headerController;

  @override
  void initState() {
    super.initState();
    _initControllers();

    // 加载现有源（对应原项目 Line 83-85）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(rssSourceEditViewModelProvider.notifier)
          .initData(widget.sourceUrl);
    });
  }

  void _initControllers() {
    _sourceNameController = TextEditingController();
    _sourceUrlController = TextEditingController();
    _sourceIconController = TextEditingController();
    _sourceGroupController = TextEditingController();
    _sourceCommentController = TextEditingController();
    _sortUrlController = TextEditingController();
    _loginUrlController = TextEditingController();
    _headerController = TextEditingController();
  }

  @override
  void dispose() {
    _sourceNameController.dispose();
    _sourceUrlController.dispose();
    _sourceIconController.dispose();
    _sourceGroupController.dispose();
    _sourceCommentController.dispose();
    _sortUrlController.dispose();
    _loginUrlController.dispose();
    _headerController.dispose();
    super.dispose();
  }

  /// 从 ViewModel 更新 UI
  void _updateUI(RssSource? source) {
    if (source == null) return;

    _sourceNameController.text = source.sourceName;
    _sourceUrlController.text = source.sourceUrl;
    _sourceIconController.text = source.sourceIcon;
    _sourceGroupController.text = source.sourceGroup ?? '';
    _sourceCommentController.text = source.sourceComment ?? '';
    _sortUrlController.text = source.sortUrl ?? '';
    _loginUrlController.text = source.loginUrl ?? '';
    _headerController.text = source.header ?? '';
  }

  /// 从 UI 获取 RssSource
  RssSource _getSourceFromUI() {
    final state = ref.read(rssSourceEditViewModelProvider);
    final existingSource = state.rssSource ?? RssSource();

    return existingSource.copyWith(
      sourceName: _sourceNameController.text,
      sourceUrl: _sourceUrlController.text,
      sourceIcon: _sourceIconController.text,
      sourceGroup: _sourceGroupController.text.isEmpty
          ? null
          : _sourceGroupController.text,
      sourceComment: _sourceCommentController.text.isEmpty
          ? null
          : _sourceCommentController.text,
      sortUrl: _sortUrlController.text.isEmpty ? null : _sortUrlController.text,
      loginUrl: _loginUrlController.text.isEmpty
          ? null
          : _loginUrlController.text,
      header: _headerController.text.isEmpty ? null : _headerController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSourceEditViewModelProvider);

    // 监听状态变化，更新 UI
    if (state.rssSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _updateUI(state.rssSource);
      });
    }

    // 显示错误提示
    if (state.error != null && state.error!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.error!)));
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sourceUrl == null ? '新建RSS源' : '编辑RSS源'),
        actions: [
          // 保存按钮（对应原项目 menu_save Line 128-131）
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: '保存',
            onPressed: () async {
              // 提前捕获 Navigator，避免跨 async 间隙使用 BuildContext
              final navigator = Navigator.of(context);
              final source = _getSourceFromUI();
              final success = await ref
                  .read(rssSourceEditViewModelProvider.notifier)
                  .save(source);

              if (!mounted) return;

              if (success) {
                navigator.pop(true);
              }
            },
          ),
          // 更多菜单
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'debug',
                child: Text('调试源'),
              ), // menu_debug_source
              const PopupMenuItem(
                value: 'clear_cookie',
                child: Text('清除Cookie'),
              ), // menu_clear_cookie
              const PopupMenuItem(
                value: 'auto_complete',
                child: Text('自动补全'),
              ), // menu_auto_complete
              const PopupMenuItem(
                value: 'copy',
                child: Text('复制源'),
              ), // menu_copy_source
              const PopupMenuItem(
                value: 'paste',
                child: Text('粘贴源'),
              ), // menu_paste_source
              const PopupMenuItem(
                value: 'qr_import',
                child: Text('二维码导入'),
              ), // menu_qr_code_camera
              const PopupMenuItem(
                value: 'share_str',
                child: Text('文本分享'),
              ), // menu_share_str
              const PopupMenuItem(
                value: 'share_qr',
                child: Text('二维码分享'),
              ), // menu_share_qr
              const PopupMenuItem(
                value: 'help',
                child: Text('帮助'),
              ), // menu_help
            ],
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _sourceNameController,
              decoration: const InputDecoration(
                labelText: '源名称',
                hintText: '输入RSS源名称',
                prefixIcon: Icon(Icons.title),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '源名称不能为空';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sourceUrlController,
              decoration: const InputDecoration(
                labelText: '源URL',
                hintText: '输入RSS源URL',
                prefixIcon: Icon(Icons.link),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '源URL不能为空';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sourceIconController,
              decoration: const InputDecoration(
                labelText: '源图标',
                hintText: '输入图标URL（可选）',
                prefixIcon: Icon(Icons.image),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sourceGroupController,
              decoration: const InputDecoration(
                labelText: '源分组',
                hintText: '输入分组名称（可选）',
                prefixIcon: Icon(Icons.folder),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sourceCommentController,
              decoration: const InputDecoration(
                labelText: '注释',
                hintText: '输入注释（可选）',
                prefixIcon: Icon(Icons.comment),
              ),
              maxLines: 3,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _sortUrlController,
              decoration: const InputDecoration(
                labelText: '分类URL',
                hintText: '输入分类URL（可选）',
                prefixIcon: Icon(Icons.list),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _loginUrlController,
              decoration: const InputDecoration(
                labelText: '登录URL',
                hintText: '输入登录URL（可选）',
                prefixIcon: Icon(Icons.login),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _headerController,
              decoration: const InputDecoration(
                labelText: '请求头',
                hintText: '输入JSON格式的请求头（可选）',
                prefixIcon: Icon(Icons.code),
              ),
              maxLines: 5,
            ),
          ],
        ),
      ),
    );
  }

  /// 菜单选择处理（对应原项目 Line 126-162）
  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'debug':
        // 跳转到调试页面（对应原项目 Line 133-137）
        final source = _getSourceFromUI();
        if (source.sourceUrl.isEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('请先输入源URL')));
          return;
        }

        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) =>
                RssSourceDebugActivity(sourceUrl: source.sourceUrl),
          ),
        );
        if (!mounted) return;
        break;

      case 'clear_cookie':
        // 清除 Cookie（对应原项目 Line 147）
        final source = _getSourceFromUI();
        await ref
            .read(rssSourceEditViewModelProvider.notifier)
            .clearCookie(source.sourceUrl);
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Cookie 已清除')));
        break;

      case 'auto_complete':
        // 切换自动补全（对应原项目 Line 148）
        ref.read(rssSourceEditViewModelProvider.notifier).toggleAutoComplete();
        final autoComplete = ref
            .read(rssSourceEditViewModelProvider)
            .autoComplete;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('自动补全: ${autoComplete ? "开启" : "关闭"}')),
        );
        break;

      case 'copy':
        // 复制源到剪贴板（对应原项目 Line 149）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());
        await Clipboard.setData(ClipboardData(text: jsonStr));
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('复制成功')));
        break;

      case 'paste':
        // 从剪贴板粘贴源（对应原项目 Line 151）
        await ref.read(rssSourceEditViewModelProvider.notifier).pasteSource();
        if (!mounted) return;
        final state = ref.read(rssSourceEditViewModelProvider);
        if (state.error != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(state.error!)));
        } else {
          _updateUI(state.rssSource);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('粘贴成功')));
        }
        break;

      case 'qr_import':
        // 二维码导入（对应原项目 Line 150）
        final result = await QrCodeResult.launch(context);
        if (!mounted) return;

        if (result != null && result.isNotEmpty) {
          await ref
              .read(rssSourceEditViewModelProvider.notifier)
              .importSource(result);
          if (!mounted) return;
          final state = ref.read(rssSourceEditViewModelProvider);
          if (state.error != null) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text(state.error!)));
          } else {
            _updateUI(state.rssSource);
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('导入成功')));
          }
        }
        break;

      case 'share_str':
        // 文本分享（对应原项目 Line 152）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());
        await SharePlus.instance.share(
          ShareParams(text: jsonStr, subject: '分享RSS源: ${source.sourceName}'),
        );
        break;

      case 'share_qr':
        // 二维码分享（对应原项目 Line 153-157）
        final source = _getSourceFromUI();
        final jsonStr = jsonEncode(source.toJson());

        if (!mounted) return;

        // 创建 GlobalKey 用于捕获 Widget
        final qrKey = GlobalKey();

        // 显示二维码对话框
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('RSS源二维码'),
            content: SizedBox(
              width: 200,
              height: 200,
              child: RepaintBoundary(
                key: qrKey,
                child: PrettyQrView.data(
                  data: jsonStr,
                  decoration: const PrettyQrDecoration(
                    shape: PrettyQrSmoothSymbol(roundFactor: 0),
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('关闭'),
              ),
              TextButton(
                onPressed: () async {
                  // 分享二维码图片
                  // 提前捕获 Navigator 和 messenger
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);

                  try {
                    // 将 Widget 转换为图片
                    final boundary =
                        qrKey.currentContext?.findRenderObject()
                            as RenderRepaintBoundary?;
                    if (boundary == null) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('无法生成二维码图片')),
                      );
                      return;
                    }

                    final image = await boundary.toImage(pixelRatio: 3.0);
                    final byteData = await image.toByteData(
                      format: ImageByteFormat.png,
                    );
                    final pngBytes = byteData?.buffer.asUint8List();

                    if (pngBytes == null || pngBytes.isEmpty) {
                      if (!mounted) return;
                      messenger.showSnackBar(
                        const SnackBar(content: Text('二维码图片生成失败')),
                      );
                      return;
                    }

                    // 保存到临时文件
                    final tempDir = await getTemporaryDirectory();
                    final file = File('${tempDir.path}/qr_code.png');
                    await file.writeAsBytes(pngBytes);

                    // 分享图片
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(file.path)],
                        subject: source.sourceName,
                      ),
                    );

                    if (!mounted) return;
                    navigator.pop();
                  } catch (e) {
                    if (!mounted) return;
                    messenger.showSnackBar(SnackBar(content: Text('分享失败: $e')));
                  }
                },
                child: const Text('分享'),
              ),
            ],
          ),
        );
        break;

      case 'help':
        // 显示帮助（对应原项目 Line 159）
        try {
          final mdText = await rootBundle.loadString(
            'assets/web/help/md/ruleHelp.md',
          );
          if (!mounted) return;
          showDialog(
            context: context,
            builder: (context) => TextDialog(
              title: '帮助',
              content: mdText,
              mode: TextDialogMode.md,
            ),
          );
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('加载帮助文件失败: $e')));
        }
        break;
    }
  }
}
