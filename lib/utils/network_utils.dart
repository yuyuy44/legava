import 'dart:io';
import 'package:http/http.dart' as http;
import 'regex_extensions.dart';

/// 网络工具类 - 对应原 Android 项目的 NetworkUtils.kt
class NetworkUtils {
  /// 检查网络连接是否可用
  static Future<bool> isAvailable() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  /// 获取 IP 地址
  static Future<String?> getIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list();
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (addr.type == InternetAddressType.IPv4) {
            return addr.address;
          }
        }
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  /// 检查 URL 是否有效
  static bool isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https');
    } catch (e) {
      return false;
    }
  }

  /// 获取域名
  static String? getDomain(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return null;
    }
  }

  /// 测试网络连接速度
  static Future<int> testSpeed(String testUrl) async {
    try {
      final startTime = DateTime.now();
      final response = await http.get(Uri.parse(testUrl));
      final endTime = DateTime.now();

      if (response.statusCode == 200) {
        final duration = endTime.difference(startTime).inMilliseconds;
        return duration > 0 ? duration : 1;
      }
      return -1;
    } catch (e) {
      return -1;
    }
  }

  /// 检查端口是否开放
  static Future<bool> isPortOpen(
    String host,
    int port, {
    int timeout = 3000,
  }) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeout),
      );
      await socket.close();
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取本地主机名
  static String getHostName() {
    return Platform.localHostname;
  }

  /// 常见多级公共后缀（对齐 Public Suffix List 常用项）
  static const List<String> _multiPartPublicSuffixes = [
    'com.cn',
    'net.cn',
    'org.cn',
    'gov.cn',
    'edu.cn',
    'co.uk',
    'org.uk',
    'ac.uk',
    'com.au',
    'net.au',
    'co.jp',
    'com.br',
    'com.tw',
    'com.hk',
  ];

  /// 判断是否为 IP 地址（对应原项目 NetworkUtils.isIPAddress）
  static bool isIpAddress(String host) {
    return RegexExtensions.ipRegex.hasMatch(host);
  }

  /// 获取有效顶级域名+1（对应原项目 NetworkUtils.getSubDomain）
  ///
  /// http://1.2.3.4 => 1.2.3.4
  /// https://www.example.com => example.com
  /// http://www.biquge.com.cn => biquge.com.cn
  /// http://www.content.example.com => example.com
  static String getSubDomain(String url) {
    final baseUrl = getBaseUrl(url);
    if (baseUrl == null) return url;
    try {
      final host = Uri.parse(baseUrl).host;
      if (host.isEmpty) return baseUrl;
      if (isIpAddress(host)) return host;

      final parts = host.split('.');
      if (parts.length <= 2) return host;

      for (final suffix in _multiPartPublicSuffixes) {
        if (host == suffix || host.endsWith('.$suffix')) {
          final suffixPartCount = suffix.split('.').length;
          if (parts.length > suffixPartCount) {
            return parts.sublist(parts.length - suffixPartCount - 1).join('.');
          }
          return host;
        }
      }

      return '${parts[parts.length - 2]}.${parts[parts.length - 1]}';
    } catch (_) {
      return baseUrl;
    }
  }

  /// 获取有效顶级域名+1，失败返回 null（对应原项目 getSubDomainOrNull）
  static String? getSubDomainOrNull(String url) {
    final baseUrl = getBaseUrl(url);
    if (baseUrl == null) return null;
    try {
      return getSubDomain(url);
    } catch (_) {
      return null;
    }
  }

  /// 获取 URL 的 base URL（协议 + 域名）
  ///
  /// 对应原项目: NetworkUtils.getBaseUrl()
  static String? getBaseUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (uri.scheme.isEmpty || uri.host.isEmpty) {
        return null;
      }
      return '${uri.scheme}://${uri.host}';
    } catch (e) {
      return null;
    }
  }

  /// 将相对URL转换为绝对URL
  static String getAbsoluteURL(String baseUrl, String relativeUrl) {
    if (relativeUrl.isEmpty) return baseUrl;

    // 如果已经是绝对URL，直接返回
    if (relativeUrl.startsWith('http://') ||
        relativeUrl.startsWith('https://')) {
      return relativeUrl;
    }

    // 处理协议相对URL
    if (relativeUrl.startsWith('//')) {
      try {
        final uri = Uri.parse(baseUrl);
        return '${uri.scheme}:$relativeUrl';
      } catch (e) {
        return relativeUrl;
      }
    }

    // 处理根路径相对URL
    if (relativeUrl.startsWith('/')) {
      try {
        final uri = Uri.parse(baseUrl);
        return '${uri.scheme}://${uri.host}$relativeUrl';
      } catch (e) {
        return relativeUrl;
      }
    }

    // 处理相对路径
    try {
      final baseUri = Uri.parse(baseUrl);
      final resolved = baseUri.resolve(relativeUrl);
      return resolved.toString();
    } catch (e) {
      return relativeUrl;
    }
  }
}
