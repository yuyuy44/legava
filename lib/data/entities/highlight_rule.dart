/// 高亮规则实体
///
/// 对应原项目: data/entities/HighlightRule.kt
///
/// 这是**数据层**，只管字段、校验与样式 JSON 的序列化，不涉及绘制。
/// JSON 手写而非用 json_serializable：本项目曾因 build_runner 的清理行为
/// 误删大量生成文件，能不跑生成器就不跑。
library;

import 'dart:convert';
import 'dart:math';

import 'package:legava/helpers/highlight/highlight_rule_matcher.dart'; // HighlightMatchRule
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle

/// 高亮规则
class HighlightRule {
  HighlightRule({
    this.id = 0,
    String? uuid,
    this.name = '',
    this.pattern = '',
    this.isRegex = false,
    this.scope,
    this.isEnabled = true,
    this.style = '',
    this.order = defaultOrder,
    this.timeoutMillisecond = defaultTimeoutMilliseconds,
    this.group,
    this.applyToTitle = false,
    this.applyToBody = true,
  }) : uuid = uuid ?? _randomUuid();

  /// 默认排序值（对应原项目 Int.MIN_VALUE：未显式排序的排在最后）
  static const int defaultOrder = -2147483648;

  /// 默认正则超时（毫秒）
  static const int defaultTimeoutMilliseconds = 3000;

  static const int _minTimeoutMillisecond = 1;

  int id;
  String uuid;
  String name;
  String pattern;
  bool isRegex;

  /// 作用范围（书名 / 书源），为空表示全部
  String? scope;

  bool isEnabled;

  /// 样式 JSON 字符串
  String style;

  int order;
  int timeoutMillisecond;
  String? group;
  bool applyToTitle;
  bool applyToBody;

  /// 样式解析结果缓存：键为 [style] 原文，避免每次绘制都解析一遍 JSON
  HighlightStyle? _styleCacheValue;
  String? _styleCacheKey;

  /// 解析后的样式对象（对应原项目 styleObj）
  HighlightStyle styleObj() {
    if (_styleCacheKey == style && _styleCacheValue != null) {
      return _styleCacheValue!;
    }
    final parsed = _parseStyle(style).normalized();
    _styleCacheKey = style;
    _styleCacheValue = parsed;
    return parsed;
  }

  /// 写入样式（对应原项目 applyStyle）：先收敛再序列化，并同步缓存
  void applyStyle(HighlightStyle value) {
    final normalized = value.normalized();
    style = _encodeStyle(normalized);
    _styleCacheKey = style;
    _styleCacheValue = normalized;
  }

  /// 展示名：没有名字时退回用 pattern（对应原项目 getDisplayName）
  String get displayName => name.trim().isEmpty ? pattern : name;

  /// 规则是否可用（对应原项目 isValid）
  ///
  /// 正则规则要能编译通过。Dart 的 [RegExp] 在语法错误时抛 [FormatException]。
  bool isValid() {
    if (pattern.isEmpty) return false;
    if (!isRegex) return true;
    try {
      RegExp(pattern);
      return true;
    } on FormatException {
      return false;
    }
  }

  /// 转成匹配器需要的规则（对应上游把实体映射为 HighlightRuleMatcher.Rule）
  HighlightMatchRule toMatchRule() => HighlightMatchRule(
        id: id,
        pattern: pattern,
        isRegex: isRegex,
        style: styleObj(),
        timeoutMs: timeoutMillisecond < _minTimeoutMillisecond
            ? _minTimeoutMillisecond
            : timeoutMillisecond,
        applyToTitle: applyToTitle,
        applyToBody: applyToBody,
      );

  /// 恢复导入时的字段兜底（对应原项目 normalizeForRestore）
  ///
  /// 导入的 JSON 可能来自旧版本或被手改过，字段可能是 null 或非法值。
  /// 这里统一修正，保证后续绘制与匹配不会拿到脏数据。
  HighlightRule normalizeForRestore() {
    if (!highlightRuleUuidPattern.hasMatch(uuid)) {
      uuid = _randomUuid();
    }
    name = name;
    pattern = pattern;
    final g = group?.trim();
    group = (g == null || g.isEmpty) ? null : g;
    if (style.trim().isEmpty) {
      applyStyle(const HighlightStyle());
    }
    if (timeoutMillisecond <= 0) {
      timeoutMillisecond = defaultTimeoutMilliseconds;
    }
    return this;
  }

  HighlightRule copyWith({
    int? id,
    String? uuid,
    String? name,
    String? pattern,
    bool? isRegex,
    String? scope,
    bool? isEnabled,
    String? style,
    int? order,
    int? timeoutMillisecond,
    String? group,
    bool? applyToTitle,
    bool? applyToBody,
  }) =>
      HighlightRule(
        id: id ?? this.id,
        uuid: uuid ?? this.uuid,
        name: name ?? this.name,
        pattern: pattern ?? this.pattern,
        isRegex: isRegex ?? this.isRegex,
        scope: scope ?? this.scope,
        isEnabled: isEnabled ?? this.isEnabled,
        style: style ?? this.style,
        order: order ?? this.order,
        timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
        group: group ?? this.group,
        applyToTitle: applyToTitle ?? this.applyToTitle,
        applyToBody: applyToBody ?? this.applyToBody,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'uuid': uuid,
        'name': name,
        'pattern': pattern,
        'isRegex': isRegex,
        if (scope != null) 'scope': scope,
        'isEnabled': isEnabled,
        'style': style,
        'order': order,
        'timeoutMillisecond': timeoutMillisecond,
        if (group != null) 'group': group,
        'applyToTitle': applyToTitle,
        'applyToBody': applyToBody,
      };

  factory HighlightRule.fromJson(Map<String, dynamic> json) => HighlightRule(
        id: json['id'] as int? ?? 0,
        uuid: json['uuid'] as String?,
        name: json['name'] as String? ?? '',
        pattern: json['pattern'] as String? ?? '',
        isRegex: json['isRegex'] as bool? ?? false,
        scope: json['scope'] as String?,
        isEnabled: json['isEnabled'] as bool? ?? true,
        style: json['style'] as String? ?? '',
        order: json['order'] as int? ?? defaultOrder,
        timeoutMillisecond: json['timeoutMillisecond'] as int? ??
            defaultTimeoutMilliseconds,
        group: json['group'] as String?,
        applyToTitle: json['applyToTitle'] as bool? ?? false,
        applyToBody: json['applyToBody'] as bool? ?? true,
      );

  @override
  bool operator ==(Object other) => other is HighlightRule && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'HighlightRule($id, $displayName)';
}

/// 规则导入导出的文件包装（对应原项目 HighlightRuleFile）
class HighlightRuleFile {
  const HighlightRuleFile({this.type = HighlightRuleFile.typeValue, this.rules});

  /// 文件类型标识
  static const String typeValue = 'highlightRule';

  final String? type;
  final List<HighlightRule?>? rules;

  Map<String, dynamic> toJson() => {
        'type': type,
        'rules': rules?.map((e) => e?.toJson()).toList(),
      };

  factory HighlightRuleFile.fromJson(Map<String, dynamic> json) {
    final raw = json['rules'];
    return HighlightRuleFile(
      type: json['type'] as String? ?? typeValue,
      rules: raw is List
          ? raw
              .map((e) => e == null
                  ? null
                  : HighlightRule.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList()
          : null,
    );
  }
}

/// UUID 格式校验（导入时用：非法 uuid 无法参与「同规则覆盖」的判定）
final RegExp highlightRuleUuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

final Random _secureRandom = Random.secure();

String _hex(int length) => List.generate(
      length,
      (_) => _secureRandom.nextInt(16).toRadixString(16),
    ).join();

/// 生成 UUIDv4 形态的字符串
///
/// 项目没有引入 uuid 依赖，手写即可满足「唯一标识」的需求。
String _randomUuid() =>
    '${_hex(8)}-${_hex(4)}-4${_hex(3)}-${_hex(4)}-${_hex(12)}';

/// 解析样式 JSON：非法或为空时退回默认样式，不抛异常
///
/// 样式来自用户手改的导入文件或旧版本备份，坏数据不该让整条规则失效。
HighlightStyle _parseStyle(String source) {
  if (source.trim().isEmpty) return const HighlightStyle();
  try {
    final decoded = jsonDecode(source);
    if (decoded is Map<String, dynamic>) {
      return HighlightStyle.fromJson(decoded);
    }
    return const HighlightStyle();
  } catch (_) {
    return const HighlightStyle();
  }
}

String _encodeStyle(HighlightStyle style) => jsonEncode(style.toJson());
