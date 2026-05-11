/// 直链上传工具 - 对应原 Android 项目的 help/DirectLinkUpload.kt
///
/// 用于将文件上传到图床或网盘，获取直链下载地址
///
/// 支持多个上传源（喵公子网盘①、喵公子网盘②、橘涂书源网盘等）
/// 支持自定义上传规则配置
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';
import '../utils/archive_utils.dart'; // ZIP 压缩工具
import '../utils/js_engine/js_engine_manager.dart'; // JS 引擎
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl

/// 直链上传器
class DirectLinkUpload {
  /// 配置文件名
  static const String ruleFileName = 'directLinkUploadRule.json';

  /// 默认上传规则列表
  static final List<UploadRule> defaultRules = [
    UploadRule(
      uploadUrl:
          'https://sy.nyasama.net/shuyuan,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule:
          r'$.data@js:if (result == "") "" else "https://shuyuan.nyasama.net/shuyuan/" + result',
      summary: '喵公子网盘①(有效期30天·香港G口)',
      compress: false,
    ),
    UploadRule(
      uploadUrl:
          'https://sy.mgz6.com/shuyuan,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule:
          r'$.data@js:if (result == "") "" else "https://shuyuan.mgz6.com/shuyuan/" + result',
      summary: '喵公子网盘②(有效期7天)',
      compress: false,
    ),
    UploadRule(
      uploadUrl:
          'http://v2.jt12.eu/up-v2.php,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule: r'$.msg',
      summary: '橘涂书源网盘2.0 Beta(永久有效)',
      compress: false,
    ),
  ];

  /// 上传文件
  ///
  /// [fileName] 文件名
  /// [file] 文件内容（可以是 File、Uint8List 或 String）
  /// [contentType] 内容类型
  /// [rule] 上传规则（默认使用配置的规则）
  ///
  /// 返回：下载直链 URL
  static Future<String> upload(
    String fileName,
    dynamic file,
    String contentType, {
    UploadRule? rule,
  }) async {
    final uploadRule = rule ?? await _getRule();

    // 验证配置
    if (uploadRule.uploadUrl.isEmpty) {
      throw Exception('上传url未配置');
    }
    if (uploadRule.downloadUrlRule.isEmpty) {
      throw Exception('下载地址规则未配置');
    }

    var mFileName = fileName;
    dynamic mFile = file;
    var mContentType = contentType;

    // 如果需要压缩
    if (uploadRule.compress && contentType != 'application/zip') {
      mFileName = '$fileName.zip';
      mContentType = 'application/zip';
      mFile = await _compressFile(file, fileName);
    }

    try {
      // 解析上传 URL（可能包含配置）
      final urlConfig = _parseUploadUrl(uploadRule.uploadUrl);
      final url = urlConfig['url'] as String;
      final config = urlConfig['config'] as Map<String, dynamic>?;

      // 构建 body 配置（对应原项目的 JSON 格式）
      final bodyConfig = config != null
          ? jsonEncode(config)
          : '{"file": "fileRequest"}';

      // 创建 AnalyzeUrl 实例
      final analyzeUrl = AnalyzeUrl(
        mUrl: '$url,$bodyConfig',
        headerMapF: config?['headers'] as Map<String, String>?,
      );

      // 执行上传
      final response = await analyzeUrl.upload(mFileName, mFile, mContentType);

      // 清理临时文件
      if (mFile is File) {
        await mFile.delete();
      }

      // 解析下载链接
      final downloadUrl = _parseDownloadUrl(
        response.body ?? '',
        uploadRule.downloadUrlRule,
      );

      if (downloadUrl.isEmpty) {
        throw Exception('上传失败,${response.body}');
      }

      return downloadUrl;
    } catch (e) {
      // 清理临时文件
      if (mFile is File) {
        try {
          await mFile.delete();
        } catch (_) {}
      }
      rethrow;
    }
  }

  /// 获取当前使用的上传规则
  static Future<UploadRule> _getRule() async {
    final config = await _getConfig();
    return config ?? defaultRules.first;
  }

  /// 获取配置的上传规则
  static Future<UploadRule?> _getConfig() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final configFile = File('${appDir.path}/$ruleFileName');

      if (!await configFile.exists()) {
        return null;
      }

      final jsonStr = await configFile.readAsString();
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return UploadRule.fromJson(json);
    } catch (e) {
      print('读取上传规则配置失败: $e');
      return null;
    }
  }

  /// 获取配置（对应原项目的 getConfig）
  static Future<Map<String, dynamic>?> getConfig() async {
    final rule = await _getConfig();
    if (rule == null) return null;
    return rule.toJson();
  }

  /// 保存上传规则配置
  static Future<void> putConfig(UploadRule rule) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final configFile = File('${appDir.path}/$ruleFileName');
      await configFile.writeAsString(jsonEncode(rule.toJson()));
    } catch (e) {
      print('保存上传规则配置失败: $e');
      rethrow;
    }
  }

  /// 删除上传规则配置
  static Future<void> delConfig() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final configFile = File('${appDir.path}/$ruleFileName');
      if (await configFile.exists()) {
        await configFile.delete();
      }
    } catch (e) {
      print('删除上传规则配置失败: $e');
    }
  }

  /// 获取当前规则的摘要
  static Future<String> getSummary() async {
    final rule = await _getRule();
    return rule.summary;
  }

  /// 解析上传 URL（可能包含配置）
  static Map<String, dynamic> _parseUploadUrl(String uploadUrl) {
    // 格式：url,{"method":"POST","body": {...},"type": "multipart/form-data"}
    final parts = uploadUrl.split(',{');
    if (parts.length == 1) {
      return {'url': uploadUrl.trim(), 'config': null};
    }

    final url = parts[0].trim();
    final configStr = '{${parts.sublist(1).join(',{')}';

    try {
      final config = jsonDecode(configStr) as Map<String, dynamic>;
      return {'url': url, 'config': config};
    } catch (e) {
      print('解析上传配置失败: $e');
      return {'url': url, 'config': null};
    }
  }

  /// 解析下载链接
  static String _parseDownloadUrl(String responseBody, String rule) {
    // 检查是否包含 JS 表达式（格式：$.xxx@js:...）
    final jsMatch = RegExp(r'^(.+)@js:(.+)$', multiLine: true).firstMatch(rule);

    if (jsMatch != null) {
      // 有 JS 表达式，使用 JS 引擎执行
      final jsonPath = jsMatch.group(1)?.trim() ?? '';
      final jsCode = jsMatch.group(2)?.trim() ?? '';

      // 先提取 JSON 数据
      dynamic data;
      if (jsonPath.startsWith(r'$.')) {
        final key = jsonPath.substring(2);
        try {
          final json = jsonDecode(responseBody) as Map<String, dynamic>;
          data = json[key];
        } catch (e) {
          print('解析 JSON 失败: $e');
          return '';
        }
      } else {
        data = responseBody;
      }

      // 执行 JS 表达式
      try {
        final manager = JsEngineManager.createSync();
        final engine = manager.createEngine('DirectLinkUpload');

        // 将数据传递给 JS
        engine.evaluate('var result = ${jsonEncode(data)};');

        // 执行 JS 代码
        final jsResult = engine.evaluate(jsCode);
        final result = jsResult.stringResult.trim();

        return result;
      } catch (e) {
        print('执行 JS 表达式失败: $e');
        return '';
      }
    }

    // 简单的 JSONPath 解析（支持 $.xxx）
    if (rule.startsWith(r'$.')) {
      final key = rule.substring(2);
      try {
        final json = jsonDecode(responseBody) as Map<String, dynamic>;
        return json[key]?.toString() ?? '';
      } catch (e) {
        print('解析下载链接失败: $e');
        return '';
      }
    }

    return '';
  }

  /// 压缩文件
  static Future<dynamic> _compressFile(dynamic file, String fileName) async {
    try {
      if (file is File) {
        // 读取文件内容
        final bytes = await file.readAsBytes();

        // 使用 ArchiveUtils 压缩
        final zipBytes = ArchiveUtils.zipBytes(bytes, fileName);

        // 保存临时 ZIP 文件
        final tempDir = await getTemporaryDirectory();
        final zipFile = File('${tempDir.path}/$fileName.zip');
        await zipFile.writeAsBytes(zipBytes);

        return zipFile;
      } else if (file is Uint8List) {
        // 使用 ArchiveUtils 压缩字节数组
        return ArchiveUtils.zipBytes(file, fileName);
      } else if (file is String) {
        // 压缩字符串
        final bytes = utf8.encode(file);
        return ArchiveUtils.zipBytes(bytes, fileName);
      } else {
        // 其他类型，转换为 JSON 后压缩
        final jsonStr = jsonEncode(file);
        final bytes = utf8.encode(jsonStr);
        return ArchiveUtils.zipBytes(bytes, fileName);
      }
    } catch (e) {
      print('压缩文件失败: $e');
      rethrow;
    }
  }
}

/// 上传规则
class UploadRule {
  /// 上传 URL（可能包含配置）
  String uploadUrl;

  /// 下载链接规则（JSONPath 或 JS 表达式）
  String downloadUrlRule;

  /// 注释/摘要
  String summary;

  /// 是否压缩
  bool compress;

  UploadRule({
    required this.uploadUrl,
    required this.downloadUrlRule,
    required this.summary,
    this.compress = false,
  });

  /// 从 JSON 创建
  factory UploadRule.fromJson(Map<String, dynamic> json) {
    return UploadRule(
      uploadUrl: json['uploadUrl'] as String? ?? '',
      downloadUrlRule: json['downloadUrlRule'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      compress: json['compress'] as bool? ?? false,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'uploadUrl': uploadUrl,
      'downloadUrlRule': downloadUrlRule,
      'summary': summary,
      'compress': compress,
    };
  }

  @override
  String toString() => summary;
}
