/// URL 工具类 - 对应原 Android 项目的 UrlUtil.kt
///
/// 提供 URL 解析、编码、解码等功能
library;

import 'package:http/http.dart' as http;
import 'package:legava_flutter/constants/app_log.dart';

/// URL 工具类
class UrlUtils {
  /// 不期望的文件后缀（对应原项目 unExpectFileSuffixs）
  /// 有时候文件名在query里，截取path会截到其他内容
  static const List<String> unExpectFileSuffixs = ['php', 'html'];

  /// 分号正则（对应原项目 semicolonRegex，用于分割 Content-Disposition）
  static final RegExp semicolonRegex = RegExp(r';\s*');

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
      // 逐层剥离：先移除 # 锚点、再移除 ? 查询参数、再取最后一个 / 之后、最后取最后一个 . 之后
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
  /// 先尝试从 URL 路径提取文件名；若失败，发起 HEAD 请求读取
  /// Content-Disposition 响应头获取文件名；若存在 Location 重定向，
  /// 从重定向 URL 路径提取文件名。
  ///
  /// [fileUrl] 文件 URL
  /// [headerMap] 请求头（下载链接可能需要 header 才能成功访问）
  static Future<String?> getFileName(
    String fileUrl, [
    Map<String, String>? headerMap,
  ]) async {
    try {
      var fileName = getFileNameFromPath(fileUrl);
      if (fileName != null) return fileName;
      return await _getFileNameFromResponseHeader(fileUrl, headerMap);
    } catch (e) {
      return null;
    }
  }

  /// 从响应头获取文件名（对应原项目 getFileNameFromResponseHeader）
  ///
  /// 通过 HEAD 请求读取 Content-Disposition 和 Location 响应头。
  /// Content-Disposition 支持两种格式：
  /// - `filename="filename"`
  /// - `filename*=charset''filename`（URL 编码）
  static Future<String?> _getFileNameFromResponseHeader(
    String fileUrl,
    Map<String, String>? headerMap,
  ) async {
    final uri = Uri.parse(fileUrl);
    final request = http.Request('HEAD', uri)
      ..followRedirects = false;
    if (headerMap != null) {
      headerMap.forEach((key, value) => request.headers[key] = value);
    }
    final client = http.Client();
    try {
      final streamedResponse = await client.send(request).timeout(
        const Duration(seconds: 10),
      );
      final headers = streamedResponse.headers;

      // 记录响应头日志（对应原项目 if (AppConfig.recordLog || BuildConfig.DEBUG)）
      final headersString = StringBuffer()
        ..write('$fileUrl response header:\n');
      headers.forEach((key, value) {
        headersString.write('$key: $value\n');
      });
      AppLog().put(headersString.toString());

      // Content-Disposition 解析
      final raw = _getHeaderCaseInsensitive(headers, 'content-disposition');
      // Location 跳转
      final redirectUrl = _getHeaderCaseInsensitive(headers, 'location');

      if (raw != null) {
        final fileNames = raw
            .split(semicolonRegex)
            .where((it) => it.contains('filename'))
            .toList();
        final names = <String>{};
        for (final it in fileNames) {
          var fileName = it.substring(it.indexOf('=') + 1).trim();
          // 去除首尾引号
          if (fileName.startsWith('"')) {
            fileName = fileName.substring(1);
          }
          if (fileName.endsWith('"')) {
            fileName = fileName.substring(0, fileName.length - 1);
          }
          if (it.contains('filename*')) {
            // filename*=charset''filename 格式
            final data = fileName.split("''");
            if (data.length >= 2) {
              final encodedName = data[1];
              try {
                final decoded = Uri.decodeComponent(encodedName);
                names.add(decoded);
              } catch (_) {
                names.add(fileName);
              }
            } else {
              names.add(fileName);
            }
          } else {
            names.add(fileName);
          }
        }
        if (names.isNotEmpty) return names.first;
        return null;
      } else if (redirectUrl != null) {
        // 从重定向 URL 路径提取文件名
        String decodedUrl;
        try {
          decodedUrl = Uri.decodeComponent(redirectUrl);
        } catch (_) {
          decodedUrl = redirectUrl;
        }
        return getFileNameFromPath(decodedUrl);
      } else {
        AppLog().put(
          'Cannot obtain URL file name, enable recordLog for response header',
        );
        return null;
      }
    } finally {
      client.close();
    }
  }

  /// 大小写不敏感地获取响应头（HTTP 头名称不区分大小写）
  static String? _getHeaderCaseInsensitive(
    Map<String, String> headers,
    String name,
  ) {
    final lowerName = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lowerName) {
        return entry.value;
      }
    }
    return null;
  }
}
