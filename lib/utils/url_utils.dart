/// URL 工具类 - 对应原 Android 项目的 UrlUtil.kt
///
/// 提供 URL 解析、编码、解码等功能
library;

import 'package:legado_flutter/constants/app_log.dart';

/// URL 工具类
class UrlUtils {
  /// 不期望的文件后缀（对应原项目 unExpectFileSuffixs）
  /// 有时候文件名在query里，截取path会截到其他内容
  static const List<String> unExpectFileSuffixs = ['php', 'html'];

  /// 文件后缀合法字符正则（对应原项目 fileSuffixRegex）
  static final RegExp fileSuffixRegex = RegExp(r'^[a-z\d]+$', caseSensitive: false);

  /// URL 编码
  static String encode(String text) {
    return Uri.encodeComponent(text);
  }

  /// URL 解码
  static String decode(String text) {
    return Uri.decodeComponent(text);
  }

  /// 编码查询参数
  static String encodeQueryParams(Map<String, String> params) {
    final pairs = <String>[];
    params.forEach((key, value) {
      pairs.add('${Uri.encodeComponent(key)}=${Uri.encodeComponent(value)}');
    });
    return pairs.join('&');
  }

  /// 解码查询参数
  static Map<String, String> decodeQueryParams(String query) {
    final result = <String, String>{};
    if (query.isEmpty) return result;
    
    final pairs = query.split('&');
    for (final pair in pairs) {
      final parts = pair.split('=');
      if (parts.length == 2) {
        result[Uri.decodeComponent(parts[0])] = Uri.decodeComponent(parts[1]);
      }
    }
    
    return result;
  }

  /// 检查是否为有效的 URL
  static bool isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.hasScheme && uri.hasAuthority;
    } catch (e) {
      return false;
    }
  }

  /// 检查是否为 HTTP/HTTPS URL
  static bool isHttpUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.scheme.toLowerCase() == 'http' || 
             uri.scheme.toLowerCase() == 'https';
    } catch (e) {
      return false;
    }
  }

  /// 获取 URL 的域名
  static String? getDomain(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return null;
    }
  }

  /// 获取 URL 的路径
  static String? getPath(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.path;
    } catch (e) {
      return null;
    }
  }

  /// 获取 URL 的查询参数
  static Map<String, String> getQueryParams(String url) {
    try {
      final uri = Uri.parse(url);
      return Map<String, String>.from(uri.queryParameters);
    } catch (e) {
      return {};
    }
  }

  /// 添加查询参数到 URL
  static String addQueryParam(String url, String key, String value) {
    try {
      final uri = Uri.parse(url);
      final newUri = uri.replace(
        queryParameters: {
          ...uri.queryParameters,
          key: value,
        },
      );
      return newUri.toString();
    } catch (e) {
      return url;
    }
  }

  /// 移除查询参数
  static String removeQueryParam(String url, String key) {
    try {
      final uri = Uri.parse(url);
      final params = Map<String, String>.from(uri.queryParameters);
      params.remove(key);
      
      final newUri = uri.replace(queryParameters: params);
      return newUri.toString();
    } catch (e) {
      return url;
    }
  }

  /// 合并基础 URL 和相对路径
  static String combineUrl(String baseUrl, String relativeUrl) {
    if (relativeUrl.isEmpty) return baseUrl;
    
    // 如果已经是绝对 URL，直接返回
    if (relativeUrl.startsWith('http://') || relativeUrl.startsWith('https://')) {
      return relativeUrl;
    }
    
    try {
      final base = Uri.parse(baseUrl);
      final resolved = base.resolve(relativeUrl);
      return resolved.toString();
    } catch (e) {
      return relativeUrl;
    }
  }

  /// 获取文件的扩展名（从 URL）
  static String? getFileExtension(String url) {
    try {
      final uri = Uri.parse(url);
      final path = uri.path;
      final lastDot = path.lastIndexOf('.');
      
      if (lastDot != -1 && lastDot < path.length - 1) {
        return path.substring(lastDot + 1).toLowerCase();
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 判断 URL 是否指向图片文件
  static bool isImageUrl(String url) {
    final ext = getFileExtension(url);
    if (ext == null) return false;
    
    const imageExts = ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'svg'];
    return imageExts.contains(ext);
  }

  /// 判断 URL 是否指向视频文件
  static bool isVideoUrl(String url) {
    final ext = getFileExtension(url);
    if (ext == null) return false;
    
    const videoExts = ['mp4', 'avi', 'mkv', 'mov', 'wmv', 'flv'];
    return videoExts.contains(ext);
  }

  /// 去除 URL 末尾的斜杠
  static String trimTrailingSlash(String url) {
    if (url.endsWith('/')) {
      return url.substring(0, url.length - 1);
    }
    return url;
  }

  /// 确保 URL 以协议开头
  static String ensureProtocol(String url, {String protocol = 'https'}) {
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return url;
    }

    if (url.startsWith('//')) {
      return '$protocol:$url';
    }

    return '$protocol://$url';
  }

  /// 获取合法的文件后缀（对应原项目 UrlUtil.getSuffix）
  ///
  /// [str] URL 或文件名
  /// [default] 默认后缀，当无法提取合法后缀时返回；为 null 时返回 "ext"
  static String getSuffix(String str, [String? defaultSuffix]) {
    // 对应原项目: CustomUrl(str).getUrl()
    //   .substringAfterLast("/")
    //   .substringBefore("?")
    //   .substringBefore("#")
    //   .substringAfterLast(".", "")
    String suffix = '';
    try {
      // 简化处理：取最后一个 / 之后、? 之前、# 之前的部分，再取最后一个 . 之后的内容
      String work = str;
      // 移除 # 锚点
      final hashIdx = work.indexOf('#');
      if (hashIdx != -1) {
        work = work.substring(0, hashIdx);
      }
      // 移除 ? 查询参数
      final queryIdx = work.indexOf('?');
      if (queryIdx != -1) {
        work = work.substring(0, queryIdx);
      }
      // 取最后一个 / 之后
      final slashIdx = work.lastIndexOf('/');
      if (slashIdx != -1) {
        work = work.substring(slashIdx + 1);
      }
      // 取最后一个 . 之后
      final dotIdx = work.lastIndexOf('.');
      if (dotIdx != -1 && dotIdx < work.length - 1) {
        suffix = work.substring(dotIdx + 1);
      }
    } catch (_) {
      suffix = '';
    }

    // 检查截取的后缀字符是否合法 [a-zA-Z0-9]
    if (suffix.length > 5 || !fileSuffixRegex.hasMatch(suffix)) {
      if (defaultSuffix == null) {
        AppLog().put('Cannot find legal suffix:\n target: $str\n suffix: $suffix');
      }
      return defaultSuffix ?? 'ext';
    }
    return suffix;
  }

  /// 从 URL 路径获取文件名（对应原项目 getFileNameFromPath）
  ///
  /// 仅从路径提取，不发起网络请求
  static String? getFileNameFromPath(String fileUrl) {
    try {
      final uri = Uri.parse(fileUrl);
      final path = uri.path;
      if (path.isEmpty) return null;
      final suffix = getSuffix(path, '');
      if (suffix.isNotEmpty && !unExpectFileSuffixs.contains(suffix)) {
        final slashIdx = path.lastIndexOf('/');
        return slashIdx != -1 ? path.substring(slashIdx + 1) : path;
      }
      AppLog().put('getFileNameFromPath: Unexpected file suffix: $suffix');
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 根据 URL 获取文件名（对应原项目 UrlUtil.getFileName）
  ///
  /// 简化实现：仅从 URL 路径提取文件名，不发起 HEAD 请求
  /// 原项目会通过 HEAD 请求读取 Content-Disposition 响应头获取文件名
  /// Flutter 中如需更精确的文件名，可在调用方处理响应头
  static String? getFileName(String fileUrl, [Map<String, String>? headerMap]) {
    try {
      return getFileNameFromPath(fileUrl);
    } catch (e) {
      return null;
    }
  }
}
