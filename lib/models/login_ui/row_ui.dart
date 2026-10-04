import 'dart:convert';

import 'package:legava/constants/app_log.dart'; // AppLog

import 'flex_child_style.dart';

/// 登录 UI 的一行（对应原项目 RowUi.kt）
///
/// 书源用 [BookSource.loginUi] 里的一段 JSON 数组描述登录表单，例如：
/// ```json
/// [{"name":"user","type":"text"},{"name":"pwd","type":"password"}]
/// ```
/// 登录 UI 行类型（对应原项目 RowUi.Type）
///
/// 不命名为 Type：会与 dart:core 的 Type 冲突，且 Dart 不允许类内嵌类。
class RowUiType {
  const RowUiType._();

  static const text = 'text';
  static const password = 'password';
  static const button = 'button';
  static const label = 'label';
  static const toggle = 'toggle';
  static const select = 'select';
}

/// 登录 UI 的一行（对应原项目 RowUi.kt）
class RowUi {
  final String name;
  final String type;
  final String? action;
  final List<String?>? chars;
  final String? defaultValue;
  String? viewName;
  final FlexChildStyle? style;
  final String? key;
  final String? hint;
  final String? value;
  final List<String>? options;
  final int? countdown;

  RowUi({
    this.name = '',
    this.type = RowUiType.text,
    this.action,
    this.chars,
    this.defaultValue,
    this.viewName,
    this.style,
    this.key,
    this.hint,
    this.value,
    this.options,
    this.countdown,
  });

  FlexChildStyle styleOrDefault() => style ?? FlexChildStyle.defaultStyle;

  /// 解析书源的 loginUi JSON（对应原项目 SourceLoginDialog.loginUi Line 258-266）
  ///
  /// 解析失败要留痕并返回 null：书源写错 JSON 时若无日志，表现只是
  /// 「登录表单不出现」，无从定位是书源问题还是代码问题。
  static List<RowUi>? parseLoginUi(String? json) {
    if (json == null || json.trim().isEmpty) return null;
    try {
      final list = jsonDecode(json);
      if (list is! List) {
        AppLog().put('loginUi json parse err: 期望数组，实际 ${list.runtimeType}');
        return null;
      }
      return list
          .map((e) => RowUi.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      AppLog().put('loginUi json parse err: $e');
      return null;
    }
  }

  factory RowUi.fromJson(Map<String, dynamic> json) {
    return RowUi(
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? RowUiType.text,
      action: json['action'] as String?,
      chars: (json['chars'] as List?)
          ?.map((e) => e?.toString())
          .toList(),
      defaultValue: json['default'] as String?,
      viewName: json['viewName'] as String?,
      style: json['style'] is Map
          ? FlexChildStyle.fromJson(json['style'] as Map<String, dynamic>)
          : null,
      key: json['key'] as String?,
      hint: json['hint'] as String?,
      value: json['value'] as String?,
      options: (json['options'] as List?)?.map((e) => e.toString()).toList(),
      countdown: json['countdown'] as int?,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        if (action != null) 'action': action,
        if (chars != null) 'chars': chars,
        if (defaultValue != null) 'default': defaultValue,
        if (viewName != null) 'viewName': viewName,
        if (style != null) 'style': style!.toJson(),
        if (key != null) 'key': key,
        if (hint != null) 'hint': hint,
        if (value != null) 'value': value,
        if (options != null) 'options': options,
        if (countdown != null) 'countdown': countdown,
      };

  /// 与原项目保持一致：只比较 name/type/action/default
  ///
  /// 这几项决定行的身份，用于 reUiView 的增量刷新（判断哪一行需要重建）
  @override
  bool operator ==(Object other) {
    if (other is RowUi) {
      return other.name == name &&
          other.type == type &&
          other.action == action &&
          other.defaultValue == defaultValue;
    }
    return false;
  }

  @override
  int get hashCode => Object.hash(name, type, action, defaultValue);
}
