import 'package:drift/drift.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:legado_flutter/data/app_database_schema.dart' as drift;

part 'cache.g.dart';

/// 缓存实体类 - 对应原 Android 项目的 Cache.kt
@JsonSerializable()
class Cache {
  // 键（主键）
  @JsonKey(name: 'key', defaultValue: '')
  String key;

  // 值
  @JsonKey(name: 'value')
  String? value;

  // 过期时间（时间戳，0表示永不过期）
  @JsonKey(name: 'deadline', defaultValue: 0)
  int deadline;

  Cache({
    this.key = '',
    this.value,
    this.deadline = 0,
  });

  factory Cache.fromJson(Map<String, dynamic> json) =>
      _$CacheFromJson(json);
  
  Map<String, dynamic> toJson() => _$CacheToJson(this);

  /// 检查是否已过期
  bool isExpired() {
    if (deadline == 0) return false;
    return DateTime.now().millisecondsSinceEpoch > deadline;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Cache && other.key == key;
  }

  @override
  int get hashCode => key.hashCode;

  Cache copyWith({
    String? key,
    String? value,
    int? deadline,
  }) {
    return Cache(
      key: key ?? this.key,
      value: value ?? this.value,
      deadline: deadline ?? this.deadline,
    );
  }

  /// 将 Cache 实体转换为 Drift CachesCompanion
  ///
  /// 用于插入数据库时使用
  drift.CachesCompanion toCompanion() {
    return drift.CachesCompanion(
      key: Value(key),
      value: Value(value),
      deadline: Value(deadline),
    );
  }
}
