/// Legado 书源规则语法高亮定义
///
/// 对齐原项目 `io/legado/app/ui/widget/code/CodeViewExtensions.kt`：
/// 原版通过 `addSyntaxPattern(pattern, color)` 把 5 条正则注册为
/// 「正则 → 颜色」的映射，由 CodeView 在自己绘制时用 Span 着色。
///
/// code_forge 不支持运行时动态注册正则（见 code_view.dart 注释），
/// 必须使用静态 Language 定义，因此这里把上述规则固化为 re_highlight 的 Mode。
///
/// 由于书源内容实为「Legado 规则 + JS/JSON」，本定义在 Dart 语言之上
/// 叠加 Legado 专有规则——Dart 语言定义负责 JS/JSON/字符串/注释部分，
/// Legado 规则仅补充原版特有的那几条着色。
library;

import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/re_highlight.dart';

/// Legado 专有规则（列表顺序即优先级，须排在通用语法之前）
///
/// scope 取自 highlight.js 通用作用域，编辑器使用的两套主题
/// （vs2015 / atomOneLight）均提供对应样式。
///
/// 注：原版第 5 条 jsPattern 仅匹配 `var`，而 Dart 语言定义的 keywords
/// 已包含 var 等关键字，故不重复定义，交给 langDart 处理即可。
final List<Mode> legadoRuleModes = <Mode>[
  // legadoPattern —— Legado 规则标记（原版 md_orange_900）
  // @js: @Json: @css: @XPath: || && %% @@
  Mode(
    scope: 'regexp',
    match: r'\|\||&&|%%|@js:|@Json:|@css:|@@|@XPath:',
  ),

  // jsonPattern —— JSON 的 key 与括号（原版 md_blue_800）
  //
  // 注：原版正则额外含一个孤立引号分支 `"`，会把 `"hello"` 拆成
  // 「引号 attr + 内容无色」。本定义在 Dart 语言之上叠加，其 string 规则
  // 能对字符串整体着色；若保留该分支会抢占匹配、使字符串着色退化，
  // 故只保留 key 形式与括号，字符串交由 langDart 处理。
  Mode(
    scope: 'attr',
    match: r'"[A-Za-z0-9]*?"\s*:|\{|\}|\[|\]',
  ),

  // wrapPattern —— 字面换行转义 \n（原版 md_blue_grey_500）
  Mode(scope: 'comment', match: r'\\n'),

  // operationPattern —— 运算符（原版 md_orange_900）
  // : == > < != >= <= -> = % - -= %= + -= += ^ & |:: ? *
  Mode(
    scope: 'keyword',
    match: r':|==|>|<|!=|>=|<=|->|=|%|-=|%=|\+|\-|\-=|\+=|\^|&|\|::|\?|\*',
  ),
];

/// Legado 语言定义：Dart（JS/JSON）语法 + Legado 专有规则
///
/// 继承 langDart 的 refs / keywords / contains，在其**之前**插入 Legado 规则，
/// 使 Legado 标记优先命中，其余内容仍由 Dart 语法规则处理。
final Mode langLegado = Mode(
  refs: langDart.refs,
  name: 'Legado',
  keywords: langDart.keywords,
  contains: <Mode>[
    ...legadoRuleModes,
    ...((langDart.contains as List?)?.cast<Mode>() ?? const <Mode>[]),
  ],
);
