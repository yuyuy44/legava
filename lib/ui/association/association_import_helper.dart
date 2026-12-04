/// 关联导入辅助工具 - 对应原项目的 URL/URI 导入逻辑
///
/// 功能：
/// - 从 URL 导入 JSON 数据
/// - 从 URI/文件路径导入 JSON 数据
/// - 处理 #requestWithoutUA 特殊标记
/// - 提供文件选择器支持（跨平台）
/// - 支持 Android SAF URI（通过 MethodChannel）
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:file_drop/file_selector.dart';
import 'package:flutter/services.dart';

import '../../data/entities/highlight_rule.dart';
import '../../helpers/http/http_helper.dart';
import '../../utils/string_extensions.dart'; // isAbsUrl

/// 关联导入辅助类
class AssociationImportHelper {
  static final Dio _dio = HttpHelper().dio;

  // Android SAF MethodChannel
  static const MethodChannel _safChannel = MethodChannel('com.legava.app/saf');

  /// 去掉 UTF-8 BOM。
  ///
  /// 上游并非全局去 BOM，而是在读取边界处理：
  /// `ResponseBody.text()`、`Utf8BomUtils.removeUTF8BOM()`、本地书籍文本、
  /// MCP 书源解析都做了。这里同样只放在导入读取边界，不改变业务解析层。
  static String _stripBom(String text) =>
      text.startsWith('\uFEFF') ? text.substring(1) : text;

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

      return _stripBom(response.data ?? '');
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
      // file:// URI 先转成真实路径
      var path = uri;
      if (path.startsWith('file://')) {
        path = Uri.parse(path).toFilePath();
      }

      // Android 系统分享返回的是 content:// URI，必须走 SAF 读取
      if (Platform.isAndroid && path.startsWith('content://')) {
        return _stripBom(await _readFromSafUri(path));
      }

      final file = File(path);
      if (await file.exists()) {
        return _stripBom(
          utf8.decode(await file.readAsBytes(), allowMalformed: true),
        );
      }

      throw Exception('文件不存在: $uri');
    } catch (e) {
      throw Exception('URI 导入失败: $e');
    }
  }

  /// 把 URI 指向的文件落到临时文件，返回本地路径。
  ///
  /// 用于备份 zip 恢复：[Restore.restore] 只接受本地路径，而系统分享
  /// 给的是 content:// URI。对应上游 FileDoc.fromUri(uri, false) 落盘。
  static Future<String> saveToTempFile(String uri) async {
    var path = uri;
    if (path.startsWith('file://')) {
      path = Uri.parse(path).toFilePath();
    }
    if (Platform.isAndroid && path.startsWith('content://')) {
      final bytes = await _safChannel.invokeMethod<Uint8List>('readBytes', {
        'uri': path,
      });
      if (bytes == null) throw Exception('无法读取 SAF URI: $path');
      final tempDir = await getTemporaryDirectory();
      final name = Uri.tryParse(path)?.pathSegments.lastOrNull ?? 'backup.zip';
      final target = File('${tempDir.path}${Platform.pathSeparator}$name');
      await target.writeAsBytes(bytes);
      return target.path;
    }
    final file = File(path);
    if (!await file.exists()) throw Exception('文件不存在: $uri');
    return path;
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

      // 读取文件内容（UTF-8，中文书源名不能按单字节解码）
      final bytes = await file.readAsBytes();
      return _stripBom(utf8.decode(bytes, allowMalformed: true));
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

      // 读取所有文件内容（UTF-8）
      final results = <String>[];
      for (final file in files) {
        final bytes = await file.readAsBytes();
        results.add(_stripBom(utf8.decode(bytes, allowMalformed: true)));
      }

      return results;
    } catch (e) {
      throw Exception('多文件选择失败: $e');
    }
  }

  /// 规范化导入输入框文本。
  ///
  /// 规范化导入输入框文本。
  ///
  /// 对齐上游：不识别 `@<文件路径>` 前缀（上游的 `@` 用于 `@js:` 等规则
  /// 前缀，文件路径只接受普通路径 / `file://` / `content://`）。
  ///
  /// BOM 去除与上游一致地放在读取边界（`ResponseBody.text()` 等），这里
  /// 只处理用户直接粘贴到输入框的文本。
  static String normalizeInput(String text) {
    final value = text.trim();
    if (value.startsWith('\uFEFF')) {
      return value.substring(1).trimLeft();
    }
    return value;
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
    // file:// / content:// 是标准 URI；桌面端还会拿到 Windows 反斜杠路径，
    // 旧判断只认 '/'，导致 C:\... 被当成 JSON 文本解析并报「不是书源」。
    final looksLikePath =
        (text.contains('/') || text.contains(r'\')) &&
        !text.contains('{') &&
        !text.contains('[');
    return text.startsWith('file://') ||
        text.startsWith('content://') ||
        looksLikePath;
  }

  /// 检测导入类型（对齐上游 jsonImportType 的判定顺序，不能调换）
  static String? detectType(Map<String, dynamic> map) {
    bool has(String camel, String snake) =>
        map.containsKey(camel) || map.containsKey(snake);
    if (map['type'] == HighlightRuleFile.typeValue) return 'highlightRule';
    if (has('bookSourceUrl', 'book_source_url')) return 'bookSource';
    if (has('sourceUrl', 'source_url')) return 'rssSource';
    if (map.containsKey('pattern') &&
        map.containsKey('style') &&
        map.containsKey('uuid') &&
        !map.containsKey('replacement')) {
      return 'highlightRule';
    }
    if (map.containsKey('pattern') &&
        (map.containsKey('style') || map.containsKey('uuid'))) {
      return null;
    }
    if (map.containsKey('pattern')) return 'replaceRule';
    if (has('themeName', 'theme_name')) return 'theme';
    if (has('showRule', 'show_rule')) return 'dictRule';
    if (map.containsKey('name') &&
        (map.containsKey('rule') || map.containsKey('rulePattern'))) {
      return 'txtRule';
    }
    if (map.containsKey('cron') && map.containsKey('script')) return 'autoTask';
    if (map.containsKey('name') && map.containsKey('url')) return 'httpTTS';
    if (map.containsKey('name') && map.containsKey('author')) return 'bookshelf';
    return null;
  }
}
