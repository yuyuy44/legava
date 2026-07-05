/// 在线导入 ViewModel - 对应原项目 OnLineImportViewModel.kt (111行)
///
/// 功能：
/// - 从 URL 获取文本内容
/// - 从 URL 获取字节内容
/// - 导入阅读配置（ZIP 文件）
/// - 判断类型并导入（根据 Content-Type）
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../../helpers/config/read_book_config.dart';
import '../../helpers/http/http_helper.dart'; // HttpHelper（对齐原项目 okHttpClient 单例）
import '../../utils/json_extensions.dart'; // JsonExtensions
import 'base_association_view_model.dart';

/// 在线导入状态
class OnLineImportState {
  /// 错误信息
  final String? error;

  /// 是否正在加载
  final bool isLoading;

  const OnLineImportState({this.error, this.isLoading = false});

  OnLineImportState copyWith({String? error, bool? isLoading}) {
    return OnLineImportState(
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// 在线导入 ViewModel
class OnLineImportViewModel
    extends BaseAssociationViewModel<OnLineImportState> {
  OnLineImportViewModel() : super(const OnLineImportState());

  /// 导入成功回调（实现父类抽象方法）
  ///
  /// 对应原项目: BaseAssociationViewModel.successLive
  @override
  Future<void> onImportSuccess(String type, String json) async {
    // 在线导入成功，由其他模块处理
  }

  /// 从 URL 获取文本内容
  ///
  /// 对应原项目: OnLineImportViewModel.getText() L19-36
  Future<String?> getText(String url) async {
    state = state.copyWith(isLoading: true);

    try {
      // 处理 #requestWithoutUA 后缀
      String actualUrl = url;
      Map<String, String>? headers;

      if (url.endsWith('#requestWithoutUA')) {
        actualUrl = url.substringBeforeLast('#requestWithoutUA');
        headers = {'User-Agent': 'null'};
      }

      // 使用 HttpHelper 单例的 Dio（对齐原项目 okHttpClient）
      // 配置了 badCertificateCallback / Cookie / UA / 超时，避免 SSL 握手失败
      final dio = HttpHelper().dio;
      final response = await dio.get<String>(
        actualUrl,
        options: Options(headers: headers, responseType: ResponseType.plain),
      );

      state = state.copyWith(isLoading: false);
      return response.data;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  /// 从 URL 获取字节内容
  ///
  /// 对应原项目: OnLineImportViewModel.getBytes() L38-55
  Future<Uint8List?> getBytes(String url) async {
    state = state.copyWith(isLoading: true);

    try {
      // 处理 #requestWithoutUA 后缀
      String actualUrl = url;
      Map<String, String>? headers;

      if (url.endsWith('#requestWithoutUA')) {
        actualUrl = url.substringBeforeLast('#requestWithoutUA');
        headers = {'User-Agent': 'null'};
      }

      // 使用 HttpHelper 单例的 Dio（对齐原项目 okHttpClient）
      // 配置了 badCertificateCallback / Cookie / UA / 超时，避免 SSL 握手失败
      final dio = HttpHelper().dio;
      final response = await dio.get<List<int>>(
        actualUrl,
        options: Options(headers: headers, responseType: ResponseType.bytes),
      );

      state = state.copyWith(isLoading: false);
      return Uint8List.fromList(response.data!);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  /// 导入阅读配置
  ///
  /// 对应原项目: OnLineImportViewModel.importReadConfig() L57-76
  Future<void> importReadConfig(Uint8List bytes) async {
    try {
      // 使用 ReadBookConfig 导入配置
      final config = await ReadBookConfig.import(bytes);

      // 更新配置列表：如果名称相同则替换，否则添加
      final existingIndex = ReadBookConfig.configList.indexWhere(
        (c) => c.name == config.name,
      );

      if (existingIndex != -1) {
        // 替换现有配置
        ReadBookConfig.configList[existingIndex] = config;
      } else {
        // 添加新配置
        ReadBookConfig.configList.add(config);
      }

      // 保存配置列表
      await ReadBookConfig.saveConfigList();
    } catch (e) {
      state = state.copyWith(error: e.toString());
      rethrow;
    }
  }

  /// 判断类型并导入
  ///
  /// 对应原项目: OnLineImportViewModel.determineType() L78-109
  ///
  /// 使用 GET 请求一次获取内容和类型（与原项目一致，不使用 HEAD+GET 两次请求）
  /// 检查 Content-Type 判断类型，如果是 zip/octet-stream 则按 readConfig 处理，否则解析 JSON 判断类型
  ///
  /// 返回: 导入的类型名称（bookSource/rssSource/replaceRule/httpTTS/dictRule/txtRule/theme/readConfig）
  /// 用于 Activity 根据类型显示对应的导入对话框
  Future<String?> determineType(String url) async {
    try {
      // 处理 #requestWithoutUA 后缀
      String actualUrl = url;
      Map<String, String>? headers;

      if (url.endsWith('#requestWithoutUA')) {
        actualUrl = url.substringBeforeLast('#requestWithoutUA');
        headers = {'User-Agent': 'null'};
      }

      // 使用 HttpHelper 单例的 Dio（对齐原项目 okHttpClient.newCallResponseBody）
      // 配置了 badCertificateCallback / Cookie / UA / 超时，避免 SSL 握手失败
      final dio = HttpHelper().dio;
      final response = await dio.get<List<int>>(
        actualUrl,
        options: Options(headers: headers, responseType: ResponseType.bytes),
      );

      final contentType = response.headers.value('content-type')?.toLowerCase();

      // 根据 Content-Type 判断处理方式（对应原项目 when (rs.contentType())）
      if (contentType != null &&
          (contentType.contains('application/zip') ||
              contentType.contains('application/octet-stream'))) {
        // ZIP 文件：导入阅读配置
        return 'readConfig';
      } else {
        // 其他类型：从响应体解析文本内容后根据 JSON 字段判断类型
        final bytes = response.data;
        if (bytes == null || bytes.isEmpty) {
          return null;
        }

        final text = utf8.decode(bytes, allowMalformed: true);
        if (text.isEmpty) {
          return null;
        }

        // 解析 JSON 判断类型（大文本在 isolate 中解码，避免阻塞 UI）
        final parsed = await JsonExtensions.decodeInIsolate(text);
        if (parsed == null) {
          return null;
        }

        Map<String, dynamic> map;
        if (parsed is List) {
          if (parsed.isEmpty) return null;
          final first = parsed[0];
          if (first is! Map<String, dynamic>) return null;
          map = first;
        } else if (parsed is Map<String, dynamic>) {
          map = parsed;
        } else {
          return null;
        }

        // 根据 JSON 内容判断类型（对应原项目 BaseAssociationViewModel._detectImportType）
        if (map.containsKey('bookSourceUrl')) {
          return 'bookSource';
        } else if (map.containsKey('sourceUrl')) {
          return 'rssSource';
        } else if (map.containsKey('pattern')) {
          return 'replaceRule';
        } else if (map.containsKey('themeName')) {
          return 'theme';
        } else if (map.containsKey('showRule')) {
          return 'dictRule';
        } else if (map.containsKey('name') && map.containsKey('rule')) {
          return 'txtRule';
        } else if (map.containsKey('name') && map.containsKey('url')) {
          return 'httpTTS';
        }

        return null;
      }
    } catch (e) {
      state = state.copyWith(error: e.toString());
      rethrow;
    }
  }
}

/// 扩展方法：substringBeforeLast
extension StringExtension on String {
  String substringBeforeLast(String separator) {
    final index = lastIndexOf(separator);
    if (index == -1) return this;
    return substring(0, index);
  }
}

/// Provider
final onLineImportProvider =
    StateNotifierProvider<OnLineImportViewModel, OnLineImportState>(
      (ref) => OnLineImportViewModel(),
    );
