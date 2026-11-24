/// 轻量正则语法高亮控制器。
///
/// 对应上游 `CodeView` + `CodeViewExtensions.kt`：行内规则框不是完整 IDE，
/// 只用正则给规则前缀 / JS 关键字 / JSON 标点上色。Flutter 的 `TextField`
/// 通过重写 [TextEditingController.buildTextSpan] 能得到同样的效果，同时
/// 保留 TextField 在 iOS 上的输入法、选区和键盘避让行为。
library;

import 'package:material_ui/material_ui.dart';

class CodeHighlightController extends TextEditingController {
  CodeHighlightController({
    super.text,
    this.applyLegadoPattern = false,
    this.applyJsonPattern = false,
    this.applyJsPattern = false,
  });

  /// Legado 规则前缀与组合符：`@js:` / `@webjs:` / `||` 等。
  final bool applyLegadoPattern;

  /// JSON 标点与 key。
  final bool applyJsonPattern;

  /// JS 关键字 / 操作符 / 字符串。
  final bool applyJsPattern;

  static const Color _legadoColor = Color(0xFFE65100);
  static const Color _jsonColor = Color(0xFF1565C0);
  static const Color _stringColor = Color(0xFF2E7D32);
  static const Color _keywordColor = Color(0xFF039BE5);
  static const Color _operationColor = Color(0xFFE65100);

  static final RegExp _legadoRegExp = RegExp(
    r'@webjs:|@js:|@Json:|@css:|@XPath:|@@|\|\||&&|%%',
  );
  static final RegExp _jsonRegExp = RegExp(r'"[A-Za-z0-9_]*?"\s*:|"|\{|\}|\[|\]');
  static final RegExp _jsKeywordRegExp = RegExp(
    r'\b(var|let|const|function|return|if|else|for|while|new|true|false|null|undefined|async|await|this)\b',
  );
  static final RegExp _jsStringRegExp = RegExp(
    r"""'[^'\n]*'|"[^"\n]*"|`[^`]*`""",
  );
  static final RegExp _operationRegExp = RegExp(
    r'==|!=|>=|<=|===|!==|=>|->|\|\||&&|\?|:|=|\+|-|\*|/|%|\^|&|\||!|<|>',
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final text = this.text;
    if (text.isEmpty || text.length > 100000) {
      return TextSpan(text: text, style: style);
    }

    final matches = <_HighlightMatch>[];
    void addMatches(RegExp reg, Color color) {
      for (final m in reg.allMatches(text)) {
        matches.add(_HighlightMatch(m.start, m.end, color));
      }
    }

    if (applyLegadoPattern) addMatches(_legadoRegExp, _legadoColor);
    if (applyJsonPattern) addMatches(_jsonRegExp, _jsonColor);
    if (applyJsPattern) {
      addMatches(_jsStringRegExp, _stringColor);
      addMatches(_jsKeywordRegExp, _keywordColor);
      addMatches(_operationRegExp, _operationColor);
    }
    if (matches.isEmpty) return TextSpan(text: text, style: style);

    matches.sort((a, b) => a.start.compareTo(b.start));
    final children = <TextSpan>[];
    var pos = 0;
    for (final match in matches) {
      if (match.start < pos) continue;
      if (match.start > pos) {
        children.add(TextSpan(text: text.substring(pos, match.start), style: style));
      }
      children.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          style: style?.copyWith(color: match.color),
        ),
      );
      pos = match.end;
    }
    if (pos < text.length) {
      children.add(TextSpan(text: text.substring(pos), style: style));
    }
    return TextSpan(children: children, style: style);
  }
}

class _HighlightMatch {
  final int start;
  final int end;
  final Color color;

  const _HighlightMatch(this.start, this.end, this.color);
}
