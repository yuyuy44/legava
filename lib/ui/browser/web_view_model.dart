import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/helpers/source/source_verification_help.dart';
import 'package:legado_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:http/http.dart' as http;
import 'package:legado_flutter/utils/a_cache.dart';
import 'package:legado_flutter/constants/app_const.dart';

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

      // 1. 获取书源（对应原项目 Line 52）
      final source = await SourceHelp.getSource(sourceOrigin, sourceType);

      // 2. 分析 URL（对应原项目 Line 53）
      final analyzeUrl = AnalyzeUrl(mUrl: url, source: source);

      // 3. 更新状态（对应原项目 Line 54-55）
      state = state.copyWith(
        sourceName: sourceName ?? '',
        sourceOrigin: sourceOrigin ?? '',
        sourceType: sourceType,
        sourceVerificationEnable: sourceVerificationEnable,
        refetchAfterSuccess: refetchAfterSuccess,
        baseUrl: analyzeUrl.url,
        headerMap: analyzeUrl.headerMap,
        isLoading: false,
      );

      // 4. 如果是 POST 请求，获取 HTML（对应原项目 Line 56-58）
      if (analyzeUrl.method == 'POST') {
        final response = await analyzeUrl.getStrResponseAwait(
          useWebViewParam: false,
        );
        state = state.copyWith(html: response.body);
      }

      onSuccess();
    } catch (e) {
      state = state.copyWith(isLoading: false);
      onError();
      print('WebView 初始化失败: $e');
    }
  }

  /// 保存图片（对应原项目 saveImage 方法，Line 67-84）
  Future<void> saveImage(
    String? webPic,
    String path, {
    required Function(String) onSuccess,
    required Function(String) onError,
  }) async {
    if (webPic == null) return;

    try {
      // 1. 生成文件名（对应原项目 Line 70）
      final now = DateTime.now();
      final fileName =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}${now.second.toString().padLeft(2, '0')}.jpg';

      // 2. 将 webData 转换为 bitmap（对应原项目 Line 71）
      final byteArray = await webDataToBitmap(webPic);
      if (byteArray == null) {
        throw Exception('图片数据为空');
      }

      // 3. 保存到指定路径（对应原项目 Line 72-76）
      final file = File('$path/$fileName');
      await file.writeAsBytes(byteArray);

      // 4. 成功提示（对应原项目 Line 82）
      onSuccess('保存成功');
    } catch (e) {
      // 5. 错误提示（对应原项目 Line 79-80）
      // 清除缓存（对应原项目 Line 79）
      try {
        final cache = await ACache.get();
        await cache.remove(AppConst.imagePathKey);
      } catch (cacheError) {
        print('清除缓存失败: $cacheError');
      }
      onError('保存图片失败: $e');
      print('保存图片失败: $e');
    }
  }

  /// 将 Web 数据转换为 Bitmap（对应原项目 webData2bitmap 方法，Line 86-94）
  Future<List<int>?> webDataToBitmap(String data) async {
    try {
      // 判断是否是有效 URL（对应原项目 Line 87）
      if (_isValidUrl(data)) {
        // 从 URL 下载图片（对应原项目 Line 88-90）
        final response = await http.get(Uri.parse(data));
        if (response.statusCode == 200) {
          return response.bodyBytes;
        } else {
          throw Exception(
            'HTTP ${response.statusCode}: ${response.reasonPhrase}',
          );
        }
      } else {
        // Base64 解码（对应原项目 Line 92）
        final parts = data.split(',');
        if (parts.length > 1) {
          return base64.decode(parts[1]);
        } else {
          // 如果没有逗号分隔符，直接解码整个字符串
          return base64.decode(data);
        }
      }
    } catch (e) {
      print('转换图片失败: $e');
      rethrow; // 重新抛出异常，让调用者处理
    }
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
        // 重新获取 HTML（对应原项目 Line 100-113）
        print('WebView: 重新获取页面内容');

        try {
          // 1. 从数据库获取书源
          final source = await appDb.bookSourceDao.getBookSource(
            state.sourceOrigin,
          );

          if (source != null) {
            // 2. 使用 AnalyzeUrl 重新获取页面内容
            final analyzeUrl = AnalyzeUrl(
              mUrl: state.baseUrl,
              source: source,
              headerMapF: state.headerMap,
            );

            // 3. 发送 HTTP 请求获取页面内容
            final response = await analyzeUrl.getStrResponseAwait(
              useWebViewParam: false, // 不使用 WebView，直接 HTTP 请求
            );

            final newHtml = response.body ?? '';
            print('WebView: 通过 AnalyzeUrl 重新获取成功 (${newHtml.length} 字符)');

            // 4. 保存验证结果（对应原项目 Line 110）
            SourceVerificationHelp.setResult(state.sourceOrigin, newHtml);
          } else {
            // 书源不存在，使用传入的 HTML
            print('WebView: 书源不存在，使用传入的 HTML');
            SourceVerificationHelp.setResult(state.sourceOrigin, html);
          }
        } catch (e) {
          print('WebView: AnalyzeUrl 重新获取失败: $e，使用传入的 HTML');
          // 降级为使用传入的 HTML
          SourceVerificationHelp.setResult(state.sourceOrigin, html);
        }
      } else {
        // 使用当前 HTML（对应原项目 Line 114-123）
        // 注意：原项目通过 webView.evaluateJavascript 获取 HTML
        // 这里直接使用传入的 html 参数
        SourceVerificationHelp.setResult(state.sourceOrigin, html);
      }

      // 成功回调（对应原项目 Line 112/120）
      onSuccess();
    } catch (e) {
      print('保存验证结果失败: $e');
    }
  }

  /// 禁用书源（对应原项目 disableSource 方法，Line 126-132）
  Future<void> disableSource(VoidCallback callback) async {
    try {
      // 禁用书源（对应原项目 Line 128）
      await SourceHelp.enableSource(
        state.sourceOrigin,
        isBookSource: state.sourceType == 0, // 0=book, 1=rss
        enable: false,
      );
      callback();
    } catch (e) {
      print('禁用书源失败: $e');
    }
  }

  /// 删除书源（对应原项目 deleteSource 方法，Line 134-140）
  Future<void> deleteSource(VoidCallback callback) async {
    try {
      // 删除书源（对应原项目 Line 136）
      await SourceHelp.deleteSource(
        state.sourceOrigin,
        state.sourceType, // 0=book, 1=rss
      );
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
