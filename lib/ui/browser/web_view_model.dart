import 'dart:convert';
import 'package:flutter_riverpod/legacy.dart';

/// WebView 状态
class WebViewState {
  final String baseUrl;
  final String? html;
  final Map<String, String> headerMap;
  final bool sourceVerificationEnable;
  final bool refetchAfterSuccess;
  final String sourceName;
  final String sourceOrigin;
  final int sourceType;
  final bool isLoading;

  const WebViewState({
    this.baseUrl = '',
    this.html,
    this.headerMap = const {},
    this.sourceVerificationEnable = false,
    this.refetchAfterSuccess = true,
    this.sourceName = '',
    this.sourceOrigin = '',
    this.sourceType = 0, // SourceType.book
    this.isLoading = false,
  });

  WebViewState copyWith({
    String? baseUrl,
    String? html,
    Map<String, String>? headerMap,
    bool? sourceVerificationEnable,
    bool? refetchAfterSuccess,
    String? sourceName,
    String? sourceOrigin,
    int? sourceType,
    bool? isLoading,
  }) {
    return WebViewState(
      baseUrl: baseUrl ?? this.baseUrl,
      html: html ?? this.html,
      headerMap: headerMap ?? this.headerMap,
      sourceVerificationEnable:
          sourceVerificationEnable ?? this.sourceVerificationEnable,
      refetchAfterSuccess: refetchAfterSuccess ?? this.refetchAfterSuccess,
      sourceName: sourceName ?? this.sourceName,
      sourceOrigin: sourceOrigin ?? this.sourceOrigin,
      sourceType: sourceType ?? this.sourceType,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// WebView ViewModel - 对应原 Android 项目的 WebViewModel.kt
///
/// TODO: 需要实现完整的 WebView 数据加载和验证逻辑
class WebViewModel extends StateNotifier<WebViewState> {
  WebViewModel() : super(const WebViewState());

  /// 初始化数据（对应原项目 initData 方法，Line 39-65）
  Future<void> initData({
    required String url,
    String? sourceName,
    String? sourceOrigin,
    int sourceType = 0,
    bool sourceVerificationEnable = false,
    bool refetchAfterSuccess = true,
    required VoidCallback onSuccess,
    required VoidCallback onError,
  }) async {
    state = state.copyWith(isLoading: true);

    try {
      if (url.isEmpty) {
        throw Exception('url不能为空');
      }

      state = state.copyWith(
        sourceName: sourceName ?? '',
        sourceOrigin: sourceOrigin ?? '',
        sourceType: sourceType,
        sourceVerificationEnable: sourceVerificationEnable,
        refetchAfterSuccess: refetchAfterSuccess,
        baseUrl: url,
        isLoading: false,
      );

      // TODO: 实现完整的 URL 分析和 HTML 获取逻辑
      // 1. 获取书源
      // 2. 分析 URL
      // 3. 如果是 POST 请求，获取 HTML

      onSuccess();
    } catch (e) {
      state = state.copyWith(isLoading: false);
      onError();
      // TODO: 显示错误提示
      print('WebView 初始化失败: $e');
    }
  }

  /// 保存图片（对应原项目 saveImage 方法，Line 67-84）
  Future<void> saveImage(String? webPic, String path) async {
    if (webPic == null) return;

    try {
      // TODO: 实现图片保存逻辑
      // 1. 将 webData 转换为 bitmap
      // 2. 保存到指定路径
      print('保存图片: $webPic -> $path');
    } catch (e) {
      // TODO: 显示错误提示
      print('保存图片失败: $e');
    }
  }

  /// 将 Web 数据转换为 Bitmap（对应原项目 webData2bitmap 方法，Line 86-94）
  Future<List<int>?> webDataToBitmap(String data) async {
    try {
      // 判断是否是有效 URL
      if (_isValidUrl(data)) {
        // TODO: 从 URL 下载图片
        // final response = await http.get(Uri.parse(data));
        // return response.bodyBytes;
        return null;
      } else {
        // Base64 解码
        final parts = data.split(',');
        if (parts.length > 1) {
          return base64.decode(parts[1]);
        }
      }
    } catch (e) {
      print('转换图片失败: $e');
    }
    return null;
  }

  /// 保存验证结果（对应原项目 saveVerificationResult 方法，Line 96-124）
  Future<void> saveVerificationResult({
    required String html,
    required VoidCallback onSuccess,
  }) async {
    if (!state.sourceVerificationEnable) {
      onSuccess();
      return;
    }

    try {
      if (state.refetchAfterSuccess) {
        // TODO: 重新获取 HTML
        // final source = await appDb.bookSourceDao.getBookSource(state.sourceOrigin);
        // final analyzeUrl = AnalyzeUrl(...);
        // final response = await analyzeUrl.getStrResponseAwait(useWebView: false);
        // html = response.body;

        // TODO: 实现 SourceVerificationHelp.setResult
        print('保存验证结果: ${state.sourceOrigin}');
        onSuccess();
      } else {
        // 使用当前 HTML
        // TODO: 实现 SourceVerificationHelp.setResult
        print('保存验证结果: ${state.sourceOrigin}');
        onSuccess();
      }
    } catch (e) {
      print('保存验证结果失败: $e');
    }
  }

  /// 禁用书源（对应原项目 disableSource 方法，Line 126-132）
  Future<void> disableSource(VoidCallback callback) async {
    try {
      // TODO: 实现 SourceHelp.enableSource
      print('禁用书源: ${state.sourceOrigin}');
      callback();
    } catch (e) {
      print('禁用书源失败: $e');
    }
  }

  /// 删除书源（对应原项目 deleteSource 方法，Line 134-140）
  Future<void> deleteSource(VoidCallback callback) async {
    try {
      // TODO: 实现 SourceHelp.deleteSource
      print('删除书源: ${state.sourceOrigin}');
      callback();
    } catch (e) {
      print('删除书源失败: $e');
    }
  }

  /// 检查是否是有效 URL
  bool _isValidUrl(String url) {
    return url.startsWith('http://') || url.startsWith('https://');
  }
}

typedef VoidCallback = void Function();

final webViewModelProvider = StateNotifierProvider<WebViewModel, WebViewState>(
  (ref) => WebViewModel(),
);
