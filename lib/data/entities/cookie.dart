import 'package:json_annotation/json_annotation.dart';

part 'cookie.g.dart';

/// Cookie实体类 - 对应原 Android 项目的 Cookie.kt
@JsonSerializable()
class Cookie {
  // URL（主键）
  @JsonKey(name: 'url', defaultValue: '')
  String url;

  // Cookie字符串
  @JsonKey(name: 'cookie', defaultValue: '')
  String cookie;

  Cookie({
    this.url = '',
    this.cookie = '',
  });

  factory Cookie.fromJson(Map<String, dynamic> json) =>
      _$CookieFromJson(json);
  
  Map<String, dynamic> toJson() => _$CookieToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Cookie && other.url == url;
  }

  @override
  int get hashCode => url.hashCode;

  Cookie copyWith({
    String? url,
    String? cookie,
  }) {
    return Cookie(
      url: url ?? this.url,
      cookie: cookie ?? this.cookie,
    );
  }
}
