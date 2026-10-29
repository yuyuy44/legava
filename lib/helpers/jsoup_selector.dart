/// Jsoup 选择器兼容层
///
/// 底层 `package:html`（csslib）只实现了标准 CSS3 选择器，Jsoup 额外支持的
/// 扩展伪类它全都不认，而且**抛异常**：
///
/// ```
/// a:contains(第二章) -> UnimplementedError: ':contains' ... is not implemented
/// a:eq(1)            -> UnimplementedError: ':eq' ... is not implemented
/// div:has(a)         -> UnimplementedError: ':has' ... is not implemented
/// a:matches(第.章)   -> FormatException: not a valid selector
/// ```
///
/// 书源规则里这些写法很常见，而 `pkgJsoupSelect` 原来的 `catch → []` 会把
/// 「选择器不认识」变成「没有匹配」——规则静默失效，调试面板里一个字都没有。
///
/// 这里补上 Jsoup 支持的扩展伪类：
///
/// | 伪类 | 语义 |
/// |---|---|
/// | `:contains(x)` | `text()` 包含 x（大小写不敏感） |
/// | `:containsOwn(x)` | `ownText()` 包含 x |
/// | `:matches(re)` | `text()` 匹配正则 |
/// | `:matchesOwn(re)` | `ownText()` 匹配正则 |
/// | `:has(sel)` | 内部能选出 sel（含自身后代） |
/// | `:eq(n)` / `:lt(n)` / `:gt(n)` | 结果集按下标过滤，负数从末尾数 |
/// | `:first` / `:last` | `:eq(0)` / `:eq(-1)` 的别名 |
///
/// 实现方式是「剥离伪类 → 用标准选择器取基础集 → 按出现顺序依次过滤」，
/// 不重写整个 CSS 引擎。`:has` 允许出现在中间（`div:has(a) > span`），
/// 此时按「先取候选、再在其内部继续选择」处理。
library;

import 'package:html/dom.dart' as html;

/// 用 Jsoup 语义执行选择
///
/// 与 `Element.querySelectorAll` 的差异只有扩展伪类；其余选择器原样透传。
///
/// [onError] 在「选择器语法本身不合法」时回调。默认静默返回空集，
/// 调用方应传入日志回调——把「选择器写错」变成「没有匹配」是最难查的一类
/// 书源问题（见 `pkgJsoupSelect`）。
List<html.Element> jsoupSelect(
  html.Element root,
  String css, {
  void Function(String selector, Object error)? onError,
}) {
  final parts = _splitTopLevel(css, ',');
  if (parts.length == 1) {
    return _selectPart(root, parts.first.trim(), onError);
  }

  // 逗号分组：各组分别求值后按文档顺序去重合并
  final seen = <html.Element>{};
  final out = <html.Element>[];
  for (final part in parts) {
    for (final el in _selectPart(root, part.trim(), onError)) {
      if (seen.add(el)) out.add(el);
    }
  }
  return out;
}

// ==================== 单组选择器求值 ====================

List<html.Element> _selectPart(
  html.Element root,
  String part,
  void Function(String, Object)? onError,
) {
  if (part.isEmpty) return const [];

  // ① `:has(...)` 出现在中间：`div:has(a) > span`
  final hasAt = _findTopLevelPseudo(part, ':has(');
  if (hasAt >= 0) {
    return _selectWithHas(root, part, hasAt, onError);
  }

  // ② 末尾的过滤型伪类，可能连续多个：`a:contains(x):eq(0)`
  final filters = <_Filter>[];
  var base = part;
  while (true) {
    final trailing = _stripTrailingPseudo(base);
    if (trailing == null) break;
    base = trailing.base;
    filters.insert(0, trailing.filter);
  }

  if (filters.isEmpty) return _plainSelect(root, base, onError);

  // 基础集：base 为空（如 `:contains(x)` 单独出现）时用 root 自身
  final candidates =
      base.isEmpty ? <html.Element>[root] : _plainSelect(root, base, onError);

  var current = candidates;
  for (final f in filters) {
    current = f.apply(current);
    if (current.isEmpty) return current;
  }
  return current;
}

/// `A:has(B) C` → 取 A 中能选出 B 的元素，再在其内部继续选 C
List<html.Element> _selectWithHas(
  html.Element root,
  String part,
  int hasAt,
  void Function(String, Object)? onError,
) {
  final pre = part.substring(0, hasAt).trim();
  final argStart = hasAt + ':has('.length;
  final argEnd = _matchingParen(part, hasAt + ':has('.length - 1);
  if (argEnd < 0) return const [];

  final arg = part.substring(argStart, argEnd).trim();
  final post = part.substring(argEnd + 1).trim();

  final candidates =
      pre.isEmpty ? <html.Element>[root] : _selectPart(root, pre, onError);
  final filtered =
      candidates.where((e) => _selectPart(e, arg, onError).isNotEmpty).toList();
  if (post.isEmpty) return filtered;

  final out = <html.Element>[];
  for (final c in filtered) {
    out.addAll(_selectRelative(c, post, onError));
  }
  return out;
}

/// 在 [el] 内部/同级继续选择 [selector]（可带前导组合符）
List<html.Element> _selectRelative(
  html.Element el,
  String selector,
  void Function(String, Object)? onError,
) {
  var s = selector.trim();
  if (s.isEmpty) return const [];

  if (s.startsWith('>')) {
    s = s.substring(1).trim();
    if (s.isEmpty) return const [];
    // 只取直接子元素：querySelectorAll 包含所有后代，与 children 求交集即可
    final matched = _selectPart(el, s, onError).toSet();
    return el.children.where(matched.contains).toList();
  }
  if (s.startsWith('+') || s.startsWith('~')) {
    // 兄弟选择器：交给 csslib 处理（它支持 `+`/`~`），
    // 但需要一个能定位 el 的上下文；这里退化到父元素查询
    final parent = el.parent;
    if (parent == null) return const [];
    try {
      return parent.querySelectorAll(s);
    } catch (e) {
      onError?.call(s, e);
      return const [];
    }
  }
  return _selectPart(el, s, onError);
}

/// 不含扩展伪类时直接走 csslib
List<html.Element> _plainSelect(
  html.Element root,
  String base,
  void Function(String, Object)? onError,
) {
  final s = _normalizeCssAttrQuotes(base.trim());
  if (s.isEmpty) return const [];
  try {
    return root.querySelectorAll(s);
  } catch (e) {
    // 真的不支持 / 语法错误的选择器：交给调用方记录，
    // 静默返回空会让「选择器写错」看起来像「页面里没有这个元素」
    onError?.call(s, e);
    return const [];
  }
}

// ==================== 伪类过滤 ====================

class _Filter {
  const _Filter(this.kind, this.arg);

  final String kind; // contains / containsOwn / matches / matchesOwn / eq / lt / gt
  final String arg;

  List<html.Element> apply(List<html.Element> input) {
    switch (kind) {
      case 'contains':
        return _byText(input, arg, own: false, regex: false);
      case 'containsOwn':
        return _byText(input, arg, own: true, regex: false);
      case 'matches':
        return _byText(input, arg, own: false, regex: true);
      case 'matchesOwn':
        return _byText(input, arg, own: true, regex: true);
      case 'eq':
        final n = int.tryParse(arg);
        if (n == null) return input;
        final target = n < 0 ? input.length + n : n;
        if (target < 0 || target >= input.length) return const [];
        return [input[target]];
      case 'lt':
        final n = int.tryParse(arg);
        if (n == null) return input;
        final limit = n < 0 ? input.length + n : n;
        return [
          for (var i = 0; i < input.length; i++)
            if (i < limit) input[i],
        ];
      case 'gt':
        final n = int.tryParse(arg);
        if (n == null) return input;
        final limit = n < 0 ? input.length + n : n;
        return [
          for (var i = 0; i < input.length; i++)
            if (i > limit) input[i],
        ];
    }
    return input;
  }

  static List<html.Element> _byText(
    List<html.Element> input,
    String arg, {
    required bool own,
    required bool regex,
  }) {
    if (arg.isEmpty) return input;
    if (regex) {
      final re = RegExp(arg, caseSensitive: false);
      return input.where((e) {
        final t = _normWs(own ? _ownText(e) : e.text);
        return re.hasMatch(t);
      }).toList();
    }
    final needle = _normWs(arg).toLowerCase();
    return input.where((e) {
      final t = _normWs(own ? _ownText(e) : e.text);
      return t.toLowerCase().contains(needle);
    }).toList();
  }

  /// 空白归一：连续空白压成一个空格并 trim
  ///
  /// Jsoup 的 `text()` 本来就做这件事，而 `package:html` 的 `.text` 是**原始
  /// 拼接**（保留源码里的换行与缩进）。两边不一致会让 `:contains(第一段 有)`
  /// 在「第一段  有」（双空格）上匹配失败。
  ///
  /// 这里只归一**比较用的文本**，不改变 `text()` 的输出——正文分段依赖换行，
  /// 动它会伤到正文渲染。
  static String _normWs(String s) =>
      s.replaceAll(RegExp(r'[\s\u00a0]+'), ' ').trim();

  /// Jsoup 的 ownText：只取直接文本节点，按空格连接
  static String _ownText(html.Element el) => el.nodes
      .whereType<html.Text>()
      .map((n) => n.text.trim())
      .where((t) => t.isNotEmpty)
      .join(' ');
}

// ==================== 伪类解析 ====================

const _pseudoNames = <String>[
  'containsOwn',
  'matchesOwn',
  'contains',
  'matches',
  'eq',
  'lt',
  'gt',
];

/// 剥离末尾的扩展伪类，返回（剩余部分, 过滤器）
///
/// `a.item:contains(x)` → (`a.item`, contains(x))
/// `:first` / `:last` 单独处理成 eq(0) / eq(-1)
({String base, _Filter filter})? _stripTrailingPseudo(String part) {
  var s = part.trimRight();

  // :first / :last（Jsoup 的别名，不带括号）
  for (final alias in const [':first', ':last']) {
    if (s.endsWith(alias)) {
      return (
        base: s.substring(0, s.length - alias.length),
        filter: _Filter('eq', alias == ':first' ? '0' : '-1'),
      );
    }
  }

  if (!s.endsWith(')')) return null;
  final open = _matchingParenBackward(s, s.length - 1);
  if (open < 0) return null;

  // 找 `(` 前的伪类名
  for (final name in _pseudoNames) {
    final marker = ':$name';
    if (open < marker.length) continue;
    if (s.substring(open - marker.length, open) != marker) continue;
    final arg = s.substring(open + 1, s.length - 1);
    return (
      base: s.substring(0, open - marker.length),
      filter: _Filter(name, arg.trim()),
    );
  }
  return null;
}

/// 找深度 0 上的伪类起始位置（跳过括号/方括号/引号内的内容）
int _findTopLevelPseudo(String s, String marker) {
  var depth = 0;
  var quote = '';
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quote.isNotEmpty) {
      if (c == quote) quote = '';
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '(' || c == '[') {
      depth++;
    } else if (c == ')' || c == ']') {
      depth--;
    } else if (depth == 0 && s.startsWith(marker, i)) {
      return i;
    }
  }
  return -1;
}

/// 从 [open] 处的 `(` 找到匹配的 `)`
int _matchingParen(String s, int open) {
  var depth = 0;
  var quote = '';
  for (var i = open; i < s.length; i++) {
    final c = s[i];
    if (quote.isNotEmpty) {
      if (c == quote) quote = '';
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// 从 [close] 处的 `)` 向前找匹配的 `(`
int _matchingParenBackward(String s, int close) {
  var depth = 0;
  var quote = '';
  for (var i = close; i >= 0; i--) {
    final c = s[i];
    if (quote.isNotEmpty) {
      if (c == quote) quote = '';
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == ')') {
      depth++;
    } else if (c == '(') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return -1;
}

/// 按顶层分隔符切分（跳过括号/方括号/引号内的分隔符）
List<String> _splitTopLevel(String s, String sep) {
  final out = <String>[];
  var depth = 0;
  var quote = '';
  var start = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quote.isNotEmpty) {
      if (c == quote) quote = '';
      continue;
    }
    if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '(' || c == '[') {
      depth++;
    } else if (c == ')' || c == ']') {
      depth--;
    } else if (depth == 0 && c == sep) {
      out.add(s.substring(start, i));
      start = i + 1;
    }
  }
  out.add(s.substring(start));
  return out;
}

/// 给未加引号的属性值补上引号
///
/// 底层选择器库要求含特殊字符的属性值必须加引号：
/// `a[href^=/book/]` 匹配不到（甚至抛异常），写成 `a[href^="/book/"]` 才合法。
/// 而书源规则大量使用未加引号的写法（原项目 JSoup 更宽容），故需归一化。
///
/// 只处理属性值含 `[A-Za-z0-9_-]` 之外字符的情况；
/// 无 `=` 的选择器（如 `[href]`、`[0]`）不受影响。
String _normalizeCssAttrQuotes(String selector) {
  if (!selector.contains('[') || !selector.contains('=')) return selector;
  return selector.replaceAllMapped(
    RegExp(r'\[\s*@?([\w\-:]+)\s*([*^$~|]?=)\s*([^\[\]]+?)\s*\]'),
    (m) {
      final name = m.group(1)!;
      final op = m.group(2)!;
      final raw = m.group(3)!.trim();

      // 已加引号则保持原样（用码点比较，避免在字符类里写引号）
      if (raw.length >= 2) {
        final first = raw.codeUnitAt(0);
        final last = raw.codeUnitAt(raw.length - 1);
        final quoted =
            (first == 34 && last == 34) || // 双引号
            (first == 39 && last == 39) || // 单引号
            (first == 96 && last == 96); // 反引号
        if (quoted) return '[$name$op$raw]';
      }

      final needsQuote = RegExp(r'[^A-Za-z0-9_\-]').hasMatch(raw);
      return '[$name$op${needsQuote ? '"$raw"' : raw}]';
    },
  );
}
