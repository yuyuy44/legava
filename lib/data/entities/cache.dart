import 'package:drift/drift.dart';
import 'package:legava/data/app_database_schema.dart'
    show CachesCompanion;

/// 缓存实体类 - 对应原 Android 项目的 Cache.kt
class Cache {
  // 键（主键）
  String key;

  // 值
  String? value;

  // 过期时间（时间戳，0表示永不过期）
  int deadline;

  Cache({this.key = '', this.value, this.deadline = 0});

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

  Cache copyWith({String? key, String? value, int? deadline}) {
    return Cache(
      key: key ?? this.key,
      value: value ?? this.value,
      deadline: deadline ?? this.deadline,
    );
  }

  /// 将 Cache 实体转换为 Drift CachesCompanion
  ///
  /// 用于插入数据库时使用
  CachesCompanion toCompanion() {
    return CachesCompanion(
      key: Value(key),
      value: Value(value),
      deadline: Value(deadline),
    );
  }

  /// 序列化（备份写入用）
  ///
  /// 没有这两个方法时 `jsonEncode(List<Cache>)` 会在**运行时**抛
  /// Converting object to an encodable object failed——编译期发现不了。
  Map<String, dynamic> toJson() => {
        'key': key,
        'value': value,
        'deadline': deadline,
      };

  /// 反序列化（备份恢复用）
  factory Cache.fromJson(Map<String, dynamic> json) => Cache(
        key: json['key'] as String? ?? '',
        value: json['value'] as String?,
        deadline: json['deadline'] as int? ?? 0,
      );
}
