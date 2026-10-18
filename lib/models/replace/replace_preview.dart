/// 替换规则预览 - 对应原项目 ui/replace/edit/ReplacePreview.kt
///
/// 在编辑页用一段样例文本试跑规则，展示「替换前 / 替换后」，
/// 帮助用户在保存前确认正则与替换串是否符合预期。
///
/// 与自动替换的联动：
/// - 规则未启用时仍可预览（仅演示效果），由调用方提示"未启用"；
/// - 作用范围（标题/正文）不影响预览本身，但会作为"起效"信息展示。
library;

import 'dart:async';

import '../../data/entities/replace_rule.dart';
import '../../utils/java_regex.dart';

/// 样例文本最大长度（对应上游 ReplacePreview.MIN/MAX_SAMPLE_LENGTH 的量级）
const int maxPreviewSampleLength = 2000;

/// 预览失败原因
enum ReplacePreviewError {
  /// 正则语法错误
  invalidRegex,

  /// 匹配耗时超过规则超时
  timeout,
}

/// 预览异常
class ReplacePreviewException implements Exception {
  final ReplacePreviewError reason;

  const ReplacePreviewException(this.reason);

  @override
  String toString() => 'ReplacePreviewException($reason)';
}

/// 替换预览器
class ReplacePreview {
  const ReplacePreview._();

  /// 规范化样例文本：去首尾空白并限制长度
  static String normalizeSample(String sample) {
    final trimmed = sample.trim();
    if (trimmed.length <= maxPreviewSampleLength) return trimmed;
    return trimmed.substring(0, maxPreviewSampleLength);
  }

  /// 规则是否会对标题生效（对应"起效规则"判断）
  static bool appliesToTitle(ReplaceRule rule) => rule.scopeTitle;

  /// 规则是否会对正文生效（对应"起效规则"判断）
  static bool appliesToContent(ReplaceRule rule) => rule.scopeContent;

  /// 生效范围文案键（供 UI 直接取 i18n）
  static List<String> scopeLabels(ReplaceRule rule) {
    final labels = <String>[];
    if (rule.scopeTitle) labels.add('replace_scope_title');
    if (rule.scopeContent) labels.add('replace_scope_content');
    if (labels.isEmpty) labels.add('replace_scope_none');
    return labels;
  }

  /// 应用规则到样例文本
  ///
  /// 非正则：按普通字符串替换；
  /// 正则：按 [JavaRegex] 编译（兼容 Java 内联标志），替换串支持
  /// `$1`/`\1`/`${name}` 形式的捕获组引用。
  static Future<String> apply(ReplaceRule rule, String sample) async {
    final text = normalizeSample(sample);
    if (text.isEmpty || rule.pattern.isEmpty) return text;

    if (!rule.isRegex) {
      return text.replaceAll(rule.pattern, _normalizePlainReplacement(rule.replacement));
    }

    final regex = _compile(rule.pattern);
    final timeout = Duration(
      milliseconds: rule.timeoutMillisecond <= 0 ? 3000 : rule.timeoutMillisecond,
    );
    try {
      return await Future<String>(() {
        final buffer = StringBuffer();
        var last = 0;
        for (final match in regex.allMatches(text)) {
          buffer.write(text.substring(last, match.start));
          buffer.write(_interpolate(rule.replacement, match));
          last = match.end;
        }
        buffer.write(text.substring(last));
        return buffer.toString();
      }).timeout(timeout);
    } on TimeoutException {
      throw const ReplacePreviewException(ReplacePreviewError.timeout);
    }
  }

  /// 编译正则（失败抛 invalidRegex）
  static RegExp _compile(String pattern) {
    try {
      return JavaRegex.compile(pattern);
    } catch (_) {
      throw const ReplacePreviewException(ReplacePreviewError.invalidRegex);
    }
  }

  /// 普通替换串：把 `\n`/`\t` 等转义还原（与自动替换保持一致）
  static String _normalizePlainReplacement(String replacement) {
    return replacement
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\t', '\t');
  }

  /// 正则替换串插值：`$1` / `\1` / `${name}`
  static String _interpolate(String replacement, RegExpMatch match) {
    if (replacement.isEmpty || !replacement.contains(RegExp(r'[$\\]'))) {
      return replacement;
    }
    var result = replacement;
    // ${name}
    result = result.replaceAllMapped(RegExp(r'\$\{(\w+)\}'), (m) {
      final name = m.group(1)!;
      try {
        return match.namedGroup(name) ?? '';
      } catch (_) {
        return '';
      }
    });
    // $1 / \1
    result = result.replaceAllMapped(RegExp(r'(?:\$|\\)(\d{1,2})'), (m) {
      final index = int.tryParse(m.group(1)!) ?? 0;
      if (index < 0 || index > match.groupCount) return '';
      return match.group(index) ?? '';
    });
    // 其余转义（\n 等）
    result = result.replaceAll(r'\n', '\n').replaceAll(r'\t', '\t');
    // 处理 $$ → $
    result = result.replaceAll(r'$$', r'$');
    return result;
  }
}
