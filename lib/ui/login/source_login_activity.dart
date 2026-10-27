/// 书源登录页面 - 对应原 Android 项目的 SourceLoginActivity.kt
///
/// 三种形态：
/// 1. `loginUi` 为空 → 直接用 WebView 打开 `loginUrl`（[WebViewLoginWidget] 自带
///    Scaffold / AppBar）；
/// 2. `loginUi` 是 v2 格式（`{"version":2,...}`）→ 全屏对话框 [SourceLoginV2Dialog]；
/// 3. `loginUi` 是旧格式 → 全屏对话框 [SourceLoginDialog]。
///
/// ⚠️ 修复记录（全屏黑屏 + 无法操作）：
/// 之前形态 2/3 的页面本体返回 `SizedBox.shrink()`，并且形态 3 的对话框
/// **没有把 sourceKey/sourceType 传进去** —— 对话框内部按 `('', '')` 去取
/// ViewModel，拿不到源就返回 `SizedBox.shrink()`，于是：
///   - 页面本体是一片黑（没有 Scaffold / AppBar / 返回按钮）；
///   - 上面盖着一个 `barrierDismissible: false` 的**隐形**对话框；
/// 结果就是用户看到的「全屏黑屏、怎么也退不出去」。
/// 现在：页面本体始终是可关闭的 Scaffold，对话框参数照常传全，关闭后自动退出本页。
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:legava/utils/app_i18n.dart';

import 'source_login_dialog.dart';
import 'source_login_v2_dialog.dart';
import 'source_login_view_model.dart';
import 'web_view_login_widget.dart';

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
  /// 登录对话框是否已经拉起（避免重复弹）
  bool _dialogOpened = false;

  /// 拉起对话框过程中的异常（正常情况下不该出现，兜底避免黑屏）
  String? _dialogError;

  SourceLoginViewModel get _notifier => ref.read(
    sourceLoginViewModelProvider(
      widget.sourceKey,
      widget.sourceType,
    ).notifier,
  );

  SourceLoginState get _state => ref.read(
    sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initAndOpen());
    });
  }

  Future<void> _initAndOpen() async {
    try {
      await _notifier.initData();
    } catch (e) {
      if (!mounted) return;
      setState(() => _dialogError = e.toString());
      return;
    }
    if (!mounted) return;
    await _checkAndShowUI();
  }

  /// 按 loginUi 的格式拉起对应对话框
  ///
  /// 没有 loginUi 时不需要对话框 —— WebView 形态由页面本体直接渲染。
  Future<void> _checkAndShowUI() async {
    final source = _state.source;
    if (source == null) return;
    if (_dialogOpened) return;

    final hasLoginUi = source.loginUi?.isNotEmpty ?? false;
    if (!hasLoginUi) return;

    _dialogOpened = true;
    final isV2 = source.isLoginUiV2();
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => isV2
            ? SourceLoginV2Dialog(
                sourceKey: widget.sourceKey,
                sourceType: widget.sourceType,
              )
            : SourceLoginDialog(
                sourceKey: widget.sourceKey,
                sourceType: widget.sourceType,
              ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dialogError = e.toString();
        _dialogOpened = false;
      });
      return;
    }
    // 对话框关闭（登录完成或用户取消）→ 退出登录页
    if (mounted) {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      sourceLoginViewModelProvider(widget.sourceKey, widget.sourceType),
    );

    if (state.isLoading) {
      return _buildHostPage(
        context,
        title: 'loading_dots'.getString(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final error = _dialogError ?? state.error;
    if (error != null) {
      return _buildHostPage(
        context,
        title: 'error'.getString(context),
        body: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            EmptyView(text: AppI18n.tFormat('load_failed_format', [error])),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                setState(() => _dialogError = null);
                unawaited(_initAndOpen());
              },
              icon: const Icon(Icons.refresh),
              label: Text('retry'.getString(context)),
            ),
          ],
        ),
      );
    }

    final source = state.source;
    if (source == null) {
      return _buildHostPage(
        context,
        title: 'error'.getString(context),
        body: EmptyView(text: 'book_source_not_found'.getString(context)),
      );
    }

    final hasLoginUi = source.loginUi?.isNotEmpty ?? false;
    if (!hasLoginUi) {
      // WebView 登录：组件自带 Scaffold / AppBar
      return WebViewLoginWidget(
        sourceKey: widget.sourceKey,
        sourceType: widget.sourceType,
      );
    }

    // 有自定义登录 UI：本体给一个可关闭的容器（对话框覆盖其上），
    // 绝不能再返回 SizedBox.shrink() —— 那就是「黑屏且无法操作」。
    return _buildHostPage(
      context,
      title: '${'login_source'.getString(context)} ${source.getTag()}',
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('loading_dots'.getString(context)),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () {
                // 对话框没弹出来时的兜底入口
                setState(() => _dialogOpened = false);
                unawaited(_checkAndShowUI());
              },
              icon: const Icon(Icons.login),
              label: Text('retry'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 统一的宿主页面：带 AppBar（含关闭按钮），任何状态下都能退出
  Widget _buildHostPage(
    BuildContext context, {
    required String title,
    required Widget body,
  }) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'close'.getString(context),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: body,
    );
  }
}
