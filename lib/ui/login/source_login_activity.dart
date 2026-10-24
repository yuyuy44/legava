/// 书源登录页面 - 对应原 Android 项目的 SourceLoginActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'source_login_view_model.dart';
import 'source_login_dialog.dart';
import 'source_login_v2_dialog.dart';
import 'web_view_login_widget.dart';

import 'dart:async';
/// 书源登录页面
class SourceLoginActivity extends ConsumerStatefulWidget {
  final String sourceKey;
  final String sourceType;

  const SourceLoginActivity({
    super.key,
    required this.sourceKey,
    required this.sourceType,
  });

  @override
  ConsumerState<SourceLoginActivity> createState() =>
      _SourceLoginActivityState();
}

class _SourceLoginActivityState extends ConsumerState<SourceLoginActivity> {
  @override
  void initState() {
    super.initState();

    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref
          .read(sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType).notifier)
          .initData()
          .then((_) {
            if (mounted) {
              _checkAndShowUI();
            }
          }));
    });
  }

  /// 检查并显示 UI
  void _checkAndShowUI() {
    final state = ref.read(sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType));
    final source = state.source;

    if (source == null) {
      // 未找到书源，关闭页面
      if (mounted) {
        Navigator.pop(context);
      }
      return;
    }

    // 根据 loginUi 决定显示哪种 UI
    // 对应原项目: if (source.loginUi.isNullOrEmpty())
    final hasLoginUi = source.loginUi?.isNotEmpty ?? false;

    if (hasLoginUi) {
      // 登录 UI v2：{"version":2,...} 格式，使用 V2 对话框
      if (source.isLoginUiV2()) {
        unawaited(showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => SourceLoginV2Dialog(
            sourceKey: widget.sourceKey,
            sourceType: widget.sourceType,
          ),
        ));
      } else {
        // 有自定义登录 UI，显示对话框
        unawaited(showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const SourceLoginDialog(),
        ));
      }
    } else {
      // 没有自定义登录 UI，显示 WebView
      // 注意：这里不 push 新页面，而是直接替换当前页面内容
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType));

    if (state.isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text('loading_dots'.getString(context))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (state.error != null) {
      return Scaffold(
        appBar: AppBar(title: Text('error'.getString(context))),
        body: EmptyView(text: AppI18n.tFormat('load_failed_format', [state.error])),
      );
    }

    final source = state.source;
    if (source == null) {
      return Scaffold(
        appBar: AppBar(title: Text('error'.getString(context))),
        body: EmptyView(text: 'book_source_not_found'.getString(context)),
      );
    }

    // 根据是否有 loginUi 决定显示哪种 UI
    final hasLoginUi = source.loginUi?.isNotEmpty ?? false;

    if (hasLoginUi) {
      // 有自定义登录 UI，显示空白页面（对话框会覆盖）
      return const SizedBox.shrink();
    } else {
      // 没有自定义登录 UI，显示 WebView
      return WebViewLoginWidget(
        sourceKey: widget.sourceKey,
        sourceType: widget.sourceType,
      );
    }
  }
}
