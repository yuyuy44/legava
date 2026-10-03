import 'package:flutter/material.dart';
import 'package:legava/utils/app_navigator.dart'; // AppNavigator
import 'package:legava/utils/app_navigator_key.dart'; // appNavigatorKey

import 'app_router.dart'; // appRouter
import 'association/open_url_confirm_dialog.dart'; // OpenUrlConfirmDialog
import 'association/verification_code_dialog.dart'; // VerificationCodeDialog
import 'widget/dialog/photo_dialog.dart'; // PhotoDialog

/// [AppNavigator] 的 UI 实现
///
/// 依赖方向为 UI → 下层：这里持有对话框与路由的具体实现，
/// helpers / services 只面向 [AppNavigator] 接口调用。
class AppNavigatorImpl implements AppNavigator {
  @override
  Future<void> showVerificationCode({
    required String imageUrl,
    required String sourceOrigin,
    required String sourceName,
    required int sourceType,
  }) async {
    final context = appNavigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context not available');
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VerificationCodeDialog(
        imageUrl: imageUrl,
        sourceOrigin: sourceOrigin,
        sourceName: sourceName,
        sourceType: sourceType,
      ),
    );
  }

  @override
  Future<void> showOpenUrlConfirm({
    required String uri,
    String? mimeType,
    required String sourceOrigin,
    required String sourceName,
    required int sourceType,
  }) async {
    final context = appNavigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context not available');
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OpenUrlConfirmDialog(
        uri: uri,
        mimeType: mimeType,
        sourceOrigin: sourceOrigin,
        sourceName: sourceName,
        sourceType: sourceType,
      ),
    );
  }

  @override
  Future<void> showPhoto(String src, String? sourceOrigin) async {
    final context = appNavigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context not available');
    }
    await showDialog<void>(
      context: context,
      builder: (_) => PhotoDialog(src: src, sourceOrigin: sourceOrigin),
    );
  }

  @override
  Future<void> goToWebViewVerification({
    required BuildContext context,
    required String url,
    required String title,
    required String sourceKey,
    required String sourceName,
    bool saveResult = false,
    bool refetchAfterSuccess = true,
  }) async {
    final queryParameters = <String, String>{
      'url': url,
      'title': title,
      'sourceKey': sourceKey,
      'sourceName': sourceName,
      'saveResult': saveResult.toString(),
      'refetchAfterSuccess': refetchAfterSuccess.toString(),
    };
    final uri = Uri(path: '/browser/webview', queryParameters: queryParameters);
    appRouter.go(uri.toString());
  }
}
