import 'dart:io';
import 'package:http/http.dart' as http;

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
