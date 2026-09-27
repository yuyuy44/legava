/// Java 正则兼容层
///
/// 对应原项目里所有「用外部数据编译正则」的地方：
/// `Pattern.compile(rule)`、`rule.toPattern(Pattern.MULTILINE)`、`rule.toRegex()`。
///
/// ## 为什么要这一层
///
/// Java 的正则支持**内联标志**（inline flag）：
/// `(?i)` 忽略大小写、`(?s)` 点匹配换行、`(?m)` 多行、`(?u)`/`(?U)` Unicode、
/// `(?x)` 注释模式、`(?d)` Unix 行模式。
///
/// Dart 的 `RegExp` **只支持带 `:` 的作用域写法** `(?i:...)`、`(?-i:...)`，
/// 遇到不带 `:` 的 `(?i)` 会直接抛 `FormatException: Invalid group`。
/// 而 legava 这些地方几乎都是 `try { RegExp(x) } catch { null }`，
/// 于是书源规则里写了 `(?i)` 就**整条规则静默失效**——不崩，但拿不到结果。
///
/// ## 这一层做什么
///
/// 1. 把**出现在开头**的全局标志串 `(?idmsuU)` / `(?-i)` / `(?i-s)` 翻译成
///    `RegExp` 的 `caseSensitive` / `dotAll` / `multiLine` / `unicode` 参数；
///    开头标志的作用域就是整个 pattern，与构造参数完全等价。
/// 2. **出现在中间**的标志（Java 里作用域是"从此处到所在组结束"）Dart 无法表达，
///    保持原样——即照旧编译失败，由调用方按非法正则处理，**不做"剥离后忽略"**
///    这种会静默给错结果的事。
/// 3. `(?x)` 注释模式、`(?d)` Unix 行模式在 Dart 里无对应能力，同样保持编译失败。
///
/// 带作用域的写法 `(?i:...)` / `(?im:...)` / `(?-i:...)` Dart **原生就支持**，
/// 且语义与 Java 一致（已用 JDK 对拍确认），所以不需要本层处理。
library;

/// Java 正则兼容编译
class JavaRegex {
  JavaRegex._();

  /// 开头的全局内联标志串，如 `(?i)` / `(?-i)` / `(?im)` / `(?i-s)` / `(?U)`
  ///
  /// Java 语法是 `(?[on]-[off])`，`on` 与 `off` 都可省略（但不能都省略）。
  static final RegExp _leadingFlags = RegExp(r'\(\?([idmsuxU]*)(?:-([idmsuxU]*))?\)');

  /// Dart 无法表达的标志：`x` 注释模式、`d` Unix 行模式
  static final RegExp _unsupportedFlags = RegExp('[xd]');

  /// 按 Java `Pattern.compile(source, flags)` 的语义编译；非法正则抛异常
  ///
  /// [caseSensitive] / [dotAll] / [multiLine] / [unicode] 是**初始**标志状态，
  /// 对应原项目 `Pattern.compile(regex, Pattern.MULTILINE)` 这类第二个参数；
  /// pattern 里的内联标志会在此基础之上再开关。
  static RegExp compile(
    String source, {
    bool caseSensitive = true,
    bool dotAll = false,
    bool multiLine = false,
    bool unicode = false,
  }) {
    var src = source;
    var sensitive = caseSensitive;
    var dotMatchesNewline = dotAll;
    var multiline = multiLine;
    var unicodeMode = unicode;

    while (true) {
      final m = _leadingFlags.matchAsPrefix(src);
      if (m == null) break;
      final on = m.group(1) ?? '';
      final off = m.group(2) ?? '';
      // `(?)`、`(?-)` 这种空标志串不是合法的内联标志，交给 RegExp 去报错
      if (on.isEmpty && off.isEmpty) break;
      // 遇到无法表达的标志：不做"剥离后忽略"（那会静默给错结果），
      // 原样编译，让调用方按非法正则处理（与改动前的行为一致）
      if (on.contains(_unsupportedFlags) || off.contains(_unsupportedFlags)) {
        return _build(
          source,
          caseSensitive: caseSensitive,
          dotAll: dotAll,
          multiLine: multiLine,
          unicode: unicode,
        );
      }
      if (on.contains('i')) sensitive = false;
      if (off.contains('i')) sensitive = true;
      if (on.contains('s')) dotMatchesNewline = true;
      if (off.contains('s')) dotMatchesNewline = false;
      if (on.contains('m')) multiline = true;
      if (off.contains('m')) multiline = false;
      if (on.contains('u') || on.contains('U')) unicodeMode = true;
      if (off.contains('u') || off.contains('U')) unicodeMode = false;
      src = src.substring(m.end);
    }

    return _build(
      src,
      caseSensitive: sensitive,
      dotAll: dotMatchesNewline,
      multiLine: multiline,
      unicode: unicodeMode,
    );
  }

  /// 同 [compile]，但非法正则返回 null 而不是抛异常
  ///
  /// 对应原项目里 `try { ... } catch (e: PatternSyntaxException) { null }` 的写法。
  static RegExp? tryCompile(
    String source, {
    bool caseSensitive = true,
    bool dotAll = false,
    bool multiLine = false,
    bool unicode = false,
  }) {
    try {
      return compile(
        source,
        caseSensitive: caseSensitive,
        dotAll: dotAll,
        multiLine: multiLine,
        unicode: unicode,
      );
    } catch (_) {
      return null;
    }
  }

  /// 对应 Kotlin 的 `str.matches(regex)`——要求**整串**匹配
  ///
  /// Dart 的 [RegExp.hasMatch] 是"能不能找到"（对应 Java 的 `Matcher.find()`），
  /// 原项目写 `url.matches(it.toRegex())` 的地方要求整个 url 都匹配上，
  /// 直接用 `hasMatch` 会把"包含"当"等于"，多匹配一大片（已用 JDK 实测：
  /// `Pattern.compile("https?://a\\.com").matcher("https://a.com/x/y")`
  /// 的 `matches()` 是 false、`find()` 是 true）。
  ///
  /// 非法正则时抛异常，与原项目 `toRegex()` 抛 PatternSyntaxException 一致；
  /// 想吞掉就自己 try/catch，或改用 [tryMatches]。
  static bool matches(String input, String pattern) {
    return isFullMatch(compile(pattern), input);
  }

  /// 同 [matches]，但非法正则返回 false 而不是抛异常
  static bool tryMatches(String input, String pattern) {
    final regex = tryCompile(pattern);
    return regex != null && isFullMatch(regex, input);
  }

  /// 判断 [regex] 是否整个匹配 [input]（对应 java.util.regex.Matcher.matches()）
  static bool isFullMatch(RegExp regex, String input) {
    final m = regex.matchAsPrefix(input);
    return m != null && m.end == input.length;
  }

  /// 展开替换串里的分组回引，对应 java.util.regex.Matcher.appendReplacement
  ///
  /// **必须显式调用**：Dart 的 `String.replaceAll(Pattern, String)` **不解释** `$1`，
  /// 会把 `第$1章` 原样插进去；而原项目走的是 Java 的 `matcher.appendReplacement`，
  /// `$1` 会被换成第 1 个捕获组。替换规则（ReplaceRule）的 replacement 里写 `$1`
  /// 是常见写法，之前在 legava 里全部失效（静默变成字面量）。
  ///
  /// 用 [RegExp] + [String.replaceAllMapped] 配合使用：
  /// ```dart
  /// text.replaceAllMapped(regex, (m) => JavaRegex.expandReplacement(replacement, m));
  /// ```
  ///
  /// 语义（已用 JDK 25 逐条实测）：
  /// - `\X` → 字面量 `X`（`\$1` 得到 `$1`，`\n` 得到 `n`，不是换行）
  /// - `$1`…`$9` → 捕获组；未参与匹配的组展开成空串
  /// - 会**贪心吃多位数字**，但只在组号不超过 groupCount 时继续（`$12` 在
  ///   只有 1 个组时按 `$1` + 字面 `2` 处理）
  /// - `${name}` → 命名分组
  /// - `$` 后跟其它字符、或 `$` 在末尾、或组号越界 → 抛 [FormatException]
  ///   （Java 抛 IllegalArgumentException / IndexOutOfBoundsException，
  ///   原项目都在 try 里，只记日志跳过，不会让规则被禁用）
  static String expandReplacement(String replacement, Match match) {
    final sb = StringBuffer();
    var i = 0;
    while (i < replacement.length) {
      final c = replacement[i];
      if (c == r'\') {
        // 反斜杠转义下一个字符
        i++;
        if (i >= replacement.length) {
          throw const FormatException('Trailing backslash');
        }
        sb.write(replacement[i]);
        i++;
      } else if (c == r'$') {
        i++;
        if (i >= replacement.length) {
          throw const FormatException('Illegal group reference: empty');
        }
        final next = replacement[i];
        if (next == '{') {
          // 命名分组 ${name}
          final end = replacement.indexOf('}', i);
          if (end < 0) {
            throw const FormatException('Illegal group reference: unclosed');
          }
          final name = replacement.substring(i + 1, end);
          // 命名分组只有 RegExpMatch 才有；用非 RegExp 的 Pattern 匹配时
          // 拿不到命名组，按 Java 的"非法组引用"抛异常。
          // Dart 的 namedGroup 对不存在的名字是**抛 ArgumentError**，
          // 不是返回 null，这里统一转成 FormatException（对应 Java 的 IAE）。
          String? group;
          if (match is RegExpMatch) {
            try {
              group = match.namedGroup(name);
            } catch (_) {
              group = null;
            }
          }
          if (group == null) {
            throw FormatException('Illegal group reference: $name');
          }
          sb.write(group);
          i = end + 1;
        } else if (_isDigit(next)) {
          // 数字组号：贪心吃数字，但只在组号有效时继续
          var refNum = int.parse(next);
          i++;
          while (i < replacement.length && _isDigit(replacement[i])) {
            final candidate = refNum * 10 + int.parse(replacement[i]);
            if (candidate > match.groupCount) break;
            refNum = candidate;
            i++;
          }
          if (refNum > match.groupCount) {
            throw FormatException('Illegal group reference: $refNum');
          }
          sb.write(match.group(refNum) ?? '');
        } else {
          throw const FormatException('Illegal group reference');
        }
      } else {
        sb.write(c);
        i++;
      }
    }
    return sb.toString();
  }

  /// 把 [s] 变成"不展开回引"的替换串，对应 java.util.regex.Matcher.quoteReplacement
  ///
  /// 原项目在把 JS 执行结果塞回 `appendReplacement` 前会先 quoteReplacement，
  /// 所以 JS 返回的字符串里的 `$`、`\` 不会被当回引处理。
  static String quoteReplacement(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll(r'$', r'\$');

  static bool _isDigit(String s) {
    final c = s.codeUnitAt(0);
    return c >= 0x30 && c <= 0x39;
  }

  static RegExp _build(
    String src, {
    required bool caseSensitive,
    required bool dotAll,
    required bool multiLine,
    required bool unicode,
  }) {
    // Java 一直支持 `\p{...}` / `\P{...}`，但 Dart 只有 unicode 模式才认，
    // 不认的时候会被当字面量 `p{P}`（静默给错结果）。
    // 另一方面 unicode 模式会拒绝 `}` `]` 这类字面量和 `\a` `\` 等转义，
    // 所以只在**确实用到** `\p{}` 时才启用，且失败就退回——保证不比改之前差。
    if (unicode || src.contains(r'\p{') || src.contains(r'\P{')) {
      try {
        return RegExp(
          src,
          caseSensitive: caseSensitive,
          dotAll: dotAll,
          multiLine: multiLine,
          unicode: true,
        );
      } catch (_) {
        // 退回非 unicode 模式：与改动前的行为一致
      }
    }
    return RegExp(
      src,
      caseSensitive: caseSensitive,
      dotAll: dotAll,
      multiLine: multiLine,
    );
  }
}
