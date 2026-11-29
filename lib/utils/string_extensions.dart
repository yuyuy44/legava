/// 字符串扩展方法
///
/// 对应原项目: io.legado.app.utils.StringExtensions.kt
///
/// 提供字符串判断、转换、分割等扩展功能
library;

import 'package:lpinyin/lpinyin.dart';

import 'url_encoder.dart';

/// 字符串扩展
extension StringExtensions on String? {
  /// 安全trim，如果为null或空白则返回null
  String? safeTrim() {
    if (this == null || this!.trim().isEmpty) {
      return null;
    }
    return this!.trim();
  }

  /// 是否为content://协议
  bool isContentScheme() {
    return this?.startsWith('content://') ?? false;
  }

  /// 是否为URI（file://或content://）
  bool isUri() {
    if (this == null) return false;
    return this!.toLowerCase().startsWith('file://') || isContentScheme();
  }

  /// 是否为绝对URL（http://或https://）
  bool isAbsUrl() {
    if (this == null) return false;
    final lower = this!.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  /// 是否为Data URL
  ///
  /// 对应原项目 StringExtensions.kt Line 41-44 + AppPattern.kt Line 15:
  /// `dataUriRegex = Regex("^data:.*?;base64,(.*)")`，用 `matches()` 全串匹配。
  ///
  /// 注意是 `.*?` 而不是 `[^;]+`：`data:;base64,x` 与
  /// `data:text/plain;charset=utf-8;base64,x` 在原项目都算 data URL。
  bool isDataUrl() {
    if (this == null) return false;
    return RegExp(r'^data:.*?;base64,').hasMatch(this!);
  }

  /// 是否为JSON（对象或数组）
  bool isJson() {
    if (this == null) return false;
    final str = this!.trim();
    return (str.startsWith('{') && str.endsWith('}')) ||
        (str.startsWith('[') && str.endsWith(']'));
  }

  /// 是否为JSON对象
  bool isJsonObject() {
    if (this == null) return false;
    final str = this!.trim();
    return str.startsWith('{') && str.endsWith('}');
  }

  /// 是否为JSON数组
  bool isJsonArray() {
    if (this == null) return false;
    final str = this!.trim();
    return str.startsWith('[') && str.endsWith(']');
  }

  /// 是否为XML
  bool isXml() {
    if (this == null) return false;
    final str = this!.trim();
    return str.startsWith('<') && str.endsWith('>');
  }

  /// 是否为true值
  ///
  /// [nullIsTrue] null时是否视为true
  bool isTrue({bool nullIsTrue = false}) {
    if (this == null || this!.isEmpty || this == 'null') {
      return nullIsTrue;
    }
    final trimmed = this!.trim().toLowerCase();
    return !RegExp(r'^(false|no|not|0)$').hasMatch(trimmed);
  }

  /// 是否为十六进制字符串
  bool isHex() {
    if (this == null || this!.isEmpty) return false;
    return RegExp(r'^[0-9a-fA-F]+$').hasMatch(this!);
  }

  /// 是否为Base64字符串
  bool isBase64() {
    if (this == null || this!.isEmpty) return false;
    final base64Pattern = RegExp(
      r'^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$',
    );
    return base64Pattern.hasMatch(this!);
  }

  /// 分割并过滤空白字符串
  ///
  /// 对应原项目 `StringExtensions.kt:87`：
  /// `this.split(*delimiter, limit = limit).map { it.trim() }.filterNot { it.isBlank() }`
  ///
  /// [delimiter] 分隔符（字面量）
  /// [limit] 限制分割次数，语义见 [splitWithLimit]
  List<String> splitNotBlank(String delimiter, {int limit = 0}) {
    if (this == null) return [];
    return splitWithLimit(
      this!,
      delimiter,
      limit,
    ).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  /// 使用正则分割并过滤空白字符串
  ///
  /// 对应原项目 `StringExtensions.kt:92`：
  /// `this.split(regex, limit).map { it.trim() }.filterNot { it.isBlank() }`
  ///
  /// [pattern] 正则表达式
  /// [limit] 限制分割次数，语义见 [splitWithLimit]
  List<String> splitNotBlankRegex(String pattern, {int limit = 0}) {
    if (this == null) return [];
    return splitWithLimit(
      this!,
      RegExp(pattern),
      limit,
    ).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  /// 使用正则分割并过滤空白字符串（[RegExp] 版本）
  ///
  /// 与 [splitNotBlankRegex] 语义完全相同（同样对应
  /// `StringExtensions.kt:92` 的 `splitNotBlank(regex, limit)`），
  /// 只是直接吃 [RegExp]，供 `AppPattern` 里的 `static final` 正则复用
  /// （`splitNotBlankRegex` 每次调用都要 `RegExp(pattern)` 重新编译）。
  ///
  /// 注意原项目是 `.map { it.trim() }.filterNot { it.isBlank() }`
  /// ——**先 trim 再过滤**，加进结果的是 trim 过的值；
  /// 写成 `.where((s) => s.trim().isNotEmpty)` 会留下未 trim 的原串。
  List<String> splitNotBlankByRegex(RegExp regex, {int limit = 0}) {
    if (this == null) return [];
    return splitWithLimit(
      this!,
      regex,
      limit,
    ).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  }

  /// 中文字符串比较（使用拼音排序，对应原项目 Collator.getInstance(Locale.CHINA).compare）
  /// 使用完整拼音进行比较，比仅用首字母排序更精确
  int cnCompare(String other) {
    if (this == null) return -1;
    // 使用完整拼音进行比较，确保同首字母的汉字也能正确排序
    final pinyin1 = PinyinHelper.getPinyin(this!, separator: '');
    final pinyin2 = PinyinHelper.getPinyin(other, separator: '');
    return pinyin1.toLowerCase().compareTo(pinyin2.toLowerCase());
  }

  /// 字符串所占内存大小（估算）
  int memorySize() {
    if (this == null) return 0;
    return 40 + 2 * this!.length;
  }

  /// 是否包含中文字符
  bool isChinese() {
    if (this == null) return false;
    return RegExp(r'[\u4e00-\u9fa5]').hasMatch(this!);
  }

  /// 转义正则特殊字符
  String escapeRegex() {
    if (this == null) return '';
    return this!.replaceAllMapped(
      RegExp(r'[.*+?^${}()|[\]\\]'),
      (match) => '\\${match.group(0)}',
    );
  }

  /// URL编码（对应原项目 StringExtensions.kt:142）
  ///
  /// 原项目是 hutool 的 `URLEncodeUtil.encodeQuery(this)`，即
  /// `RFC3986.QUERY` 的安全字符集，**不是** `Uri.encodeComponent`：
  /// `Uri.encodeComponent` 会把 `$ & + , ; = : @ / ?` 也编码掉，而原项目保留它们
  /// （例如 `a?b=c&d` 原项目原样输出，`encodeComponent` 输出 `a%3Fb%3Dc%26d`）。
  String encodeURI() {
    if (this == null) return '';
    return UrlEncoder.hutoolEncodeQuery(this!);
  }

  /// 规范化文件名（替换非法字符）
  String normalizeFileName() {
    if (this == null) return '';
    return this!.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  }

  /// 转换为Editable（Flutter中返回自身）
  String toEditable() {
    return this ?? '';
  }

  /// 获取分隔符之前的子串（对应原项目 substringBefore）
  ///
  /// [delimiter] 分隔符
  /// [missingDelimiterValue] 未找到分隔符时的返回值
  String substringBefore(String delimiter, {String? missingDelimiterValue}) {
    if (this == null) return missingDelimiterValue ?? '';
    final index = this!.indexOf(delimiter);
    if (index == -1) {
      return missingDelimiterValue ?? this!;
    }
    return this!.substring(0, index);
  }

  /// 获取分隔符之后的子串（对应原项目 substringAfter）
  ///
  /// [delimiter] 分隔符
  /// [missingDelimiterValue] 未找到分隔符时的返回值
  String substringAfter(String delimiter, {String? missingDelimiterValue}) {
    if (this == null) return missingDelimiterValue ?? '';
    final index = this!.indexOf(delimiter);
    if (index == -1) {
      return missingDelimiterValue ?? '';
    }
    return this!.substring(index + delimiter.length);
  }
}

/// 按 [pattern] 分割字符串，语义对齐 Kotlin/Java 的 `String.split(regex, limit)`
///
/// Dart 原生 `String.split` **没有 limit 参数**，而且**总是保留**尾部空串
/// （等价于这里的 `limit < 0`）；Kotlin/Java 的默认（limit = 0）会**丢弃**
/// 尾部空串。所以把原项目的 `split(x)` 直译成 `s.split(x)` 会多出空串。
///
/// - `limit > 0`：最多切 limit-1 次（最多 limit 段），最后一段保留剩余原文，
///   **不**丢弃尾部空串。`"a=b=c"` limit 2 -> `["a", "b=c"]`。
/// - `limit == 0`：切到底，**丢弃尾部空串**。`"a,b,,"` -> `["a", "b"]`；
///   若切出来全是空串（如 `","`），返回空列表（与 Java 一致）。
/// - `limit < 0`：切到底，保留全部空串。`"a,b,,"` -> `["a", "b", "", ""]`。
///
/// 两个与 Java 一致的边界：**没有任何匹配**时直接返回 `[s]`（Java 的 fastpath，
/// 所以 `"".split(",")` 是 `[""]` 而不是 `[]`）；零宽匹配会被跳过。
///
/// 期望值由本机 JDK 25 实测校准（24 组用例全一致）。
List<String> splitWithLimit(String s, Pattern pattern, int limit) {
  final result = <String>[];
  var start = 0;
  var count = 0;

  for (final m in pattern.allMatches(s)) {
    if (m.start < start) continue; // 跳过重叠/回退的匹配
    if (m.start == m.end) continue; // 零宽匹配：原项目的分隔符均非空，跳过以免死循环
    if (limit > 0 && count >= limit - 1) break;
    result.add(s.substring(start, m.start));
    start = m.end;
    count++;
  }

  // 没有任何匹配：Java 走 fastpath 直接返回原串
  if (count == 0 && start == 0) return <String>[s];

  result.add(s.substring(start));

  if (limit == 0) {
    // 丢弃尾部空串；全空时 Java 返回长度 0 的数组
    var end = result.length;
    while (end > 0 && result[end - 1].isEmpty) {
      end--;
    }
    return result.sublist(0, end);
  }
  return result;
}

/// 精确重命名分组（对应上游 StringExtensions.renameGroupExact）
///
/// - 按 `AppPattern.splitGroupRegex` 拆分并保留插入顺序；
/// - 只有 [oldGroup] 是完整成员时才修改，否则返回 null；
/// - [newGroup] 也可一次包含多个分组；
/// - 原字符串为 null 时不修改。
String? renameGroupExact(
  String? current,
  String oldGroup,
  String? newGroup,
  RegExp splitRegex,
) {
  if (current == null) return null;
  final groups = current.splitNotBlankByRegex(splitRegex).toList();
  if (!groups.remove(oldGroup)) return null;
  if (newGroup != null && newGroup.isNotEmpty) {
    for (final group in newGroup.splitNotBlankByRegex(splitRegex)) {
      if (!groups.contains(group)) groups.add(group);
    }
  }
  return groups.join(',');
}
