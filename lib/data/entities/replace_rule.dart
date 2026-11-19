import 'package:json_annotation/json_annotation.dart';
import '../../constants/app_log.dart';
import '../../constants/app_pattern.dart'; // AppPattern.splitGroupRegex
import '../../utils/java_hash_set.dart'; // javaHashSetOrder
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex
import '../../exceptions/no_stack_trace_exception.dart';
import '../../utils/app_i18n.dart';
import '../../utils/java_regex.dart';
import '../../utils/json_utils.dart';

part 'replace_rule.g.dart';

/// 替换规则实体类 - 对应原 Android 项目的 ReplaceRule.kt
@JsonSerializable()
class ReplaceRule {
  // ID（主键，自增）
  @JsonKey(name: 'id', defaultValue: 0)
  int id;

  // 名称
  @JsonKey(name: 'name', defaultValue: '')
  String name;

  // 分组
  @JsonKey(name: 'group')
  String? group;

  // 替换内容（正则表达式或普通文本）
  @JsonKey(name: 'pattern', defaultValue: '')
  String pattern;

  // 替换为
  @JsonKey(name: 'replacement', defaultValue: '')
  String replacement;

  // 作用范围
  @JsonKey(name: 'scope')
  String? scope;

  // 作用于标题
  @JsonKey(name: 'scope_title', defaultValue: false)
  bool scopeTitle;

  // 作用于正文
  @JsonKey(name: 'scope_content', defaultValue: true)
  bool scopeContent;

  /// 作用域：书源
  ///
  /// 对应原项目 `ReplaceRule.scopeSource`（默认 false）。
  /// 导入书源时只有它为 true 的规则才会被用于替换书源 JSON。
  @JsonKey(name: 'scope_source', defaultValue: false)
  bool scopeSource;

  // 排除范围
  @JsonKey(name: 'exclude_scope')
  String? excludeScope;

  // 是否启用
  @JsonKey(name: 'is_enabled', defaultValue: true)
  bool isEnabled;

  // 是否正则
  @JsonKey(name: 'is_regex', defaultValue: true)
  bool isRegex;

  // 超时时间（毫秒）
  @JsonKey(name: 'timeout_millisecond', defaultValue: 3000)
  int timeoutMillisecond;

  // 排序
  @JsonKey(name: 'order', defaultValue: -2147483648)
  int order;

  /// 编辑器示例文本（对应上游 ReplaceRule.previewText，@Ignore 不入库）
  /// 只在备份/导入/编辑时随 JSON 携带，实际存本地 replace_preview 偏好。
  @JsonKey(name: 'previewText', includeIfNull: false)
  String? previewText;

  ReplaceRule({
    int? id,
    this.name = '',
    this.group,
    this.pattern = '',
    this.replacement = '',
    this.scope,
    this.scopeTitle = false,
    this.scopeContent = true,
    this.scopeSource = false,
    this.excludeScope,
    this.isEnabled = true,
    this.isRegex = true,
    this.timeoutMillisecond = 3000,
    this.order = -2147483648,
    this.previewText,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch;

  factory ReplaceRule.fromJson(Map<String, dynamic> json) =>
      _$ReplaceRuleFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$ReplaceRuleToJson(this);

  /// 获取显示名称（包含分组）
  String getDisplayNameGroup() {
    if (group == null || group!.isEmpty) {
      return name;
    }
    return '$name ($group)';
  }

  /// 加入分组（对应原项目 `ReplaceRule.addGroup`）
  ///
  /// 与原项目一致：先把已有分组 `toHashSet()` 再 `addAll` 新分组——
  /// HashSet 的初始容量取决于**第一个**列表的长度，所以不能把两个列表
  /// 拼起来一次性建集（顺序会不同，见 [javaHashSetOrder]）。
  void addGroup(String groups) {
    final current = group;
    if (current != null) {
      final parts = current.splitNotBlankByRegex(AppPattern.splitGroupRegex);
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      set.addAll(groups.splitNotBlankByRegex(AppPattern.splitGroupRegex));
      group = set.toList().join(',');
    }
    if (group == null || group!.isEmpty) {
      group = groups;
    }
  }

  /// 移除分组（对应原项目 `ReplaceRule.removeGroup`）
  ///
  /// 原项目没有判空分支：`removeAll` 后一律 join，全移除时得到空串。
  void removeGroup(String groups) {
    final current = group;
    if (current != null) {
      final remaining = javaHashSetOrder(
        current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
      );
      final removeGroups = groups
          .splitNotBlankByRegex(AppPattern.splitGroupRegex)
          .toSet();
      group = remaining.where((g) => !removeGroups.contains(g)).join(',');
    }
  }

  /// 验证规则是否有效
  ///
  /// 对应原项目 ReplaceRule.isValid() L88-106
  bool isValid() {
    if (pattern.isEmpty) {
      return false;
    }

    // 如果是正则表达式，需要验证语法
    if (isRegex) {
      try {
        // 原项目是 Pattern.compile(pattern)，支持 Java 内联标志（(?i) 等）
        JavaRegex.compile(pattern);
      } catch (e) {
        // 对应原项目 L97: AppLog.put("正则语法错误或不支持：${ex.localizedMessage}", ex)
        AppLog().put('正则语法错误或不支持：$e', error: e);
        return false;
      }

      // 检查是否有未转义的末尾 |
      // 对应原项目 L100-102: pattern.endsWith('|') && !pattern.endsWith("\\|")
      if (pattern.endsWith('|') && !pattern.endsWith('\\|')) {
        return false;
      }
    }

    return true;
  }

  /// 获取有效的超时时间
  int getValidTimeoutMillisecond() {
    if (timeoutMillisecond <= 0) {
      return 3000;
    }
    return timeoutMillisecond;
  }

  // ==================== 懒加载字段和方法（对应原项目 ReplaceRule.kt）====================

  /// 正则表达式对象（懒加载，对应原项目 regex）
  RegExp? _regex;

  /// 缓存 [ _regex] 对应的原始 pattern
  ///
  /// 不能拿 `_regex.pattern` 反查：JavaRegex 会剥掉开头的内联标志
  ///（`(?i)abc` 编译出来的 `.pattern` 是 `abc`），那样每次都会重新编译
  String? _regexSource;

  /// 获取正则表达式对象（懒加载）
  RegExp get regex {
    if (_regex == null || _regexSource != pattern) {
      // 原项目是 pattern.toRegex()（底层同为 java.util.regex.Pattern），
      // 同样需要支持 Java 内联标志
      _regex = JavaRegex.compile(pattern);
      _regexSource = pattern;
    }
    return _regex!;
  }

  /// 检查规则是否有效，无效则抛出异常（对应原项目 checkValid L108-113）
  ///
  /// 对应原项目: @Throws(NoStackTraceException::class) fun checkValid()
  /// 原项目: throw NoStackTraceException(appCtx.getString(R.string.replace_rule_invalid))
  void checkValid() {
    if (!isValid()) {
      throw NoStackTraceException(AppI18n.t('replace_rule_invalid'));
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReplaceRule && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  ReplaceRule copyWith({
    int? id,
    String? name,
    String? group,
    String? pattern,
    String? replacement,
    String? scope,
    bool? scopeTitle,
    bool? scopeContent,
    bool? scopeSource,
    String? excludeScope,
    bool? isEnabled,
    bool? isRegex,
    int? timeoutMillisecond,
    int? order,
  String? previewText,
  }) {
    return ReplaceRule(
      id: id ?? this.id,
      name: name ?? this.name,
      group: group ?? this.group,
      pattern: pattern ?? this.pattern,
      replacement: replacement ?? this.replacement,
      scope: scope ?? this.scope,
      scopeTitle: scopeTitle ?? this.scopeTitle,
      scopeContent: scopeContent ?? this.scopeContent,
      scopeSource: scopeSource ?? this.scopeSource,
      excludeScope: excludeScope ?? this.excludeScope,
      isEnabled: isEnabled ?? this.isEnabled,
      isRegex: isRegex ?? this.isRegex,
      timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
      order: order ?? this.order,
    // 排序/改组等 copyWith 不应丢掉编辑示例；清空走 RemoveSample
    previewText: previewText ?? this.previewText,
    );
  }
}
