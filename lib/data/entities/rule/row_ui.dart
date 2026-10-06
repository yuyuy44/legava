/// 行UI配置
/// 
/// 对应原项目: data/entities/rule/RowUi.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'flex_child_style.dart';

part 'row_ui.g.dart';

/// 行UI配置
@JsonSerializable()
class RowUi {
  /// 名称
  @JsonKey(defaultValue: '')
  final String name;
  
  /// 类型
  @JsonKey(defaultValue: 'text')
  final String type;
  
  /// 动作
  final String? action;

  /// 选项字符序列（原项目 PasswordState 等用它做候选/可选值，
  /// RowUiType.select 的下拉项也取自这里，见 RowUi.kt:209）
  final List<String?>? chars;

  /// 默认值（JSON key 为 default，Dart 关键字故改名）
  @JsonKey(name: 'default')
  final String? defaultValue;

  /// 显示名。可为一段 JS——求值结果作为该行的标题
  /// （原项目 SourceLoginDialog.kt:324-341）
  final String? viewName;

  /// 键名，标题取不到时的兜底文案
  final String? key;

  /// 输入提示
  final String? hint;

  /// 固定取值，非空时不再读 loginInfo
  final String? value;

  /// 下拉候选（与 chars 并存，部分书源用这个）
  final List<String>? options;

  /// 倒计时秒数（验证码类按钮）
  final int? countdown;
  
  /// 样式
  final FlexChildStyle? style;
  
  const RowUi({
    this.name = '',
    this.type = 'text',
    this.action,
    this.chars,
    this.defaultValue,
    this.viewName,
    this.key,
    this.hint,
    this.value,
    this.options,
    this.countdown,
    this.style,
  });
  
  factory RowUi.fromJson(Map<String, dynamic> json) =>
      _$RowUiFromJson(json);
  
  Map<String, dynamic> toJson() => _$RowUiToJson(this);
  
  /// 获取样式（如果为空则返回默认样式）
  FlexChildStyle getStyle() {
    return style ?? FlexChildStyle.defaultStyle;
  }

  /// viewName 是否为单引号包裹的字面量
  ///
  /// 是则返回去引号后的文本；否则返回 null，表示需按 JS 求值。
  /// 对应原项目 SourceLoginDialog.kt Line 326 的判定：
  /// `viewName.length in 3..19 && viewName.first() == '\'' && viewName.last() == '\''`
  static String? literalViewName(String? viewName) {
    if (viewName == null || viewName.isEmpty) return null;
    if (viewName.length >= 3 &&
        viewName.length <= 19 &&
        viewName.startsWith("'") &&
        viewName.endsWith("'")) {
      return viewName.substring(1, viewName.length - 1);
    }
    return null;
  }

  /// 该行的显示标题优先级：value > viewName > key（原项目 Line 192）
  String get displayName => value ?? viewName ?? key ?? name;

  /// 下拉/候选值来源：chars 优先，其次 options（原项目 Line 209）
  List<String> get selectOptions {
    final fromChars = chars?.whereType<String>().toList();
    if (fromChars != null && fromChars.isNotEmpty) return fromChars;
    return options ?? const [];
  }

  /// 初始值优先级：loginInfo > value > default（原项目 Line 181）
  String resolveValue(Map<String, String>? loginInfo) {
    return loginInfo?[name] ?? value ?? defaultValue ?? '';
  }
  
  RowUi copyWith({
    String? name,
    String? type,
    String? action,
    List<String?>? chars,
    String? defaultValue,
    String? viewName,
    String? key,
    String? hint,
    String? value,
    List<String>? options,
    int? countdown,
    FlexChildStyle? style,
  }) {
    return RowUi(
      name: name ?? this.name,
      type: type ?? this.type,
      action: action ?? this.action,
      chars: chars ?? this.chars,
      defaultValue: defaultValue ?? this.defaultValue,
      viewName: viewName ?? this.viewName,
      key: key ?? this.key,
      hint: hint ?? this.hint,
      value: value ?? this.value,
      options: options ?? this.options,
      countdown: countdown ?? this.countdown,
      style: style ?? this.style,
    );
  }
  
  @override
  String toString() {
    return 'RowUi(name: $name, type: $type, action: $action)';
  }
}

/// UI类型常量
class RowUiType {
  static const String text = 'text';
  static const String password = 'password';
  static const String button = 'button';
  static const String label = 'label';
  static const String toggle = 'toggle';
  static const String select = 'select';
}
