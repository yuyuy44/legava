/// 书源登录对话框 - 对应原 Android 项目的 SourceLoginDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/res/values/app_strings.dart';
import 'source_login_view_model.dart';

/// 书源登录对话框
class SourceLoginDialog extends ConsumerStatefulWidget {
  const SourceLoginDialog({super.key});

  @override
  ConsumerState<SourceLoginDialog> createState() => _SourceLoginDialogState();
}

class _SourceLoginDialogState extends ConsumerState<SourceLoginDialog> {
  final Map<String, TextEditingController> _controllers = {};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) {
      return const SizedBox.shrink();
    }

    // TODO: 实现 loginUi 动态表单
    // 原项目根据 source.loginUi JSON 配置动态生成表单
    // 包括 text、password、button 等类型

    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text('${AppStrings.loginSource} ${source.getTag()}'),
          actions: [
            IconButton(
              icon: const Icon(Icons.check),
              onPressed: _onLogin,
              tooltip: AppStrings.confirm,
            ),
            PopupMenuButton<String>(
              onSelected: _onMenuSelected,
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'show_header',
                  child: Text(AppStrings.loginHeader),
                ),
                PopupMenuItem(
                  value: 'del_header',
                  child: Text(AppStrings.delLoginHeader),
                ),
                PopupMenuItem(value: 'log', child: Text(AppStrings.log)),
              ],
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // TODO: 根据 loginUi 配置动态生成表单项
              const Text('TODO: 实现动态登录表单'),
              const SizedBox(height: 16),
              const Text('原项目支持以下 UI 元素：'),
              const Text('- text: 文本输入框'),
              const Text('- password: 密码输入框'),
              const Text('- button: 按钮（可执行 JavaScript 或打开 URL）'),
            ],
          ),
        ),
      ),
    );
  }

  /// 处理登录
  Future<void> _onLogin() async {
    final state = ref.read(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) return;

    // TODO: 收集表单数据并执行登录
    // 1. 收集所有输入框的数据
    // 2. 调用 source.putLoginInfo() 保存登录信息
    // 3. 执行 source.login() JS 脚本
    // 4. 显示成功/失败提示
    // 5. 关闭对话框

    print('TODO: 实现登录逻辑');

    if (mounted) {
      Navigator.pop(context);
    }
  }

  /// 处理菜单选择
  void _onMenuSelected(String value) {
    switch (value) {
      case 'show_header':
        _showLoginHeader();
        break;
      case 'del_header':
        _deleteLoginHeader();
        break;
      case 'log':
        // TODO: 显示日志对话框
        print('TODO: 显示 AppLogDialog');
        break;
    }
  }

  /// 显示登录 Header
  void _showLoginHeader() {
    final state = ref.read(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) return;

    // TODO: 获取并显示登录 Header
    final loginHeader = source.getLoginHeader();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppStrings.loginHeader),
        content: SelectableText(loginHeader ?? '无'),
        actions: [
          TextButton(
            onPressed: () {
              // TODO: 复制到剪贴板
              Navigator.pop(context);
            },
            child: Text(AppStrings.copyText),
          ),
        ],
      ),
    );
  }

  /// 删除登录 Header
  void _deleteLoginHeader() {
    final state = ref.read(sourceLoginViewModelProvider);
    final source = state.source;

    if (source == null) return;

    // TODO: 删除登录 Header
    // source.removeLoginHeader();
    print('TODO: 删除登录 Header');
  }
}
