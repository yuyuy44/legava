/// 脚本语法兼容层
///
/// 上游用 HtmlUnit 的 Rhino fork，其箭头函数实现走「先把左侧解析成
/// 数组/对象字面量，遇到 `=>` 再转成参数」的宽松路径，因此
/// `[a, b] => expr`、`{a, b} => expr` 都能执行。
///
/// QuickJS 严格按规范要求参数列表带括号，同样的写法直接 SyntaxError，
/// 而这类书源数量不少（发现页里用 `list.map([title, url] => ...)` 收集分类）。
/// 这里在交给引擎前把无括号的解构参数补上括号。
library;

/// 数组解构参数：`[a, b] =>` → `([a, b]) =>`
///
/// 只匹配**纯标识符列表**，避免误伤真正的数组字面量
///（`["x","y"]`、`[[1,2]]` 里含字符串/数字，不会命中）。
final RegExp _arrowArrayParam = RegExp(
  r'\[\s*([A-Za-z_$][\w$]*(?:\s*,\s*[A-Za-z_$][\w$]*)*)\s*\]\s*=>',
);

/// 对象解构参数：`{a, b} =>` → `({a, b}) =>`
final RegExp _arrowObjectParam = RegExp(
  r'\{\s*([A-Za-z_$][\w$]*(?:\s*,\s*[A-Za-z_$][\w$]*)*)\s*\}\s*=>',
);

/// 是否需要做兼容处理（快速判断，避免每个脚本都全文扫描）
bool needsArrowParamFix(String code) =>
    code.contains('=>') && (code.contains('[') || code.contains('{'));

/// 把 Rhino 宽松接受的「无括号解构参数」改写成 QuickJS 能解析的形式
///
/// 只改写字符串、模板字符串、注释之外的代码区域。
String normalizeArrowParams(String code) {
  if (!needsArrowParamFix(code)) return code;

  final out = StringBuffer();
  var normalStart = 0;
  var i = 0;

  void flushNormal(int end) {
    if (end <= normalStart) return;
    var segment = code.substring(normalStart, end);
    if (segment.contains('=>')) {
      segment = segment
          .replaceAllMapped(_arrowArrayParam, (m) => '([${m[1]}]) =>')
          .replaceAllMapped(_arrowObjectParam, (m) => '({${m[1]}}) =>');
    }
    out.write(segment);
  }

  while (i < code.length) {
    final ch = code[i];
    final next = i + 1 < code.length ? code[i + 1] : '';

    // 注释：// 到行尾
    if (ch == '/' && next == '/') {
      flushNormal(i);
      final end = code.indexOf('\n', i);
      final stop = end < 0 ? code.length : end;
      out.write(code.substring(i, stop));
      i = stop;
      normalStart = i;
      continue;
    }
    // 注释：/* */
    if (ch == '/' && next == '*') {
      flushNormal(i);
      final end = code.indexOf('*/', i + 2);
      final stop = end < 0 ? code.length : end + 2;
      out.write(code.substring(i, stop));
      i = stop;
      normalStart = i;
      continue;
    }
    // 字符串 / 模板字符串
    if (ch == '"' || ch == "'" || ch == '`') {
      flushNormal(i);
      final quote = ch;
      final start = i;
      i++;
      while (i < code.length) {
        final c = code[i];
        if (c == r'\') {
          i += 2;
          continue;
        }
        if (c == quote) {
          i++;
          break;
        }
        i++;
      }
      out.write(code.substring(start, i));
      normalStart = i;
      continue;
    }
    i++;
  }
  flushNormal(code.length);
  return out.toString();
}
