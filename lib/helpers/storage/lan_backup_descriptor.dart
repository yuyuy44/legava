/// 局域网备份会话描述（二维码内容）
///
/// 对应原项目: lib/../help/storage/LanBackupTransfer.kt Line 32-89 / 183-216
///
/// 这是局域网传输的**数据层**，只做描述信息的编解码与校验，不涉及网络与
/// 加解密，因此可以独立单测。
library;

import 'dart:convert';

/// 局域网备份协议常量（对应原项目 LAN_BACKUP_* 常量）
class LanBackupProtocol {
  const LanBackupProtocol._();

  /// 协议标识
  static const String name = 'legado-lan-backup';

  /// 协议版本
  static const int version = 1;

  /// 会话有效期（5 分钟）
  static const int sessionMs = 5 * 60 * 1000;

  /// 加密后文件上限（32MB）
  static const int maxEncryptedBytes = 32 * 1024 * 1024;

  /// 解压后上限（512MB）
  static const int maxUncompressedBytes = 512 * 1024 * 1024;

  /// 压缩包条目上限
  static const int maxEntries = 10000;

  /// 允许的时钟偏移（5 分钟）：两端时钟不一致时仍能正常工作
  static const int clockSkewMs = 5 * 60 * 1000;

  /// 最少剩余空间（32MB）
  static const int minFreeSpaceBytes = 32 * 1024 * 1024;
}

/// 局域网备份会话描述
///
/// 由发送端生成、经二维码传给接收端。包含连接信息与加密密钥，因此**绝不能
/// 离开局域网**——校验里强制要求 hosts 全是私网地址。
class LanBackupDescriptor {
  final String protocol;
  final int version;

  /// 可用的局域网 IPv4 地址（1-8 个）
  final List<String> hosts;
  final int port;

  /// 会话令牌（32 位十六进制）
  final String token;

  /// AES-GCM 密钥（64 位十六进制 = 32 字节）
  final String key;

  /// AES-GCM 初始化向量（24 位十六进制 = 12 字节）
  final String iv;

  /// 加密后文件大小
  final int size;

  /// 加密文件的 SHA-256（64 位十六进制）
  final String sha256;

  /// 发送端设备名
  final String deviceName;

  /// 会话过期时间（毫秒时间戳）
  final int expiresAt;

  const LanBackupDescriptor({
    this.protocol = LanBackupProtocol.name,
    this.version = LanBackupProtocol.version,
    required this.hosts,
    required this.port,
    required this.token,
    required this.key,
    required this.iv,
    required this.size,
    required this.sha256,
    this.deviceName = '',
    required this.expiresAt,
  });

  factory LanBackupDescriptor.fromJson(Map<String, dynamic> json) {
    final hosts = json['hosts'];
    return LanBackupDescriptor(
      protocol: json['protocol'] as String? ?? '',
      version: json['version'] as int? ?? 0,
      hosts: hosts is List ? hosts.map((e) => e.toString()).toList() : const [],
      port: json['port'] as int? ?? 0,
      token: json['token'] as String? ?? '',
      key: json['key'] as String? ?? '',
      iv: json['iv'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      sha256: json['sha256'] as String? ?? '',
      deviceName: json['deviceName'] as String? ?? '',
      expiresAt: json['expiresAt'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'protocol': protocol,
        'version': version,
        'hosts': hosts,
        'port': port,
        'token': token,
        'key': key,
        'iv': iv,
        'size': size,
        'sha256': sha256,
        'deviceName': deviceName,
        'expiresAt': expiresAt,
      };

  /// 二维码内容（对应原项目 LanBackupSession.qrText）
  String toQrText() => jsonEncode(toJson());

  /// 解析并校验二维码内容，失败抛 [FormatException]
  ///
  /// [now] 当前时间戳，便于测试固定时间。
  factory LanBackupDescriptor.decode(
    String text, {
    int? now,
  }) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('局域网备份内容无效');
    }
    final descriptor = LanBackupDescriptor.fromJson(decoded);
    descriptor.validate(now: now);
    return descriptor;
  }

  /// 校验（对应原项目 validateDescriptor）
  ///
  /// 每项检查都对应上游的一条 require，任何一项不满足都抛 [FormatException]。
  void validate({int? now}) {
    final current = now ?? DateTime.now().millisecondsSinceEpoch;

    _require(protocol == LanBackupProtocol.name, '不是阅读局域网备份');
    _require(version == LanBackupProtocol.version, '不支持的局域网备份版本');

    _require(hosts.isNotEmpty && hosts.length <= 8, '局域网地址无效');
    for (final host in hosts) {
      _require(isIPv4(host), '局域网地址无效');
      _require(isSiteLocalAddress(host), '只允许局域网地址');
    }

    _require(port >= 1024 && port <= 65535, '局域网端口无效');

    _requireHex(token, 32, '会话令牌无效');
    _requireHex(key, 64, '加密密钥无效');
    _requireHex(iv, 24, '加密随机数无效');
    _requireHex(sha256, 64, '文件摘要无效');

    _require(
      size >= 17 && size <= LanBackupProtocol.maxEncryptedBytes,
      '备份文件大小无效',
    );
    _require(deviceName.length <= 80, '设备名称过长');

    _require(
      expiresAt >= current - LanBackupProtocol.clockSkewMs,
      '传输会话已过期',
    );
    _require(
      expiresAt <=
          current + LanBackupProtocol.sessionMs + LanBackupProtocol.clockSkewMs,
      '传输会话时间无效',
    );
  }

  /// 是否为 IPv4 地址（对应原项目 NetworkUtils.isIPv4Address）
  static bool isIPv4(String host) {
    final parts = host.split('.');
    if (parts.length != 4) return false;
    for (final part in parts) {
      if (part.isEmpty || part.length > 3) return false;
      final value = int.tryParse(part);
      if (value == null || value < 0 || value > 255) return false;
      // 不允许 "01" 这类前导零写法，避免歧义
      if (part.length > 1 && part.startsWith('0')) return false;
    }
    return true;
  }

  /// 是否为私网地址（对应原项目 InetAddress.isSiteLocalAddress）
  ///
  /// 只放行 10/8、172.16/12、192.168/16 三段私网。
  static bool isSiteLocalAddress(String host) {
    final parts = host.split('.');
    if (!isIPv4(host)) return false;
    final a = int.parse(parts[0]);
    final b = int.parse(parts[1]);
    if (a == 10) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 192 && b == 168) return true;
    return false;
  }

  static void _require(bool condition, String message) {
    if (!condition) throw FormatException(message);
  }

  static void _requireHex(String value, int length, String message) {
    if (value.length != length || !RegExp(r'^[0-9a-f]+$').hasMatch(value)) {
      throw FormatException(message);
    }
  }
}

/// 接收到的局域网备份（对应原项目 ReceivedLanBackup）
class ReceivedLanBackup {
  final LanBackupDescriptor descriptor;

  /// 解密后的备份文件路径
  final String file;

  /// 解压后的字节数
  final int uncompressedBytes;

  const ReceivedLanBackup({
    required this.descriptor,
    required this.file,
    this.uncompressedBytes = 0,
  });
}
