/// 字符串扩展方法
///
/// 对应原项目: io.legado.app.utils.StringExtensions.kt
///
/// 提供字符串判断、转换、分割等扩展功能
library;

import 'package:lpinyin/lpinyin.dart';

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
  bool isDataUrl() {
    if (this == null) return false;
    return RegExp(r'^data:[^;]+;base64,').hasMatch(this!);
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
  /// [delimiter] 分隔符
  /// [limit] 限制分割次数
  List<String> splitNotBlank(String delimiter, {int limit = 0}) {
    if (this == null) return [];
    return this!
        .split(delimiter)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// 使用正则分割并过滤空白字符串
  ///
  /// [pattern] 正则表达式
  /// [limit] 限制分割次数
  List<String> splitNotBlankRegex(String pattern, {int limit = 0}) {
    if (this == null) return [];
    final regex = RegExp(pattern);
    return this!
        .split(regex)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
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

  /// URL编码
  String encodeURI() {
    if (this == null) return '';
    return Uri.encodeComponent(this!);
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
