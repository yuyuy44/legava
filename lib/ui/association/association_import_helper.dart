/// 关联导入辅助工具 - 对应原项目的 URL/URI 导入逻辑
///
/// 功能：
/// - 从 URL 导入 JSON 数据
/// - 从 URI/文件路径导入 JSON 数据
/// - 处理 #requestWithoutUA 特殊标记
/// - 提供文件选择器支持（跨平台）
/// - 支持 Android SAF URI（通过 MethodChannel）
library;

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import '../../helpers/http/http_helper.dart';
import '../../utils/string_extensions.dart'; // isAbsUrl

/// 关联导入辅助类
class AssociationImportHelper {
  static final Dio _dio = HttpHelper().dio;

  // Android SAF MethodChannel
  static const MethodChannel _safChannel = MethodChannel('com.legava.app/saf');

  /// 从 URL 导入 JSON 字符串
  ///
  /// 对应原项目: ImportBookSourceViewModel.importSourceUrl() L189-206
  ///
  /// [url] URL 地址，可能包含 #requestWithoutUA 标记
  /// 返回 JSON 字符串
  static Future<String> importFromUrl(String url) async {
    try {
      // 检查是否包含 #requestWithoutUA 标记
      String actualUrl = url;
      bool withoutUA = false;

      if (url.endsWith('#requestWithoutUA')) {
        actualUrl = url.substring(0, url.lastIndexOf('#requestWithoutUA'));
        withoutUA = true;
      }

      // 发送 HTTP 请求
      final response = await _dio.get<String>(
        actualUrl,
        options: Options(
          headers: withoutUA ? {'User-Agent': 'null'} : null,
          responseType: ResponseType.plain,
        ),
      );

      return response.data ?? '';
    } catch (e) {
      throw Exception('URL 导入失败: $e');
    }
  }

  /// 从 URI/文件路径导入 JSON 字符串
  ///
  /// 对应原项目: ImportBookSourceViewModel.importSourceAwait() L166-177
  ///
  /// [uri] 文件 URI 或路径
  /// 返回 JSON 字符串
  static Future<String> importFromUri(String uri) async {
    try {
      // 尝试作为文件路径读取
      final file = File(uri);

      if (await file.exists()) {
        return await file.readAsString();
      }

      // 如果是 Android SAF URI，使用 MethodChannel 调用原生代码
      if (Platform.isAndroid && uri.startsWith('content://')) {
        return await _readFromSafUri(uri);
      }

      throw Exception('文件不存在: $uri');
    } catch (e) {
      throw Exception('URI 导入失败: $e');
    }
  }

  /// 从 Android SAF URI 读取文件内容
  ///
  /// 对应原项目: Android SAF 文件读取逻辑
  ///
  /// [uri] content:// URI
  /// 返回文件内容字符串
  static Future<String> _readFromSafUri(String uri) async {
    try {
      // 调用 Android 原生方法读取文件内容
      final result = await _safChannel.invokeMethod<String>('readFile', {
        'uri': uri,
      });

      if (result == null) {
        throw Exception('无法读取 SAF URI: $uri');
      }

      return result;
    } catch (e) {
      throw Exception('SAF URI 读取失败: $e');
    }
  }

  /// 从文件选择器导入 JSON 字符串（跨平台）
  ///
  /// 对应原项目: 文件选择逻辑
  ///
  /// [acceptedTypes] 接受的文件类型扩展名列表，默认为 ['json']
  /// 返回 JSON 字符串
  static Future<String> importFromFile({
    List<String> acceptedTypes = const ['json'],
  }) async {
    try {
      // 创建文件类型组
      final typeGroup = XTypeGroup(
        label: 'JSON Files',
        extensions: acceptedTypes,
      );

      // 打开文件选择器
      final file = await openFile(acceptedTypeGroups: [typeGroup]);

      if (file == null) {
        throw Exception('用户取消了文件选择');
      }

      // 读取文件内容
      final bytes = await file.readAsBytes();
      return String.fromCharCodes(bytes);
    } catch (e) {
      throw Exception('文件选择失败: $e');
    }
  }

  /// 从多个文件选择器导入 JSON 字符串列表（跨平台）
  ///
  /// [acceptedTypes] 接受的文件类型扩展名列表，默认为 ['json']
  /// 返回 JSON 字符串列表
  static Future<List<String>> importFromMultipleFiles({
    List<String> acceptedTypes = const ['json'],
  }) async {
    try {
      // 创建文件类型组
      final typeGroup = XTypeGroup(
        label: 'JSON Files',
        extensions: acceptedTypes,
      );

      // 打开多文件选择器
      final files = await openFiles(acceptedTypeGroups: [typeGroup]);

      if (files.isEmpty) {
        throw Exception('用户取消了文件选择');
      }

      // 读取所有文件内容
      final results = <String>[];
      for (final file in files) {
        final bytes = await file.readAsBytes();
        results.add(String.fromCharCodes(bytes));
      }

      return results;
    } catch (e) {
      throw Exception('多文件选择失败: $e');
    }
  }

  /// 判断文本是否为绝对 URL
  ///
  /// 对应原项目各 ImportXxxViewModel 里的 `text.isAbsUrl()`
  /// （ImportBookSourceViewModel.kt:162、ImportRssSourceViewModel.kt:148、
  /// ImportReplaceRuleViewModel.kt:98、ImportDictRuleViewModel.kt:94 …）。
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  static bool isAbsUrl(String text) => text.isAbsUrl();

  /// 判断文本是否为 URI
  ///
  /// 对应原项目: StringUtils.isUri()
  static bool isUri(String text) {
    // 简单判断：以 file:// 或 content:// 开头，或者是有效的文件路径
    return text.startsWith('file://') ||
        text.startsWith('content://') ||
        (text.contains('/') && !text.contains('{') && !text.contains('['));
  }
}
