/// 替换规则预览
///
/// 在编辑页用一段样例文本试跑规则，展示「替换前 / 替换后」，
/// 帮助用户在保存前确认正则与替换串是否符合预期。
library;

import 'dart:async';

import '../../data/entities/replace_rule.dart';
import '../../exceptions/regex_timeout_exception.dart';
import '../../utils/java_regex.dart';
import '../../utils/regex_extensions.dart';

/// 样例文本最大长度（对应ReplacePreview.MIN/MAX_SAMPLE_LENGTH 的量级）
const int maxPreviewSampleLength = 2000;

/// 预览失败原因
enum ReplacePreviewError {
  /// 正则语法错误
  invalidRegex,

  /// 匹配耗时超过规则超时
  timeout,

  /// 替换串引用了预览中不可用的上下文（book/chapter）
  contextUnavailable,

  /// JS 替换串执行出错
  jsEvaluation,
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
      return text.replaceAll(
        rule.pattern,
        _normalizePlainReplacement(rule.replacement),
      );
    }

    final regex = _compile(rule.pattern);
    final timeoutMs = rule.timeoutMillisecond <= 0
        ? 3000
        : rule.timeoutMillisecond;

    // @js: 替换串：复用正则工具已有的 JS 执行能力（引擎用完即关）
    if (rule.replacement.startsWith('@js:')) {
      if (_referencesContext(rule.replacement.substring(4))) {
        throw const ReplacePreviewException(
          ReplacePreviewError.contextUnavailable,
        );
      }
      try {
        return await RegexExtensions.replaceWithTimeout(
          text,
          regex,
          rule.replacement,
          timeout: timeoutMs,
        );
      } on RegexTimeoutException {
        throw const ReplacePreviewException(ReplacePreviewError.timeout);
      } catch (_) {
        throw const ReplacePreviewException(ReplacePreviewError.jsEvaluation);
      }
    }

    final timeout = Duration(milliseconds: timeoutMs);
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

  /// 检测 JS 替换串是否引用预览中不可用的上下文（book/chapter）
  ///
  /// 逐字符扫描，跳过字符串字面量与注释，只把真正的标识符算作引用，
  /// 避免 "book" 这类字符串内容或注释文字造成误判。
  static bool _referencesContext(String js) {
    var index = 0;
    String? quote;
    var escaped = false;
    var lineComment = false;
    var blockComment = false;

    bool isIdentStart(String c) =>
        (c.codeUnitAt(0) >= 65 && c.codeUnitAt(0) <= 90) ||
        (c.codeUnitAt(0) >= 97 && c.codeUnitAt(0) <= 122) ||
        c == '_' ||
        c == r'$';
    bool isIdentPart(String c) =>
        isIdentStart(c) || (c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57);

    while (index < js.length) {
      final current = js[index];
      final next = index + 1 < js.length ? js[index + 1] : null;

      if (lineComment) {
        if (current == '\n' || current == '\r') lineComment = false;
        index++;
        continue;
      }
      if (blockComment) {
        if (current == '*' && next == '/') {
          blockComment = false;
          index += 2;
        } else {
          index++;
        }
        continue;
      }
      if (quote != null) {
        if (escaped) {
          escaped = false;
        } else if (current == '\\') {
          escaped = true;
        } else if (current == quote) {
          quote = null;
        }
        index++;
        continue;
      }
      if (current == "'" || current == '"' || current == '`') {
        quote = current;
        index++;
        continue;
      }
      if (current == '/' && next == '/') {
        lineComment = true;
        index += 2;
        continue;
      }
      if (current == '/' && next == '*') {
        blockComment = true;
        index += 2;
        continue;
      }
      if (isIdentStart(current)) {
        final start = index;
        index++;
        while (index < js.length && isIdentPart(js[index])) {
          index++;
        }
        final word = js.substring(start, index);
        if (word == 'book' || word == 'chapter') return true;
        continue;
      }
      index++;
    }
    return false;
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
    return replacement.replaceAll(r'\n', '\n').replaceAll(r'\t', '\t');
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
