import 'dart:convert';

import '../../data/app_database.dart'; // appDb
import '../../data/entities/server.dart';
import 'web_dav_exception.dart';

/// WebDAV授权类
///
/// 对应原项目: lib/webdav/Authorization.kt
///
/// 用于管理WebDAV服务器的认证信息
class Authorization {
  /// 用户名
  final String username;

  /// 密码
  final String password;

  /// 字符编码（默认ISO-8859-1，符合WebDAV标准）
  final Encoding charset;

  /// 授权头名称
  final String name = 'Authorization';

  /// Basic Auth数据
  late final String data;

  /// 构造函数
  Authorization({
    required this.username,
    required this.password,
    this.charset = latin1, // ISO-8859-1
  }) {
    // 生成Basic Auth字符串
    final credentials = '$username:$password';
    final encoded = base64Encode(charset.encode(credentials));
    data = 'Basic $encoded';
  }

  /// 从服务器ID构造（对应原项目 Authorization.kt L25-28）
  ///
  /// [serverId] 服务器ID
  factory Authorization.fromServerId(int serverId) {
    // 注意：由于这是同步 factory，无法直接使用 await
    // 调用者需要先异步获取 WebDavConfig，然后使用另一个构造函数
    throw const WebDavException('请使用 Authorization.fromConfig() 异步方法');
  }

  /// 从服务器ID异步构造（Flutter 优化版本）
  ///
  /// [serverId] 服务器ID
  static Future<Authorization> fromConfig(int serverId) async {
    // 从数据库获取服务器配置（对应原项目 appDb.serverDao.get(serverID)）
    final server = await appDb.serverDao.get(serverId);

    if (server == null) {
      throw const WebDavException('Unexpected WebDav Authorization - 服务器不存在');
    }

    // 获取 WebDavConfig（对应原项目 getWebDavConfig()）
    final webDavConfig = server.getWebDavConfig();

    if (webDavConfig == null) {
      throw const WebDavException('Unexpected WebDav Authorization - WebDav配置为空');
    }

    // 创建 Authorization（对应原项目 constructor(webDavConfig: WebDavConfig)）
    return Authorization(
      username: webDavConfig.username,
      password: webDavConfig.password,
    );
  }

  /// 从 WebDavConfig 构造（对应原项目 Authorization.kt L30）
  ///
  /// [webDavConfig] WebDAV 配置对象
  factory Authorization.fromWebDavConfig(WebDavConfig webDavConfig) {
    return Authorization(
      username: webDavConfig.username,
      password: webDavConfig.password,
    );
  }

  @override
  String toString() => '$username:$password';
}
