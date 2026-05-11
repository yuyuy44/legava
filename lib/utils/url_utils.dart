/// URL 工具类 - 对应原 Android 项目的 UrlUtil.kt
/// 
/// 提供 URL 解析、编码、解码等功能
class UrlUtils {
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
}
