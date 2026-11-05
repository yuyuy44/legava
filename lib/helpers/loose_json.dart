/// 宽松 JSON 解析
///
/// 书源里的 JSON 常常不是严格 JSON：上游用 Gson 的 `JsonReader`（默认
/// lenient）解析，能容忍下面这些写法，而 Dart 的 `jsonDecode` 全部拒绝：
///
/// - 单引号包键/值：`[{'title':'x'}]`
/// - 未加引号的键名：`{"style":{layout_flexGrow: 1}}`
/// - 尾逗号：`[{"a":1},]`
/// - 字符串内的裸换行（多行 `@js:` 脚本直接写进 JSON 值）
/// - 注释外的裸控制字符
///
/// 这里按顺序做几步清洗，每一步都只改结构层面，字符串内容原样保留。
library;

import 'dart:convert';

/// 宽松 JSON 解析器
class LooseJson {
  /// 解析 [raw]；全部尝试失败时抛出最后一次的 [FormatException]
  static dynamic decode(String raw) {
    // 1. 严格模式：绝大多数书源走这里，不做任何改写
    try {
      return jsonDecode(raw);
    } on FormatException {
      // 落到宽松模式
    }

    // 2. 单引号 → 双引号
    var text = _singleQuotesToDouble(raw);
    // 3. 未加引号的键名
    text = _quoteUnquotedKeys(text);
    // 4. 尾逗号
    text = _stripTrailingCommas(text);

    try {
      return jsonDecode(text);
    } on FormatException {
      // 5. 字符串内的裸 \n / \r / \t
      return jsonDecode(_escapeControlCharsInStrings(text));
    }
  }

  /// 把 JSON 里的单引号字符串改成双引号
  ///
  /// 只处理**不在双引号内部**的 `'`，因此 `"it's"` 这类内容不受影响；
  /// 单引号字符串内部的双引号会被转义成 `\"`。
  static String _singleQuotesToDouble(String source) {
    final out = StringBuffer();
    var inDouble = false;
    var inSingle = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inDouble) {
        out.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inDouble = false;
        }
        continue;
      }
      if (inSingle) {
        if (escaped) {
          out.write(ch);
          escaped = false;
          continue;
        }
        if (ch == r'\') {
          escaped = true;
          out.write(ch);
          continue;
        }
        if (ch == "'") {
          inSingle = false;
          out.write('"');
          continue;
        }
        if (ch == '"') {
          out.write(r'\"');
          continue;
        }
        out.write(ch);
        continue;
      }
      if (ch == '"') {
        inDouble = true;
        out.write(ch);
        continue;
      }
      if (ch == "'") {
        inSingle = true;
        out.write('"');
        continue;
      }
      out.write(ch);
    }
    return out.toString();
  }

  /// 给未加引号的对象键名补上双引号
  ///
  /// 只处理 `{` 或 `,` 之后紧跟「标识符 + 冒号」的位置，
  /// 因此值里的标识符（`"a": b` 的 b）不会被误改。
  static String _quoteUnquotedKeys(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        out.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        out.write(ch);
        continue;
      }
      if (ch == '{' || ch == ',') {
        out.write(ch);
        var j = i + 1;
        while (j < source.length && _isJsonBlank(source[j])) {
          out.write(source[j]);
          j++;
        }
        final start = j;
        while (j < source.length && _isIdentChar(source[j])) {
          j++;
        }
        if (j > start) {
          var k = j;
          while (k < source.length && _isJsonBlank(source[k])) {
            k++;
          }
          if (k < source.length && source[k] == ':') {
            out
              ..write('"')
              ..write(source.substring(start, j))
              ..write('"');
            i = j - 1;
            continue;
          }
        }
        i = j - 1;
        continue;
      }
      out.write(ch);
    }
    return out.toString();
  }

  /// 去掉对象/数组末尾多余的逗号
  ///
  /// `[{"a":1},]`、`{"a":1,}` 都是 Gson lenient 能接受的写法，
  /// 严格 JSON 报 `Unexpected character`，出错位置指向 `]` 或 `}`，
  /// 很难看出是逗号的问题。
  static String _stripTrailingCommas(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        out.write(ch);
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }
      if (ch == '"') {
        inString = true;
        out.write(ch);
        continue;
      }
      if (ch == ',') {
        // 向后跳过空白，若紧跟 ] 或 }，说明是尾逗号，丢弃
        var j = i + 1;
        while (j < source.length && _isJsonBlank(source[j])) {
          j++;
        }
        if (j < source.length && (source[j] == ']' || source[j] == '}')) {
          continue;
        }
      }
      out.write(ch);
    }
    return out.toString();
  }

  /// 把 JSON 字符串字面量里的裸 \n / \r / \t 转成转义序列
  ///
  /// 只处理双引号内部，且跳过已经转义的字符（`\"`、`\\`），
  /// 结构部分（括号、逗号、键名）原样保留。
  static String _escapeControlCharsInStrings(String source) {
    final out = StringBuffer();
    var inString = false;
    var escaped = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (inString) {
        if (escaped) {
          escaped = false;
          out.write(ch);
          continue;
        }
        if (ch == r'\') {
          escaped = true;
          out.write(ch);
          continue;
        }
        if (ch == '"') {
          inString = false;
          out.write(ch);
          continue;
        }
        switch (ch) {
          case '\n':
            out.write(r'\n');
          case '\r':
            out.write(r'\r');
          case '\t':
            out.write(r'\t');
          default:
            out.write(ch);
        }
      } else {
        if (ch == '"') inString = true;
        out.write(ch);
      }
    }
    return out.toString();
  }

  static bool _isJsonBlank(String ch) =>
      ch == ' ' || ch == '\n' || ch == '\r' || ch == '\t';

  static bool _isIdentChar(String ch) {
    final c = ch.codeUnitAt(0);
    return (c >= 0x30 && c <= 0x39) || // 0-9
        (c >= 0x41 && c <= 0x5A) || // A-Z
        (c >= 0x61 && c <= 0x7A) || // a-z
        ch == '_' ||
        ch == r'$';
  }
}
