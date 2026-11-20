/// CSS选择器解析器（JSoup）
/// 
/// 使用html包来解析HTML文档，支持CSS选择器
/// 对齐原项目 AnalyzeByJSoup.kt，支持 XML 解析模式
library;

import 'dart:collection';

import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as parser;
import 'package:xml/xml.dart' as xml;
import '../../utils/java_regex.dart';
import './rule_analyzer.dart';

/// CSS选择器解析结果
class CssSelectorResult {
  final List<html.Element> elements;
  
  CssSelectorResult(this.elements);
  
  /// 获取文本内容列表
  List<String> getTextList() {
    return elements.map((e) => e.text.trim()).where((t) => t.isNotEmpty).toList();
  }
  
  /// 获取单个文本内容
  String? getText() {
    final texts = getTextList();
    if (texts.isEmpty) return null;
    return texts.join('\n');
  }
  
  /// 获取属性值
  String? getAttribute(String attr) {
    if (elements.isEmpty) return null;
    return elements.first.attributes[attr];
  }
  
  /// 获取HTML内容
  String? getHtml() {
    if (elements.isEmpty) return null;
    return elements.map((e) => e.outerHtml).join('\n');
  }
}

/// CSS选择器解析器
class AnalyzeByJSoup {
  /// 选择器切分缓存。
  ///
  /// 书单逐字段解析时，同一个 selector 会在每本书上重复被
  /// `RuleAnalyzer.splitRule(['&&','||','%%'])` 切一遍。这里只缓存
  /// 「切分结果 + 组合类型」这类纯字符串派生数据，DOM 查询结果仍按
  /// 当前 item 实时计算，不会跨书复用。
  static const int _maxSplitCache = 256;
  static final LinkedHashMap<
    String,
    ({bool isCss, List<String> rules, String elementsType})
  >
  _splitCache = LinkedHashMap<
    String,
    ({bool isCss, List<String> rules, String elementsType})
  >();

  static ({bool isCss, List<String> rules, String elementsType}) _splitSelector(
    String selector,
  ) {
    final cached = _splitCache[selector];
    if (cached != null) return cached;
    final sourceRule = SourceRule(selector);
    final ruleAnalyzer = RuleAnalyzer(sourceRule.elementsRule);
    final rules = ruleAnalyzer.splitRule(const ['&&', '||', '%%']);
    final entry = (
      isCss: sourceRule.isCss,
      rules: rules,
      elementsType: ruleAnalyzer.elementsType,
    );
    if (_splitCache.length >= _maxSplitCache) {
      _splitCache.remove(_splitCache.keys.first);
    }
    _splitCache[selector] = entry;
    return entry;
  }

  html.Document? _document;
  html.Element? _element;
  
  /// 构造函数
  /// 
  /// [doc] 可以是String、html.Document或html.Element
  AnalyzeByJSoup(dynamic doc) {
    _parse(doc);
  }
  
  /// 解析文档
  void _parse(dynamic doc) {
    if (doc is String) {
      _document = _strToDocument(doc);
    } else if (doc is html.Document) {
      _document = doc;
    } else if (doc is html.Element) {
      _element = doc;
    }
  }
  
  /// 字符串转Document
  /// 对齐原项目 AnalyzeByJSoup.parse()：检测XML内容并使用XML解析器
  html.Document _strToDocument(String htmlStr) {
    var html1 = htmlStr;
    
    // 补全HTML结构
    if (html1.endsWith('</td>')) {
      html1 = '<tr>$html1</tr>';
    }
    if (html1.endsWith('</tr>') || html1.endsWith('</tbody>')) {
      html1 = '<table>$html1</table>';
    }
    
    // 检测XML内容（对应原项目：if (doc.toString().startsWith("<?xml", true))）
    if (_isXmlContent(html1)) {
      return _parseXmlContent(html1);
    }
    
    return parser.parse(html1);
  }
  
  /// 检测是否为XML内容
  bool _isXmlContent(String content) {
    final trimmed = content.trim();
    return trimmed.toLowerCase().startsWith('<?xml');
  }
  
  /// 解析XML内容
  /// 对齐原项目 Jsoup.parse(doc.toString(), Parser.xmlParser())
  /// 使用xml包解析，然后转换为html包的DOM以支持CSS选择器
  html.Document _parseXmlContent(String xmlStr) {
    try {
      // 使用xml包解析XML
      final xmlDoc = xml.XmlDocument.parse(xmlStr);
      
      // 将XML DOM转换为HTML字符串，再用html包解析
      // 这样可以保留XML的自闭合标签和大小写敏感特性
      final xmlAsString = xmlDoc.toXmlString();
      
      // 预处理：将XML自闭合标签转换为开闭标签对
      // 例如 <link/> → <link></link>，<br/> → <br></br>
      final preprocessed = _preprocessXmlForHtmlParser(xmlAsString);
      
      return parser.parse(preprocessed);
    } catch (e) {
      // XML解析失败，回退到HTML解析
      return parser.parse(xmlStr);
    }
  }
  
  /// 预处理XML内容以兼容HTML解析器
  /// 将自闭合标签转换为开闭标签对，避免HTML解析器误处理
  String _preprocessXmlForHtmlParser(String xmlStr) {
    // 匹配自闭合标签：<tagname .../>  但不匹配HTML void元素
    final selfClosingPattern = RegExp(r'<(\w+)([^>]*)/\s*>');
    
    // HTML void元素（不需要闭合标签的元素）
    const voidElements = {
      'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input',
      'link', 'meta', 'param', 'source', 'track', 'wbr',
    };
    
    return xmlStr.replaceAllMapped(selfClosingPattern, (match) {
      final tagName = match.group(1)!;
      final attributes = match.group(2) ?? '';
      
      // HTML void元素保持原样
      if (voidElements.contains(tagName.toLowerCase())) {
        return match.group(0)!;
      }
      
      // 非void元素：将自闭合标签转换为开闭标签对
      return '<$tagName$attributes></$tagName>';
    });
  }
  
  /// 执行CSS选择器查询
  ///
  /// 先剥离 JSoup 专有伪选择器（`:contains()` 等，标准 CSS 没有、
  /// 底层选择器库遇到会直接抛 UnimplementedError），
  /// 用剩余的标准选择器取到候选元素后，再按伪选择器语义过滤。
  List<html.Element>? _getResult(String selector) {
    final (base, pseudoList) = _extractJsoupPseudo(selector);

    List<html.Element>? candidates;
    final root = _element ?? _document?.documentElement;
    if (root == null) return null;

    if (base.isEmpty) {
      // 选择器只剩伪选择器（如 `:contains(正文)`），从所有元素中筛选
      candidates = root.querySelectorAll('*').toList();
    } else {
      try {
        candidates = (_element != null ? _element! : _document!)
            .querySelectorAll(base)
            .toList();
      } catch (e) {
        // 剥离伪选择器后可能留下不完整的组合器（如 `div > `），
        // 此时回退为在全部元素中筛选，而不是整条规则失败
        candidates = root.querySelectorAll('*').toList();
      }
    }

    return _applyJsoupPseudo(candidates, pseudoList);
  }

  /// 从选择器中剥离 JSoup 专有伪类函数
  ///
  /// 返回（剩余的标准选择器, 伪类列表）。
  /// 注意：只处理函数调用形式（`:name(...)`），形如 `:first-child`
  /// 这类标准伪类交给底层库处理。
  static (String, List<_JsoupPseudo>) _extractJsoupPseudo(String selector) {
    // 顺序有讲究：长的要排在前面，否则 `:matchesOwn(` 会被 `:matches(`
    // 之类的短名抢先（这里 names 逐个 startsWith 判断）。
    //
    // 用 jsoup 的**真名**：`:matchesOwn`（不是 matchOwn）、`:containsOwn`、
    // `:containsData`、`:not`。写错名字的后果很严重——伪类留在 base 里交给
    // 底层选择器库会抛异常，兜底分支会退化成「取全部元素」。
    const names = <String>[
      'containsOwn',
      'containsData',
      'contains',
      'matchesOwn',
      'matchOwn', // 兼容本端早期写法
      'matches',
      'not',
      'has',
      'eq',
      'gt',
      'lt',
    ];

    final found = <_JsoupPseudo>[];
    final rest = StringBuffer();
    var i = 0;

    while (i < selector.length) {
      if (selector[i] == ':') {
        var handled = false;
        for (final name in names) {
          final prefix = ':$name(';
          if (!selector.startsWith(prefix, i)) continue;

          // 找到与 '(' 配对的 ')'（考虑嵌套括号）
          final open = i + prefix.length - 1;
          var depth = 0;
          var j = open;
          while (j < selector.length) {
            final ch = selector[j];
            if (ch == '(') {
              depth++;
            } else if (ch == ')') {
              depth--;
              if (depth == 0) break;
            }
            j++;
          }
          if (j >= selector.length) break; // 括号不配对，交给底层库报错

          found.add(_JsoupPseudo(name, _unquote(selector.substring(open + 1, j))));
          i = j + 1;
          handled = true;
          break;
        }
        if (handled) continue;
      }
      rest.write(selector[i]);
      i++;
    }

    // 同时对剩余的标准选择器补属性引号（三条查询路径都经过这里）
    return (_normalizeAttrQuotes(rest.toString().trim()), found);
  }

  /// 给未加引号的属性值补上引号
  ///
  /// 底层选择器库要求含特殊字符的属性值必须加引号，
  /// 例如 `a[href*=b.com]` 会抛 FormatException，写成
  /// `a[href*="b.com"]` 才合法。原项目（JSoup）对未加引号的写法更宽容，
  /// 故这里自动补引号以对齐。
  ///
  /// 只处理含 `[A-Za-z0-9_-]` 之外字符的值，纯单词值保持原样；
  /// 无 `=` 的选择器（如 `[href]`、`[0]`）不受影响。
  static String _normalizeAttrQuotes(String selector) {
    if (!selector.contains('[') || !selector.contains('=')) return selector;
    return selector.replaceAllMapped(
      // 注意：字符类里不写引号，因为 Dart 原始字符串无法转义引号；
      // 是否已有引号在下面单独判断。
      RegExp(r'\[\s*@?([\w\-:]+)\s*([*^$~|]?=)\s*([^\[\]]+?)\s*\]'),
      (m) {
        final name = m.group(1)!;
        final op = m.group(2)!;
        final raw = m.group(3)!.trim();

        // 已加引号则保持原样
        if (raw.length >= 2 &&
            ((raw.startsWith('"') && raw.endsWith('"')) ||
                (raw.startsWith('`') && raw.endsWith('`')))) {
          return '[$name$op$raw]';
        }
        // 已用单引号包裹（此处无法直接写单引号判断，按首字符码点比较）
        if (raw.length >= 2 &&
            raw.codeUnitAt(0) == 39 &&
            raw.codeUnitAt(raw.length - 1) == 39) {
          return '[$name$op$raw]';
        }

        final needsQuote = RegExp(r'[^A-Za-z0-9_\-]').hasMatch(raw);
        final value = needsQuote ? '"$raw"' : raw;
        return '[$name$op$value]';
      },
    );
  }

  /// 去除参数两侧的引号
  static String _unquote(String s) {
    final t = s.trim();
    if (t.length >= 2) {
      final first = t[0];
      final last = t[t.length - 1];
      if ((first == '"' && last == '"') || (first == "'" && last == "'")) {
        return t.substring(1, t.length - 1);
      }
    }
    return t;
  }

  /// 按 JSoup 伪选择器语义过滤元素
  ///
  /// 说明：这里是对**最终候选集**做筛选。常见写法（伪选择器位于末尾，
  /// 如 `p:contains(正文)`、`li:eq(0)`）行为与 JSoup 一致；
  /// 若伪选择器出现在中间且用于结构定位（如 `div:has(p) > a`），
  /// 语义会退化为先取 `div > a` 再筛选，与 JSoup 略有差异。
  static List<html.Element> _applyJsoupPseudo(
    List<html.Element> elements,
    List<_JsoupPseudo> pseudoList,
  ) {
    if (pseudoList.isEmpty) return elements;

    var result = elements;
    for (final p in pseudoList) {
      final arg = p.arg;
      switch (p.name) {
        // 对齐 jsoup：这三个判的是 `element.elementSiblingIndex()`
        // （**在父节点的子元素中的序号**），不是候选集里的下标。
        // 多数写法（同级列表，如 `li:eq(0)`）两者一致；
        // 匹配到的元素分属不同父节点时，用候选集下标会静默选错。
        //
        // 负索引是 jsoup 没有的能力（`:eq(-1)` 在 jsoup 里恒为空），
        // 本端按「末位倒数」保留，属于本端多支持，不影响 n >= 0 的对齐。
        case 'eq':
          final n = int.tryParse(arg);
          if (n == null) break;
          result = result.where((e) {
            final siblings = _siblingElements(e);
            final idx = n < 0 ? siblings.length + n : n;
            return idx >= 0 && idx < siblings.length && siblings[idx] == e;
          }).toList();
        case 'gt':
          final n = int.tryParse(arg);
          if (n == null) break;
          result =
              result.where((e) => _siblingElementIndex(e) > n).toList();
        case 'lt':
          final n = int.tryParse(arg);
          if (n == null) break;
          result =
              result.where((e) => _siblingElementIndex(e) < n).toList();
        // jsoup 的 ContainsText / ContainsOwnText / ContainsData 判据都是
        // `xxx.toLowerCase().contains(searchText.toLowerCase())`
        // ——**大小写不敏感**（Evaluator.ContainsText 等）。
        case 'contains':
          result = result
              .where((e) => e.text.toLowerCase().contains(arg.toLowerCase()))
              .toList();
        case 'containsOwn':
          result = result
              .where(
                (e) => _ownTextOf(e).toLowerCase().contains(arg.toLowerCase()),
              )
              .toList();
        case 'containsData':
          result = result
              .where((e) => _dataOf(e).toLowerCase().contains(arg.toLowerCase()))
              .toList();
        case 'matches':
          final re = _tryRegExp(arg);
          if (re == null) break;
          result = result.where((e) => re.hasMatch(e.text)).toList();
        case 'matchOwn':
        case 'matchesOwn':
          final re = _tryRegExp(arg);
          if (re == null) break;
          result = result.where((e) => re.hasMatch(_ownTextOf(e))).toList();
        case 'not':
          if (arg.isEmpty) break;
          result = result.where((e) => !_elementMatches(e, arg)).toList();
        case 'has':
          if (arg.isEmpty) break;
          result = result.where((e) {
            try {
              return e.querySelectorAll(arg).isNotEmpty;
            } catch (_) {
              return false;
            }
          }).toList();
      }
    }
    return result;
  }

  /// 尝试构造正则，非法时返回 null（避免规则里的非法正则导致整条规则失败）
  static RegExp? _tryRegExp(String pattern) {
    return JavaRegex.tryCompile(pattern);
  }

  /// 对应 jsoup `Element.data()`：元素下所有 data 节点（script / style 里的
  /// 文本也算是 data）拼接。`:containsData` 用它作判据。
  static String _dataOf(html.Element e) {
    final sb = StringBuffer();
    for (final node in e.nodes) {
      if (node is html.Text) {
        sb.write(node.data);
      }
    }
    return sb.toString();
  }

  /// 父节点的**子元素**列表（对应 jsoup `Element.parent().children()`）
  ///
  /// `elementSiblingIndex()` 就是这个列表里的下标。
  static List<html.Element> _siblingElements(html.Element e) {
    final parent = e.parent;
    if (parent == null) return <html.Element>[];
    return parent.children;
  }

  /// 对应 jsoup `Element.elementSiblingIndex()`
  ///
  /// jsoup 在没有父节点时返回 0；本端返回 0 保持一致。
  static int _siblingElementIndex(html.Element e) {
    final siblings = _siblingElements(e);
    if (siblings.isEmpty) return 0;
    final i = siblings.indexOf(e);
    return i < 0 ? 0 : i;
  }

  /// 判断元素自身是否匹配 [selector]（供 `:not()` 使用）
  ///
  /// package:html 没有 `Element.matches()`，改为在父节点上跑一次选择器再比对
  /// 引用。jsoup 的 `Not` 判据是 `!eval.matches(root, element)`，语义一致。
  static bool _elementMatches(html.Element e, String selector) {
    final parent = e.parent;
    if (parent == null) return false;
    try {
      return parent.querySelectorAll(selector).contains(e);
    } catch (_) {
      return false;
    }
  }

  /// 元素直属文本（不含子元素文本）——对齐 jsoup `Element.ownText()`
  ///
  /// jsoup 的实现是
  /// ```java
  /// public String ownText() {
  ///     StringBuilder sb = new StringBuilder();
  ///     ownText(sb);
  ///     return sb.toString().trim();
  /// }
  /// void ownText(StringBuilder accum) {
  ///     for (Node child : childNodes) {
  ///         if (child instanceof TextNode) appendNormalisedText(accum, (TextNode) child);
  ///         else if (child instanceof Element) appendWhitespaceIfBr((Element) child, accum);
  ///     }
  /// }
  /// ```
  /// 三个必须对齐的点：
  /// 1. 文本节点是**直接拼接**、中间不加分隔符。本端早期用空格 `join`，
  ///    于是 `<p>第1章<span>·</span>标题</p>` 会多出一个空格
  ///    （jsoup 是 `第1章标题`）。
  /// 2. `<br>` 元素补一个空格（`appendWhitespaceIfBr`）。
  /// 3. 每段文本做 jsoup 的空白归一化（连续空白压成一个空格；累加器已以空白
  ///    结尾时跳过本段开头的空白），最后整体 `trim()`。
  ///
  /// 本方法同时供 `@ownText`、`text.xxx` 选择器与 `:containsOwn()` 伪类使用，
  /// 保证三处语义一致。
  static String _ownTextOf(html.Element e) {
    final sb = StringBuffer();
    for (final node in e.nodes) {
      if (node is html.Text) {
        _appendNormalisedWhitespace(sb, node.text, _lastCharIsWhitespace(sb));
      } else if (node is html.Element) {
        if (node.localName == 'br' && !_lastCharIsWhitespace(sb)) {
          sb.write(' ');
        }
      }
    }
    return sb.toString().trim();
  }

  static bool _lastCharIsWhitespace(StringBuffer sb) {
    if (sb.isEmpty) return false;
    return _isWhitespace(sb.toString().codeUnitAt(sb.length - 1));
  }

  static bool _isWhitespace(int c) =>
      c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0C || c == 0x0D;

  /// 对应 jsoup `StringUtil.appendNormalisedWhitespace`
  static void _appendNormalisedWhitespace(
    StringBuffer sb,
    String text,
    bool stripLeading,
  ) {
    var lastWasWhite = false;
    var reachedNonWhite = false;
    for (final rune in text.runes) {
      if (_isWhitespace(rune)) {
        if ((stripLeading && !reachedNonWhite) || lastWasWhite) continue;
        sb.write(' ');
        lastWasWhite = true;
      } else {
        sb.writeCharCode(rune);
        lastWasWhite = false;
        reachedNonWhite = true;
      }
    }
  }
  
  /// 获取元素列表
  ///
  /// 对齐原项目 AnalyzeByJSoup.getElements()：
  /// - CSS模式：直接使用CSS选择器
  /// - 非CSS模式：使用@分割规则，递归调用getElements实现多级选择器
  ///
  /// [cssMode] 当从 AnalyzeRule 的 Default 模式调用时为 true，
  /// 表示规则应作为 CSS 选择器处理（对齐原项目 JSoup.select() 行为）
  List<html.Element>? getElements(String selector, {bool cssMode = false}) {
    if (selector.isEmpty) return null;

    final sourceRule = SourceRule(selector);
    final ruleAnalyzer = RuleAnalyzer(sourceRule.elementsRule);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);

    final elementsList = <List<html.Element>>[];

    if (sourceRule.isCss || cssMode) {
      // CSS模式：直接使用CSS选择器
      for (final ruleStr in rules) {
        final temp = _getResult(ruleStr);
        if (temp != null && temp.isNotEmpty) {
          elementsList.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
    } else {
      // 非CSS模式：使用@分割规则，递归调用getElements（对齐原项目核心逻辑）
      for (final ruleStr in rules) {
        final rsRule = RuleAnalyzer(ruleStr);
        rsRule.trim(); // 修剪前置的"@"或空白符
        final rs = rsRule.splitRule(['@']);

        List<html.Element> el;
        if (rs.length > 1) {
          // 多级@分割：递归调用getElements
          el = [_element ?? _document!.documentElement!];
          for (final rl in rs) {
            final es = <html.Element>[];
            for (final et in el) {
              // 对每个元素递归调用getElementsWithElement
              final subResult = getElementsWithElement(et, rl);
              if (subResult != null) {
                es.addAll(subResult);
              }
            }
            el = es;
          }
        } else {
          // 单级规则：使用ElementsSingle处理
          el = ElementsSingle().getElementsSingle(
            _element ?? _document!.documentElement!,
            ruleStr,
          );
        }

        if (el.isNotEmpty) {
          elementsList.add(el);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
    }

    if (elementsList.isEmpty) return [];

    final elements = <html.Element>[];
    if (ruleAnalyzer.elementsType == '%%') {
      // 交错合并
      for (var i = 0; i < elementsList[0].length; i++) {
        for (final temp in elementsList) {
          if (i < temp.length) {
            elements.add(temp[i]);
          }
        }
      }
    } else {
      // 顺序合并
      for (final temp in elementsList) {
        elements.addAll(temp);
      }
    }

    return elements;
  }

  /// 对指定元素获取子元素列表（递归用，对应原项目 private fun getElements(temp: Element?, rule: String)）
  ///
  /// [temp] 当前元素
  /// [rule] 规则字符串
  List<html.Element>? getElementsWithElement(html.Element temp, String rule) {
    if (rule.isEmpty) return null;

    final sourceRule = SourceRule(rule);
    final ruleAnalyzer = RuleAnalyzer(sourceRule.elementsRule);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);

    final elementsList = <List<html.Element>>[];

    if (sourceRule.isCss) {
      // CSS模式（同样需剥离 JSoup 伪选择器，否则底层库会抛 UnimplementedError）
      for (final ruleStr in rules) {
        final (base, pseudoList) = _extractJsoupPseudo(ruleStr);
        List<html.Element> tempS;
        if (base.isEmpty) {
          tempS = temp.querySelectorAll('*').toList();
        } else {
          try {
            tempS = temp.querySelectorAll(base).toList();
          } catch (e) {
            tempS = temp.querySelectorAll('*').toList();
          }
        }
        tempS = _applyJsoupPseudo(tempS, pseudoList);
        if (tempS.isNotEmpty) {
          elementsList.add(tempS);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
    } else {
      // 非CSS模式：@分割递归（对齐原项目逻辑）
      for (final ruleStr in rules) {
        final rsRule = RuleAnalyzer(ruleStr);
        rsRule.trim();
        final rs = rsRule.splitRule(['@']);

        List<html.Element> el;
        if (rs.length > 1) {
          // 多级@分割：递归
          el = [temp];
          for (final rl in rs) {
            final es = <html.Element>[];
            for (final et in el) {
              final subResult = getElementsWithElement(et, rl);
              if (subResult != null) {
                es.addAll(subResult);
              }
            }
            el = es;
          }
        } else {
          // 单级规则：使用ElementsSingle
          el = ElementsSingle().getElementsSingle(temp, ruleStr);
        }

        if (el.isNotEmpty) {
          elementsList.add(el);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
    }

    if (elementsList.isEmpty) return [];

    final elements = <html.Element>[];
    if (ruleAnalyzer.elementsType == '%%') {
      for (var i = 0; i < elementsList[0].length; i++) {
        for (final es in elementsList) {
          if (i < es.length) {
            elements.add(es[i]);
          }
        }
      }
    } else {
      for (final es in elementsList) {
        elements.addAll(es);
      }
    }

    return elements;
  }
  
  /// 获取文本列表
  ///
  /// 对齐原项目 AnalyzeByJSoup.getStringList()：
  /// - CSS模式：使用CSS选择器 + @属性名
  /// - 非CSS模式：使用@分割规则，逐级选择元素，最后提取属性
  ///
  /// [cssMode] 当从 AnalyzeRule 的 Default 模式调用时为 true
  List<String> getStringList(String selector, {bool cssMode = false}) {
    final result = <String>[];
    final split = _splitSelector(selector);
    final rules = split.rules;

    final results = <List<String>>[];

    for (final ruleStr in rules) {
      List<String>? temp;

      if (split.isCss || cssMode) {
        // CSS模式：使用CSS选择器 + @属性名
        final lastIndex = ruleStr.lastIndexOf('@');
        if (lastIndex > 0) {
          final cssSelector = ruleStr.substring(0, lastIndex);
          final attr = ruleStr.substring(lastIndex + 1);
          final elements = _getResult(cssSelector);
          if (elements != null && elements.isNotEmpty) {
            temp = _getResultLast(elements, attr);
          }
        } else {
          final elements = _getResult(ruleStr);
          if (elements != null) {
            temp = elements.map((e) => e.text.trim()).where((t) => t.isNotEmpty).toList();
          }
        }
      } else {
        // 非CSS模式：使用@分割规则，逐级选择（对齐原项目 getResultList）
        temp = _getResultList(ruleStr);
      }

      if (temp != null && temp.isNotEmpty) {
        results.add(temp);
        if (split.elementsType == '||') {
          break;
        }
      }
    }

    if (results.isEmpty) return [];

    if (split.elementsType == '%%') {
      // 交错合并
      for (var i = 0; i < results[0].length; i++) {
        for (final temp in results) {
          if (i < temp.length) {
            result.add(temp[i]);
          }
        }
      }
    } else {
      // 顺序合并
      for (final temp in results) {
        result.addAll(temp);
      }
    }

    return result;
  }

  /// 非CSS模式获取文本列表（对应原项目 getResultList）
  ///
  /// 使用@分割规则，逐级选择元素，最后提取属性
  List<String>? _getResultList(String ruleStr) {
    if (ruleStr.isEmpty) return null;

    var elements = <html.Element>[];
    final rootElement = _element ?? _document?.documentElement;
    if (rootElement == null) return null;
    elements.add(rootElement);

    final rule = RuleAnalyzer(ruleStr);
    rule.trim(); // 修剪前置的"@"或空白符
    final rules = rule.splitRule(['@']);

    final last = rules.length - 1;
    for (var i = 0; i < last; i++) {
      final es = <html.Element>[];
      for (final elt in elements) {
        es.addAll(ElementsSingle().getElementsSingle(elt, rules[i]));
      }
      elements = es;
    }

    if (elements.isEmpty) return null;
    return _getResultLast(elements, rules[last]);
  }

  /// 根据最后一个规则获取内容（对应原项目 getResultLast）
  List<String> _getResultLast(List<html.Element> elements, String lastRule) {
    final textS = <String>[];
    switch (lastRule.toLowerCase()) {
      case 'text':
        for (final element in elements) {
          final text = element.text.trim();
          if (text.isNotEmpty) {
            textS.add(text);
          }
        }

      case 'textnodes':
        for (final element in elements) {
          final tn = <String>[];
          for (final node in element.nodes) {
            if (node is html.Text) {
              final text = node.text.trim();
              if (text.isNotEmpty) {
                tn.add(text);
              }
            }
          }
          if (tn.isNotEmpty) {
            textS.add(tn.join('\n'));
          }
        }

      case 'owntext':
        for (final element in elements) {
          // 走 _ownTextOf（jsoup ownText 语义），不再自己拼
          final text = _ownTextOf(element);
          if (text.isNotEmpty) {
            textS.add(text);
          }
        }

      // 对齐上游 AnalyzeByJSoup.kt:255-264：
      // html/all 都是「整个 Elements 拼成一条」，不是逐元素多条。
      // 逐元素 add 会让 getString 多出分隔换行、getStringList 条数翻倍，
      // 进而影响 $N 回引与列表下标。
      case 'html':
        for (final element in elements) {
          element.querySelectorAll('script').forEach((el) => el.remove());
          element.querySelectorAll('style').forEach((el) => el.remove());
        }
        final htmlStr = elements.map((e) => e.outerHtml).join('');
        if (htmlStr.isNotEmpty) {
          textS.add(htmlStr);
        }

      case 'all':
        final allStr = elements.map((e) => e.outerHtml).join('');
        if (allStr.isNotEmpty) {
          textS.add(allStr);
        }

      default:
        for (final element in elements) {
          final url = element.attributes[lastRule] ?? '';
          if (url.isEmpty || textS.contains(url)) continue;
          textS.add(url);
        }
    }
    return textS;
  }
  
  /// 获取单个字符串
  ///
  /// 对齐原项目 AnalyzeByJSoup.getString()：
  /// 直接调用 getStringList 并合并结果
  String? getString(String rule, {bool cssMode = false}) {
    if (rule.isEmpty) return null;
    final list = getStringList(rule, cssMode: cssMode);
    if (list.isEmpty) return null;
    if (list.length == 1) return list.first;
    return list.join('\n');
  }
  
  /// 获取一个字符串（只取第一个结果）
  /// 对齐原项目 AnalyzeByJSoup.getString0()
  /// 在 isUrl 模式下使用，避免多结果拼接导致URL错误
  String getString0(String rule, {bool cssMode = false}) {
    final list = getStringList(rule, cssMode: cssMode);
    if (list.isEmpty) return '';
    return list[0];
  }
  
  /// 获取属性值
  String? getAttr(String selector, String attr) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    return elements.first.attributes[attr];
  }

  /// 获取HTML内容
  String? getHtml(String selector) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    return elements.map((e) => e.outerHtml).join('\n');
  }

  /// 获取内部HTML
  String? getInnerHtml(String selector) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    return elements.map((e) => e.innerHtml).join('\n');
  }

  /// 获取文本节点内容
  String? getTextNodes(String selector) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    
    final textNodes = <String>[];
    for (final element in elements) {
      for (final node in element.nodes) {
        if (node is html.Text) {
          final text = node.text.trim();
          if (text.isNotEmpty) {
            textNodes.add(text);
          }
        }
      }
    }
    
    return textNodes.isEmpty ? null : textNodes.join('\n');
  }

  /// 获取直属文本内容（不含子元素）
  String? getOwnText(String selector) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    
    final ownTexts = <String>[];
    for (final element in elements) {
      // 与 @ownText / text.xxx 共用同一份 ownText 语义（jsoup Element.ownText）
      final text = _ownTextOf(element);
      if (text.isNotEmpty) {
        ownTexts.add(text);
      }
    }
    
    return ownTexts.isEmpty ? null : ownTexts.join('\n');
  }

  /// 获取清理后的HTML（移除script和style标签）
  String? getCleanHtml(String selector) {
    final elements = getElements(selector, cssMode: true);
    if (elements == null || elements.isEmpty) return null;
    
    // 克隆元素以避免修改原始DOM
    final clonedElements = elements.map((e) => _cloneElement(e)).toList();
    
    // 移除script和style标签
    for (final element in clonedElements) {
      element.querySelectorAll('script, style').forEach((el) => el.remove());
    }
    
    return clonedElements.map((e) => e.outerHtml).join('\n');
  }

  /// 克隆元素
  html.Element _cloneElement(html.Element element) {
    final clone = html.Element.tag(element.localName);
    clone.attributes.addAll(element.attributes);
    for (final node in element.nodes) {
      if (node is html.Element) {
        clone.children.add(_cloneElement(node));
      } else if (node is html.Text) {
        clone.append(node.clone(true));
      }
    }
    return clone;
  }
}

/// 索引区间（对应原项目 `Triple<Int?, Int?, Int>`）
///
/// 用于表示 `[start:end:step]` 格式的区间索引：
/// - [start] 区间左端，null 表示省略（默认 0）
/// - [end] 区间右端，null 表示省略（默认 len - 1）
/// - [step] 步长，可为负数（用于列表反向）
class _IndexTriple {
  final int? start;
  final int? end;
  final int step;

  _IndexTriple(this.start, this.end, this.step);
}

/// 索引筛选器
///
/// 对齐原项目 AnalyzeByJSoup.kt 的 ElementsSingle：
/// 1. 支持阅读原有写法，':'分隔索引，!或.表示筛选方式，索引可为负数
///    例如 tag.div.-1:10:2 或 tag.div!0:3
/// 2. 支持与jsonPath类似的[]索引写法
///    格式形如 [it,it，。。。] 或 [!it,it，。。。] 其中[!开头表示筛选方式为排除
///    区间格式为 start:end 或 start:end:step，其中start为0可省略，end为-1可省略
///    索引，区间两端及间隔都支持负数
///    例如 tag.div[-1, 3:-2:-10, 2]
///    特殊用法 tag.div[-1:0] 可在任意地方让列表反向
class ElementsSingle {
  String split = '.';
  String beforeRule = '';
  List<int> indexDefault = [];
  List<dynamic> indexes = [];

  /// 获取Elements按照一个规则
  ///
  /// 对齐原项目 AnalyzeByJSoup.kt ElementsSingle.getElementsSingle()
  List<html.Element> getElementsSingle(html.Element temp, String rule) {
    findIndexSet(rule); // 执行索引列表处理器

    /// 获取所有元素
    var elements = beforeRule.isEmpty
        ? temp.children.toList() // 允许索引直接作为根元素，此时前置规则为空，效果与children相同
        : _selectElements(temp, beforeRule);

    final len = elements.length;
    final lastIndex =
        indexDefault.isNotEmpty ? indexDefault.length - 1 : indexes.length - 1;
    final indexSet = <int>{};

    /// 获取无重且不越界的索引集合
    if (indexes.isEmpty) {
      for (var ix = lastIndex; ix >= 0; ix--) {
        // indexes为空，表明是非[]式索引，集合是逆向遍历插入的，所以这里也逆向遍历，好还原顺序
        if (ix < indexDefault.length) {
          final it = indexDefault[ix];
          if (it >= 0 && it < len) {
            indexSet.add(it); // 将正数不越界的索引添加到集合
          } else if (it < 0 && len >= -it) {
            indexSet.add(it + len); // 将负数不越界的索引添加到集合
          }
        }
      }
    } else {
      for (var ix = lastIndex; ix >= 0; ix--) {
        // indexes不空，表明是[]式索引，集合是逆向遍历插入的，所以这里也逆向遍历，好还原顺序
        if (ix >= indexes.length) continue;

        if (indexes[ix] is _IndexTriple) {
          // 区间（对应原项目 Triple<Int?, Int?, Int>）
          final triple = indexes[ix] as _IndexTriple;
          var start = triple.start ?? 0; // 左端省略表示0
          if (start < 0) start += len; // 将负索引转正

          var end = triple.end ?? (len - 1); // 右端省略表示 len - 1
          if (end < 0) end += len; // 将负索引转正

          if ((start < 0 && end < 0) || (start >= len && end >= len)) {
            // start 和 end 同侧左右端越界，无效索引
            continue;
          }

          if (start >= len) {
            start = len - 1; // 右端越界，设置为最大索引
          } else if (start < 0) {
            start = 0; // 左端越界，设置为最小索引
          }

          if (end >= len) {
            end = len - 1; // 右端越界，设置为最大索引
          } else if (end < 0) {
            end = 0; // 左端越界，设置为最小索引
          }

          if (start == end || triple.step >= len) {
            // 两端相同，区间里只有一个数。或间隔过大，区间实际上仅有首位
            indexSet.add(start);
            continue;
          }

          // 最小正数间隔为1
          final step = triple.step > 0
              ? triple.step
              : (-triple.step < len ? triple.step + len : 1);

          // 将区间展开到集合中，允许列表反向
          if (end > start) {
            for (var i = start; i <= end; i += step) {
              indexSet.add(i);
            }
          } else {
            for (var i = start; i >= end; i -= step) {
              indexSet.add(i);
            }
          }
        } else {
          // 单个索引
          final it = indexes[ix] as int;
          if (it >= 0 && it < len) {
            indexSet.add(it); // 将正数不越界的索引添加到集合
          } else if (it < 0 && len >= -it) {
            indexSet.add(it + len); // 将负数不越界的索引添加到集合
          }
        }
      }
    }

    /// 根据索引集合筛选元素
    if (split == '!') {
      // 排除
      final result = <html.Element>[];
      for (var i = 0; i < elements.length; i++) {
        if (!indexSet.contains(i)) {
          result.add(elements[i]);
        }
      }
      return result;
    } else if (split == '.') {
      // 选择
      final result = <html.Element>[];
      for (final pcInt in indexSet) {
        if (pcInt < elements.length) {
          result.add(elements[pcInt]);
        }
      }
      return result;
    } else {
      // split == ' '，无索引，返回所有元素
      return elements;
    }
  }

  /// 解析索引设置
  ///
  /// 对齐原项目 AnalyzeByJSoup.kt ElementsSingle.findIndexSet()：
  /// 使用逆向遍历解析，支持两种格式：
  /// 1. 常规索引写法 [index...]：以 ']' 结尾
  /// 2. 阅读原本写法：使用 '.'、'!'、':' 分隔
  ///
  /// 逆向遍历的原因：为保证查找顺序，区间和单个索引都添加到同一集合，
  /// 集合是逆向遍历插入的，所以解析时也逆向遍历，好还原顺序。
  void findIndexSet(String rule) {
    final rus = rule.trim();

    // 重置
    indexDefault.clear();
    indexes.clear();
    split = '.';
    beforeRule = '';

    if (rus.isEmpty) {
      split = ' ';
      beforeRule = rus;
      return;
    }

    var len = rus.length;
    int? curInt; // 当前数字
    var curMinus = false; // 当前数字是否为负
    final curList = <int?>[]; // 当前数字区间
    var l = ''; // 暂存数字字符串

    final head = rus[rus.length - 1] == ']'; // 是否为常规索引写法

    if (head) {
      // 常规索引写法[index...]
      len--; // 跳过尾部']'

      while (len-- >= 0) {
        // 逆向遍历，可以无前置规则
        if (len < 0) break; // 边界保护，避免越界
        var rl = rus[len]; // 注意：非 final，'!' 后可能修改
        if (rl == ' ') continue; // 跳过空格

        if (_isDigit(rl)) {
          l = rl + l; // 将数值累接入临时字串中，遇到分界符才取出
        } else if (rl == '-') {
          curMinus = true;
        } else {
          curInt = l.isEmpty
              ? null
              : (curMinus ? -int.parse(l) : int.parse(l)); // 当前数字

          if (rl == ':') {
            curList.add(curInt); // 区间右端或区间间隔
          } else {
            // 为保证查找顺序，区间和单个索引都添加到同一集合
            if (curList.isEmpty) {
              if (curInt == null) break; // 是jsoup选择器而非索引列表，跳出
              indexes.add(curInt);
            } else {
              // 列表最后压入的是区间右端，若列表有两位则最先压入的是间隔
              indexes.add(_IndexTriple(
                curInt,
                curList.last,
                curList.length == 2 ? (curList.first ?? 1) : 1,
              ));
              curList.clear(); // 重置临时列表，避免影响到下个区间的处理
            }

            if (rl == '!') {
              split = '!';
              // 跳过所有空格（对应原项目 do { rl = rus[--len] } while (len > 0 && rl == ' ')）
              do {
                len--;
                if (len < 0) break; // 边界保护，避免越界
                rl = rus[len];
              } while (len > 0 && rl == ' ');
            }

            if (rl == '[') {
              beforeRule = rus.substring(0, len); // 遇到索引边界，返回结果
              return;
            }

            if (rl != ',') break; // 非索引结构，跳出
          }

          l = ''; // 清空
          curMinus = false; // 重置
        }
      }
    } else {
      // 阅读原本写法，逆向遍历，可以无前置规则
      while (len-- >= 0) {
        if (len < 0) break; // 边界保护，避免越界
        final rl = rus[len];
        if (rl == ' ') continue; // 跳过空格

        if (_isDigit(rl)) {
          l = rl + l; // 将数值累接入临时字串中，遇到分界符才取出
        } else if (rl == '-') {
          curMinus = true;
        } else {
          if (rl == '!' || rl == '.' || rl == ':') {
            // 分隔符或起始符
            indexDefault.add(
              curMinus ? -int.parse(l) : int.parse(l),
            ); // 当前数字追加到列表

            if (rl != ':') {
              // rl == '!' || rl == '.'
              split = rl;
              beforeRule = rus.substring(0, len);
              return;
            }
          } else {
            break; // 非索引结构，跳出循环
          }

          l = ''; // 清空
          curMinus = false; // 重置
        }
      }
    }

    split = ' ';
    beforeRule = rus;
  }

  /// 判断字符是否为数字
  bool _isDigit(String ch) {
    final code = ch.codeUnitAt(0);
    return code >= 48 && code <= 57; // '0'..'9'
  }

  /// 根据选择器获取元素
  /// 对齐原项目 ElementsSingle.getElementsSingle 中的 when(rules[0]) 分支
  List<html.Element> _selectElements(html.Element temp, String selector) {
    // 对齐原项目：`val rules = beforeRule.split(".")`，取的是 **rules[1]**
    // ——即前缀后的**第一个点分段**。所以 `class.a.b` 在原项目里是 `a`
    //（不是 `a.b`）。本端早期用 `substring(prefix)` 取了剩下的整串。
    String seg(int prefixLength) {
      final rest = selector.substring(prefixLength);
      final i = rest.indexOf('.');
      return i < 0 ? rest : rest.substring(0, i);
    }

    if (selector == 'children' || selector.startsWith('children.')) {
      return temp.children.toList();
    } else if (selector.startsWith('class.')) {
      final className = seg(6); // 'class.'.length
      return temp.querySelectorAll('.$className').toList();
    } else if (selector.startsWith('tag.')) {
      final tagName = seg(4); // 'tag.'.length
      return temp.querySelectorAll(tagName).toList();
    } else if (selector.startsWith('id.')) {
      // 对齐原项目 `Collector.collect(Evaluator.Id(rules[1]), temp)`：
      // NodeTraversor 从 root 开始，所以**包含 temp 自身**，且 id 重复时
      // 会有多个结果。本端早期用 querySelector('#id')——不含根元素、最多一个。
      final id = seg(3); // 'id.'.length
      final found = <html.Element>[];
      void walk(html.Element el) {
        if (el.id == id) found.add(el);
        for (final child in el.children) {
          walk(child);
        }
      }

      walk(temp);
      return found;
    } else if (selector.startsWith('text.')) {
      // 对齐原项目: "text" -> temp.getElementsContainingOwnText(rules[1])
      // 查找包含指定文本的元素（仅匹配元素自身直接文本，不含子元素文本）
      final searchText = seg(5); // 'text.'.length
      return _getElementsContainingOwnText(temp, searchText);
    } else {
      // 剥离 JSoup 伪选择器后再查询，否则底层库遇到 :contains() 等会抛异常
      final (base, pseudoList) = AnalyzeByJSoup._extractJsoupPseudo(selector);
      List<html.Element> els;
      if (base.isEmpty) {
        els = temp.querySelectorAll('*').toList();
      } else {
        try {
          els = temp.querySelectorAll(base).toList();
        } catch (e) {
          // 对齐原项目：解析不了就**没有结果**，不要退化成「取全部元素」。
          //
          // 早期这里兜底 `querySelectorAll('*')`，后果是：书源写了本端不支持的
          // jsoup 伪类（`:first-of-type`、`:only-child`、`:empty` 等）时，
          // 伪类被留在 base 里交给底层库 -> 抛异常 -> 返回**整个文档**且不过滤，
          // 比返回空难排查得多。
          //
          // 注意 `base.isEmpty` 那条分支是**有意**取全部（规则只有伪类、
          // 没有基础选择器，如 `:contains(正文)`），不要一起改掉。
          els = <html.Element>[];
        }
      }
      return AnalyzeByJSoup._applyJsoupPseudo(els, pseudoList);
    }
  }

  /// 获取包含指定文本的元素（对应原项目 Element.getElementsContainingOwnText）
  ///
  /// 仅匹配元素自身的直接文本内容，不包含子元素的文本。
  ///
  /// 对齐 jsoup `Evaluator.ContainsOwnText.matches`：
  /// `element.ownText().toLowerCase().contains(searchText.toLowerCase())`
  /// ——**大小写不敏感**。早期写成大小写敏感，`text.Chapter` 这类规则会匹配不到。
  List<html.Element> _getElementsContainingOwnText(html.Element root, String searchText) {
    final result = <html.Element>[];
    _collectElementsContainingOwnText(root, searchText, result);
    return result;
  }

  /// 递归收集包含指定文本的元素
  void _collectElementsContainingOwnText(
    html.Element element,
    String searchText,
    List<html.Element> result,
  ) {
    // 获取元素自身的直接文本（不含子元素文本）
    final ownText = AnalyzeByJSoup._ownTextOf(element);

    // 对齐 jsoup ContainsOwnText：两端都转小写再 contains（大小写不敏感）
    if (ownText.toLowerCase().contains(searchText.toLowerCase())) {
      result.add(element);
    }

    // 递归检查子元素
    for (final child in element.children) {
      _collectElementsContainingOwnText(child, searchText, result);
    }
  }
}

/// 书源规则类
class SourceRule {
  bool isCss = false;
  String elementsRule;

  SourceRule(String ruleStr) : elementsRule = ruleStr {
    if (ruleStr.toLowerCase().startsWith('@css:')) {
      isCss = true;
      elementsRule = ruleStr.substring(5).trim();
    }
  }
}

/// 一个 JSoup 专有伪类函数（如 `:contains(正文)`）
///
/// 这些不是标准 CSS，底层选择器库不支持，需由本项目自行处理。
class _JsoupPseudo {
  /// 伪类名称（不含冒号）
  final String name;

  /// 括号内的参数（已去除两侧引号）
  final String arg;

  _JsoupPseudo(this.name, this.arg);
}