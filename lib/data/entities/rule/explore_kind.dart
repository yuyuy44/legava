/// 发现分类
///
/// 对应原项目: data/entities/rule/ExploreKind.kt
library;

import 'package:json_annotation/json_annotation.dart';
import 'flex_child_style.dart';

part 'explore_kind.g.dart';

/// 发现分类
@JsonSerializable()
class ExploreKind {
  /// 标题
  @JsonKey(defaultValue: '')
  final String title;

  /// URL
  final String? url;

  /// 类型
  ///
  /// 对应上游 `ExploreKind.Type`：
  /// - `url`（默认）：点开一个新的发现列表
  /// - `button`：执行 [action]（频道切换、刷新等）
  /// - `select`：下拉选择 [chars] 中的一项后执行 [action]
  /// - `toggle`：点击在 [chars] 间循环后执行 [action]
  /// - `text`：弹出输入框，确认后执行 [action]
  final String? type;

  /// 点击（或选中）后执行的 JS（仅非 url 类型有意义）
  final String? action;

  /// 可选值列表（[type] 为 select / toggle 时使用）
  final List<String?>? chars;

  /// 默认值（select / toggle / text 使用）
  ///
  /// `default` 是 Dart 保留字，故字段名用 [defaultChar]，JSON 键仍是 `default`。
  @JsonKey(name: 'default')
  final String? defaultChar;

  /// 动态显示名
  ///
  /// 上游语义：
  /// - 为 null 时显示 [title]
  /// - 形如 `'线路: '` 的**单引号字面量**（长度 3..19）时直接取引号内文本
  /// - 否则当作 JS 表达式求值（如 `'线路: ' + T9_HOST()`）
  final String? viewName;

  /// 样式
  final FlexChildStyle? style;

  const ExploreKind({
    this.title = '',
    this.url,
    this.type,
    this.action,
    this.chars,
    this.defaultChar,
    this.viewName,
    this.style,
  });

  /// 规范化后的类型（小写，缺省视为 url）
  String get normalizedType => (type ?? 'url').toLowerCase();

  /// 是否为按钮项
  bool get isButton => normalizedType == 'button' && action != null;

  /// 是否为下拉选择项
  bool get isSelect => normalizedType == 'select';

  /// 是否为循环切换项
  bool get isToggle => normalizedType == 'toggle';

  /// 是否为输入框项
  bool get isText => normalizedType == 'text';

  /// 是否为交互控件（非跳转类）
  bool get isControl => isButton || isSelect || isToggle || isText;

  /// 去掉 null 后的可选值
  List<String> get charList =>
      (chars ?? const <String?>[]).whereType<String>().toList();

  /// [viewName] 若是可直接展示的单引号字面量，返回引号内文本
  ///
  /// 长度上限 19 与上游一致：用来区分 `'线路: '` 这种字面量
  /// 和 `'线路: ' + host()` 这种真表达式。
  String? get literalViewName {
    final v = viewName;
    if (v == null) return null;
    if (v.length >= 3 && v.length <= 19 && v.startsWith("'") && v.endsWith("'")) {
      return v.substring(1, v.length - 1);
    }
    return null;
  }

  factory ExploreKind.fromJson(Map<String, dynamic> json) =>
      _$ExploreKindFromJson(json);

  Map<String, dynamic> toJson() => _$ExploreKindToJson(this);

  /// 获取样式（如果为空则返回默认样式）
  FlexChildStyle getStyle() {
    return style ?? FlexChildStyle.defaultStyle;
  }

  ExploreKind copyWith({
    String? title,
    String? url,
    String? type,
    String? action,
    List<String?>? chars,
    String? defaultChar,
    String? viewName,
    FlexChildStyle? style,
  }) {
    return ExploreKind(
      title: title ?? this.title,
      url: url ?? this.url,
      type: type ?? this.type,
      action: action ?? this.action,
      chars: chars ?? this.chars,
      defaultChar: defaultChar ?? this.defaultChar,
      viewName: viewName ?? this.viewName,
      style: style ?? this.style,
    );
  }

  @override
  String toString() {
    return 'ExploreKind(title: $title, url: $url, type: $type)';
  }
}
