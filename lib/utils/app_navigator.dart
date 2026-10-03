import 'package:flutter/widgets.dart';

/// 导航动作的抽象（依赖倒置：由 UI 层实现并注入）
///
/// helpers / services 等下层模块需要弹对话框或跳转页面时面向本接口，
/// 避免反向 import lib/ui/ —— 否则下层会牵动具体页面，既破坏分层，
/// 也让这些模块在单元测试里无法构造。
abstract class AppNavigator {
  /// 全局注入点：由 UI 层在启动时设置
  static AppNavigator? instance;

  /// 显示验证码对话框（对应原项目 VerificationCodeActivity）
  Future<void> showVerificationCode({
    required String imageUrl,
    required String sourceOrigin,
    required String sourceName,
    required int sourceType,
  });

  /// 显示 URL 确认对话框（对应原项目 OpenUrlConfirmActivity）
  Future<void> showOpenUrlConfirm({
    required String uri,
    String? mimeType,
    required String sourceOrigin,
    required String sourceName,
    required int sourceType,
  });

  /// 显示图片预览对话框（对应原项目 PhotoDialog）
  Future<void> showPhoto(String src, String? sourceOrigin);

  /// 导航到 WebView 验证页面（对应原项目 WebViewActivity）
  Future<void> goToWebViewVerification({
    required BuildContext context,
    required String url,
    required String title,
    required String sourceKey,
    required String sourceName,
    bool saveResult = false,
    bool refetchAfterSuccess = true,
  });
}
