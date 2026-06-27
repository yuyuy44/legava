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
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import '../utils/archive_utils.dart'; // ZIP 压缩工具
import '../models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl

/// 直链上传器
class DirectLinkUpload {
  /// 配置文件名
  static const String ruleFileName = 'directLinkUploadRule.json';

  /// 默认上传规则列表（硬编码 fallback）
  ///
  /// 对应原项目: defaultRules L73-79
  /// 原项目从 assets/defaultData/directLinkUpload.json 读取
  /// Flutter 优先从 assets 读取，失败时使用此硬编码作为 fallback
  static final List<Rule> _fallbackDefaultRules = [
    Rule(
      uploadUrl:
          'https://sy.nyasama.net/shuyuan,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule:
          r'$.data@js:if (result == "") "" else "https://shuyuan.nyasama.net/shuyuan/" + result',
      summary: '喵公子网盘①(有效期30天·香港G口)',
      compress: false,
    ),
    Rule(
      uploadUrl:
          'https://sy.mgz6.com/shuyuan,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule:
          r'$.data@js:if (result == "") "" else "https://shuyuan.mgz6.com/shuyuan/" + result',
      summary: '喵公子网盘②(有效期7天)',
      compress: false,
    ),
    Rule(
      uploadUrl:
          'http://v2.jt12.eu/up-v2.php,{"method":"POST","body": {"file": "fileRequest"},"type": "multipart/form-data"}',
      downloadUrlRule: r'$.msg',
      summary: '橘涂书源网盘2.0 Beta(永久有效)',
      compress: false,
    ),
  ];

  /// 默认上传规则列表缓存
  static List<Rule>? _defaultRulesCache;

  /// 默认上传规则列表
  ///
  /// 对应原项目: defaultRules L73-79
  ///
  /// 原项目从 assets/defaultData/directLinkUpload.json 读取
  /// Flutter 优先从 assets 读取，失败时使用硬编码 fallback
  static Future<List<Rule>> get defaultRules async {
    if (_defaultRulesCache != null) return _defaultRulesCache!;

    try {
      // 对齐原项目: appCtx.assets.open("defaultData${File.separator}directLinkUpload.json")
      final jsonString = await rootBundle.loadString(
        'assets/defaultData/directLinkUpload.json',
      );
      final List<dynamic> jsonList = jsonDecode(jsonString);
      _defaultRulesCache = jsonList
          .map((e) => Rule.fromJson(e as Map<String, dynamic>))
          .toList();
      return _defaultRulesCache!;
    } catch (e) {
      // assets 读取失败时使用硬编码 fallback
      // 原项目从 assets 读取，Flutter 在某些环境下可能加载失败，使用硬编码保证功能可用
      _defaultRulesCache = _fallbackDefaultRules;
      return _defaultRulesCache!;
    }
  }

  /// 上传文件
  ///
  /// 对应原项目: upLoad() L26-71
  ///
  /// [fileName] 文件名
  /// [file] 文件内容（可以是 File、Uint8List 或 String）
  /// [contentType] 内容类型
  /// [rule] 上传规则（默认使用配置的规则）
  ///
  /// 返回：下载直链 URL
  static Future<String> upLoad(
    String fileName,
    dynamic file,
    String contentType, {
    Rule? rule,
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

      // 解析下载链接（对应原项目 AnalyzeRule.getString(downloadUrlRule)）
      final analyzeRule = AnalyzeRule();
      analyzeRule.setContent(response.body ?? '', baseUrl: response.url);
      final downloadUrl = await analyzeRule.getStringAsync(uploadRule.downloadUrlRule);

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

  /// 上传文件（别名，调用 upLoad）
  ///
  /// 保留 upload 方法名作为兼容别名，内部调用 upLoad
  static Future<String> upload(
    String fileName,
    dynamic file,
    String contentType, {
    Rule? rule,
  }) {
    return upLoad(fileName, file, contentType, rule: rule);
  }

  /// 获取当前使用的上传规则
  static Future<Rule> _getRule() async {
    final config = await _getConfig();
    return config ?? (await defaultRules).first;
  }

  /// 获取配置的上传规则
  static Future<Rule?> _getConfig() async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final configFile = File('${appDir.path}/$ruleFileName');

      if (!await configFile.exists()) {
        return null;
      }

      final jsonStr = await configFile.readAsString();
      final json = jsonDecode(jsonStr) as Map<String, dynamic>;
      return Rule.fromJson(json);
    } catch (_) {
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
  static Future<void> putConfig(Rule rule) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final configFile = File('${appDir.path}/$ruleFileName');
      await configFile.writeAsString(jsonEncode(rule.toJson()));
    } catch (e) {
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
    } catch (_) {}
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
    } catch (_) {
      return {'url': url, 'config': null};
    }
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
      rethrow;
    }
  }
}

/// 上传规则
///
/// 对应原项目: DirectLinkUpload.Rule（内部 data class）L103-114
class Rule {
  /// 上传 URL（可能包含配置）
  String uploadUrl;

  /// 下载链接规则（JSONPath 或 JS 表达式）
  String downloadUrlRule;

  /// 注释/摘要
  String summary;

  /// 是否压缩
  bool compress;

  Rule({
    required this.uploadUrl,
    required this.downloadUrlRule,
    required this.summary,
    this.compress = false,
  });

  /// 从 JSON 创建
  factory Rule.fromJson(Map<String, dynamic> json) {
    return Rule(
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

/// 上传规则别名（兼容旧代码）
///
/// 对应原项目使用 Rule 类名，UploadRule 作为 typedef 别名保持向后兼容
typedef UploadRule = Rule;
