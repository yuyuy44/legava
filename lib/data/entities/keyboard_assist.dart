import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'keyboard_assist.g.dart';

/// 键盘辅助实体类 - 对应原 Android 项目的 KeyboardAssist.kt
/// 
/// 使用复合主键：type + key
@JsonSerializable()
class KeyboardAssist {
  // 类型（0: 搜索, 1: 替换等）- 复合主键1
  @JsonKey(name: 'type', defaultValue: 0)
  int type;

  // 按键 - 复合主键2
  @JsonKey(name: 'key', defaultValue: '')
  String key;

  // 值
  @JsonKey(name: 'value', defaultValue: '')
  String value;

  // 序号
  @JsonKey(name: 'serial_no', defaultValue: 0)
  int serialNo;

  KeyboardAssist({
    this.type = 0,
    this.key = '',
    this.value = '',
    this.serialNo = 0,
  });

  factory KeyboardAssist.fromJson(Map<String, dynamic> json) => _$KeyboardAssistFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$KeyboardAssistToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is KeyboardAssist && 
           other.type == type && 
           other.key == key;
  }

  @override
  int get hashCode => Object.hash(type, key);

  /// 复制并修改
  KeyboardAssist copyWith({
    int? type,
    String? key,
    String? value,
    int? serialNo,
  }) {
    return KeyboardAssist(
      type: type ?? this.type,
      key: key ?? this.key,
      value: value ?? this.value,
      serialNo: serialNo ?? this.serialNo,
    );
  }
}
