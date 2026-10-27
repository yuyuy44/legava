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

  /// 是否已经退出（登录页只允许退出一次）
  ///
  /// 之前存在两条退出路径：WebView 自己 `Navigator.pop()` + 本页再 pop，
  /// 一次登录会退两层 —— 回到的就不是「书源发现页」，而是更下面一层
  /// （书源列表 / 书架）。现在所有退出都收敛到 [_exitLoginPage]。
  bool _exiting = false;

  /// 退出登录页（唯一出口）
  void _exitLoginPage() {
    if (_exiting || !mounted) return;
    _exiting = true;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) navigator.pop();
  }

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

    // 用 hasLoginForm() 而不是「loginUi 非空」：空壳（[] / {} / null）
    // 也会被 isNotEmpty 判为真，导致「有登录地址却显示无登录配置」。
    if (!source.hasLoginForm()) return;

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
    // 对话框关闭（登录完成或用户取消）→ 退出登录页（单一出口）
    _exitLoginPage();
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

    final hasLoginForm = source.hasLoginForm();
    final hasLoginUrl = (source.loginUrl ?? '').trim().isNotEmpty;

    if (!hasLoginForm) {
      // 没有自定义表单：有登录地址就走 WebView（对应上游 loginUi 为空的分支）
      if (hasLoginUrl) {
        return WebViewLoginWidget(
          sourceKey: widget.sourceKey,
          sourceType: widget.sourceType,
          // 退出统一交回本页处理，避免 WebView 与本页各 pop 一次
          onFinish: _exitLoginPage,
        );
      }
      // 表单与登录地址都没有：明确提示，而不是弹一个空对话框
      return _buildHostPage(
        context,
        title: '${'login_source'.getString(context)} ${source.getTag()}',
        body: EmptyView(text: 'no_login_config'.getString(context)),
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
          onPressed: _exitLoginPage,
        ),
      ),
      body: body,
    );
  }
}
