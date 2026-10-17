/// MCP 访问控制 - 对应原项目 web/mcp/McpAccess.kt
///
/// 防护（对齐上游）：
/// - 令牌：`X-Legado-Token` 头，常量时间比较（AppConfig.matchesJsSourceApiToken）
/// - Host/Origin：仅本机回环与局域网网卡地址放行，Origin 必须匹配白名单
library;

import 'dart:io';

/// MCP 访问控制
class McpAccess {
  const McpAccess._();

  /// MCP 端点路径（对应上游 PATH）
  static const String path = '/mcp';

  /// 令牌头名（对应上游 TOKEN_HEADER）
  static const String tokenHeader = 'X-Legado-Token';

  /// 放行的 Host 列表（对应上游 allowedHosts）
  static List<String> allowedHosts(List<String> addresses) {
    final hosts = <String>[
      'localhost',
      '127.0.0.1',
      '[::1]',
      ...addresses,
    ];
    return hosts.toSet().toList();
  }

  /// 放行的 Origin 列表（对应上游 allowedOrigins）
  static List<String> allowedOrigins(List<String> hosts) {
    return hosts.map((host) => 'http://$host').toList();
  }

  /// 端点 URL 列表（对应上游 endpointUrls）
  static List<String> endpointUrls(List<String> addresses, int port) {
    final hosts = addresses.isEmpty ? ['127.0.0.1'] : addresses;
    return hosts.map((host) => 'http://$host:$port$path').toList();
  }

  /// 校验 Host/Origin（返回错误信息；null 表示通过）
  ///
  /// 令牌校验由调用方负责（对应上游 BookSourceController 侧），
  /// 本类保持纯函数便于测试。
  ///
  /// Host 头与 Origin 均剥离端口后按 host 比较（上游白名单为无端口形式，
  /// 浏览器 Origin 自带端口，故按 host 比对）。
  static String? validateHostOrigin({
    String? hostHeader,
    String? originHeader,
    required List<String> addresses,
  }) {
    final hosts = allowedHosts(addresses);
    final host = _normalizeHost(hostHeader);
    if (host == null || !hosts.contains(host)) {
      return 'MCP 访问被拒绝：Host 不在白名单';
    }
    final origin = originHeader?.trim();
    if (origin != null && origin.isNotEmpty) {
      final originHost = _normalizeHost(origin);
      if (originHost == null || !hosts.contains(originHost)) {
        return 'MCP 访问被拒绝：Origin 不在白名单';
      }
    }
    return null;
  }

  /// 归一化主机名：去 scheme/端口/路径，转小写；`[::1]` 形式去端口保留方括号
  static String? _normalizeHost(String? value) {
    if (value == null) return null;
    var text = value.trim().toLowerCase();
    if (text.isEmpty) return null;
    // Origin 形式：http://host[:port]
    final schemeIndex = text.indexOf('://');
    if (schemeIndex >= 0) {
      text = text.substring(schemeIndex + 3);
    }
    // 去路径
    final slashIndex = text.indexOf('/');
    if (slashIndex >= 0) text = text.substring(0, slashIndex);
    // IPv6 字面量 [::1]:1122 → [::1]
    if (text.startsWith('[')) {
      final end = text.indexOf(']');
      return end > 0 ? text.substring(0, end + 1) : text;
    }
    // 去端口（仅在最后一个冒号后全为数字时）
    final colonIndex = text.lastIndexOf(':');
    if (colonIndex > 0 && int.tryParse(text.substring(colonIndex + 1)) != null) {
      text = text.substring(0, colonIndex);
    }
    return text.isEmpty ? null : text;
  }
}

/// 本机网卡地址（对应上游 NetworkUtils.getLocalInetAddresses）
Future<List<String>> localInetAddresses() async {
  try {
    final interfaces = await NetworkInterface.list();
    return interfaces
        .expand((i) => i.addresses)
        .map((a) => a.address)
        .toList();
  } catch (_) {
    return const [];
  }
}
