import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_extensions.dart';
import '../../utils/json_utils.dart';

part 'server.g.dart';

/// 服务器配置实体类 - 对应原 Android 项目的 Server.kt
///
/// 用于管理WebDAV等服务器配置
@JsonSerializable()
class Server {
  // 主键ID（时间戳）
  @JsonKey(name: 'id')
  int id;

  // 服务器名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // 类型（0: WebDAV）
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 配置（JSON字符串）
  @JsonKey(name: 'config')
  String? config;

  // 排序号
  @JsonKey(name: 'sort_number', defaultValue: 0)
  int sortNumber;

  Server({
    int? id,
    this.name = '',
    this.type = 0,
    this.config,
    this.sortNumber = 0,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch;

  factory Server.fromJson(Map<String, dynamic> json) => _$ServerFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$ServerToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Server && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  /// 获取WebDAV配置
  WebDavConfig? getWebDavConfig() {
    if (type != 0 || config == null) return null;

    try {
      final jsonMap = WebDavConfig.parseJson(config!);
      return jsonMap != null ? WebDavConfig.fromJson(jsonMap) : null;
    } catch (e) {
      return null;
    }
  }

  /// 获取配置的 JSON 对象（对应原项目 getConfigJsonObject Line 40-44）
  ///
  /// 将 config 字段（JSON 字符串）解析为 Map。
  /// 原项目返回 JSONObject，Flutter 端返回 `Map<String, dynamic>?`。
  ///
  /// 返回: 解析后的 Map，如果 config 为 null 或解析失败则返回 null
  Map<String, dynamic>? getConfigJsonObject() {
    final json = config;
    if (json == null) return null;
    return JsonExtensions.parseJson(json);
  }

  /// 复制并修改
  Server copyWith({
    int? id,
    String? name,
    int? type,
    String? config,
    int? sortNumber,
  }) {
    return Server(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      config: config ?? this.config,
      sortNumber: sortNumber ?? this.sortNumber,
    );
  }
}

/// WebDAV配置
@JsonSerializable()
class WebDavConfig {
  // 服务器URL
  @JsonKey(name: 'url', defaultValue: '')
  String url;

  // 用户名
  @JsonKey(name: 'username', defaultValue: '')
  String username;

  // 密码
  @JsonKey(name: 'password', defaultValue: '')
  String password;

  WebDavConfig({this.url = '', this.username = '', this.password = ''});

  factory WebDavConfig.fromJson(Map<String, dynamic> json) =>
      _$WebDavConfigFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$WebDavConfigToJson(this);

  static Map<String, dynamic>? parseJson(String jsonString) {
    try {
      final result = JsonExtensions.parseJson(jsonString);
      if (result is Map<String, dynamic>) {
        return result;
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
