/// XPath解析器
/// 
/// 使用xml包的XPath扩展来解析HTML/XML文档
library;

import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as parser;
import 'package:xml/xml.dart' as xml;
import 'package:xml/xpath.dart';
import './rule_analyzer.dart';

/// XPath解析结果
class XPathResult {
  final List<xml.XmlNode> nodes;
  
  XPathResult(this.nodes);
  
  /// 获取文本内容列表
  List<String> getTextList() {
    return nodes.map((node) {
      if (node is xml.XmlElement) {
        return node.innerText.trim();
      } else if (node is xml.XmlText) {
        return node.value.trim();
      }
      return '';
    }).where((t) => t.isNotEmpty).toList();
  }
  
  /// 获取单个文本内容
  String? getText() {
    final texts = getTextList();
    if (texts.isEmpty) return null;
    return texts.join('\n');
  }
  
  /// 获取属性值
  String? getAttribute(String attr) {
    if (nodes.isEmpty || nodes.first is! xml.XmlElement) return null;
    return (nodes.first as xml.XmlElement).getAttribute(attr);
  }
  
  /// 获取元素列表
  List<xml.XmlElement> getElements() {
    return nodes.whereType<xml.XmlElement>().toList();
  }
}

/// XPath解析器
class AnalyzeByXPath {
  xml.XmlDocument? _document;
  xml.XmlElement? _element;
  
  /// 构造函数
  /// 
  /// [doc] 可以是String、html.Document或html.Element
  AnalyzeByXPath(dynamic doc) {
    _parse(doc);
  }
  
  /// 解析文档
  void _parse(dynamic doc) {
    if (doc is String) {
      _document = _strToDocument(doc);
    } else if (doc is html.Document) {
      _document = _htmlToXml(doc);
    } else if (doc is html.Element) {
      // 从Element创建临时Document
      final tempDoc = html.Document();
      tempDoc.children.add(doc);
      _document = _htmlToXml(tempDoc);
    } else if (doc is xml.XmlDocument) {
      _document = doc;
    } else if (doc is xml.XmlElement) {
      _element = doc;
    }
  }
  
  /// 字符串转XML Document
  xml.XmlDocument _strToDocument(String htmlStr) {
    var html1 = htmlStr;
    
    // 补全HTML结构
    if (html1.endsWith('</td>')) {
      html1 = '<tr>$html1</tr>';
    }
    if (html1.endsWith('</tr>') || html1.endsWith('</tbody>')) {
      html1 = '<table>$html1</table>';
    }
    
    try {
      // 尝试XML解析
      if (html1.trim().toLowerCase().startsWith('<?xml')) {
        return xml.XmlDocument.parse(html1);
      }
    } catch (e) {
      // XML解析失败，使用HTML解析
    }
    
    // HTML解析后转为XML
    final htmlDoc = parser.parse(html1);
    return _htmlToXml(htmlDoc);
  }
  
  /// HTML Document转XML Document
  xml.XmlDocument _htmlToXml(html.Document htmlDoc) {
    final builder = xml.XmlBuilder();
    _convertHtmlToXml(htmlDoc.documentElement!, builder);
    return builder.buildDocument();
  }
  
  /// 递归转换HTML节点到XML
  void _convertHtmlToXml(html.Node node, xml.XmlBuilder builder) {
    if (node is html.Element) {
      builder.element(node.localName!, nest: () {
        // 添加属性
        for (final entry in node.attributes.entries) {
          builder.attribute(entry.key.toString(), entry.value.toString());
        }
        
        // 递归处理子节点
        for (final child in node.nodes) {
          _convertHtmlToXml(child, builder);
        }
      });
    } else if (node is html.Text) {
      final text = node.text.trim();
      if (text.isNotEmpty) {
        builder.text(text);
      }
    }
  }
  
  /// 执行XPath查询
  /// 归一化 XPath
  ///
  /// 底层的 XPath 实现在比较**子元素**与数字时不会自动做数值转换，
  /// 例如 `//book[price>10]` 匹配不到任何节点（实测返回 0）。
  /// 标准做法是显式数值转换：写成 `//book[number(price)>10]` 即可正常匹配。
  ///
  /// 此处自动为「名称 比较运算符 数字」补上 number()。
  /// 函数调用（如 `position()>1`、`last()`）不会被误伤——
  /// 因为其后紧跟 `(` 而非比较运算符。
  static String _normalizeXPath(String xPath) {
    if (!xPath.contains('[')) return xPath;
    // 匹配 [ ... ] 谓词内的 「名称 OP 数字」
    return xPath.replaceAllMapped(
      RegExp(r'\[([^\]]*)\]'),
      (m) {
        final inner = m.group(1)!;
        final fixed = inner.replaceAllMapped(
          RegExp(r'@?([A-Za-z_][\w.\-]*)\s*(>=|<=|>|<)\s*(-?\d+(?:\.\d+)?)'),
          (mm) => 'number(${mm.group(1)!}) ${mm.group(2)!} ${mm.group(3)!}',
        );
        return '[$fixed]';
      },
    );
  }

  Iterable<xml.XmlNode>? _getResult(String xPath) {
    try {
      final normalized = _normalizeXPath(xPath);
      if (_element != null) {
        // 注：xml 的 XPath 支持仍标为实验性，但语法层面是完整的 XPath 3.1 实现。
        // 行为边界由 test/models/analyze_rule/xpath_capability_probe_test.dart 固化，
        // 升级 xml 包时该测试会捕获变化。
        return _element!.xpath(normalized);
      } else if (_document != null) {
        return _document!.xpath(normalized);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 执行XPath求值，返回未经过滤的原始结果序列
  ///
  /// xml 包的 `xpath()` 内部有 `.whereType<XmlNode>()`，会丢弃
  /// `string()` / `count()` 等返回的标量，使这类表达式静默返回空。
  /// `xpathEvaluate()` 不做该过滤，可拿到标量。
  /// 原项目（Java XPath）支持返回标量，此处对齐之。
  XPathSequence? _evaluate(String xPath) {
    try {
      if (_element != null) {
        return _element!.xpathEvaluate(xPath);
      } else if (_document != null) {
        return _document!.xpathEvaluate(xPath);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  /// 剥掉 XPath 结果的包装，露出底层 DOM 节点
  ///
  /// xml 7.x 起 `xpathEvaluate()` 返回的是 XDM 条目（`XPathNode`），
  /// **不再直接是 `xml.XmlNode`**。直接写 `o is xml.XmlNode` 恒为 false，
  /// 于是节点序列会被误判成标量，进而用 `toString()` 拼出整段 XML ——
  /// 表现为 `//h1` 返回 `<h1 ...>书名一</h1><h1 ...>书名二</h1>`，
  /// `//h1/@class` 返回 `class="title"class="title"`。
  ///
  /// 非节点（字符串/数值/布尔等标量）原样返回。
  static Object? _unwrapXPathItem(Object? item) {
    if (item is XPathNode) return item.node;
    return item;
  }

  /// 若XPath结果为标量（非节点），返回其字符串；否则返回 null
  ///
  /// 返回 null 表示"结果含节点或为空"，调用方应继续走原节点逻辑，
  /// 以此保证既有规则的行为完全不变。
  String? _evaluateAsScalar(String xPath) {
    final seq = _evaluate(xPath);
    if (seq == null || seq.isEmpty) return null;
    // 只要含节点，就交回原逻辑处理，避免改变现有行为
    if (seq.any((o) => _unwrapXPathItem(o) is xml.XmlNode)) return null;
    final text = seq.map((o) => o.toString()).join().trim();
    return text.isEmpty ? null : text;
  }
  
  /// 获取元素列表
  List<xml.XmlNode>? getElements(String xPath) {
    if (xPath.isEmpty) return null;
    
    final ruleAnalyzer = RuleAnalyzer(xPath);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      final result = _getResult(rules[0]);
      return result?.toList();
    } else {
      final results = <List<xml.XmlNode>>[];
      for (final rl in rules) {
        final temp = getElements(rl);
        if (temp != null && temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      
      if (results.isEmpty) return [];
      
      final jxNodes = <xml.XmlNode>[];
      if (ruleAnalyzer.elementsType == '%%') {
        // 交错合并
        for (var i = 0; i < results[0].length; i++) {
          for (final temp in results) {
            if (i < temp.length) {
              jxNodes.add(temp[i]);
            }
          }
        }
      } else {
        // 顺序合并
        for (final temp in results) {
          jxNodes.addAll(temp);
        }
      }
      
      return jxNodes;
    }
  }
  
  /// 获取文本列表
  List<String> getStringList(String xPath) {
    final result = <String>[];
    final ruleAnalyzer = RuleAnalyzer(xPath);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      // 同 getString：标量结果直接作为单元素返回
      final scalar = _evaluateAsScalar(xPath);
      if (scalar != null) return [scalar];

      final nodes = _getResult(xPath);
      if (nodes != null) {
        for (final node in nodes) {
          if (node is xml.XmlElement) {
            final text = node.innerText.trim();
            if (text.isNotEmpty) {
              result.add(text);
            }
          } else if (node is xml.XmlText) {
            final text = node.value.trim();
            if (text.isNotEmpty) {
              result.add(text);
            }
          } else if (node is xml.XmlAttribute) {
            // 同 getString：属性取其值
            final text = node.value.trim();
            if (text.isNotEmpty) {
              result.add(text);
            }
          }
        }
      }
      return result;
    } else {
      final results = <List<String>>[];
      for (final rl in rules) {
        final temp = getStringList(rl);
        if (temp.isNotEmpty) {
          results.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      
      if (results.isEmpty) return [];
      
      if (ruleAnalyzer.elementsType == '%%') {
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
    }
    
    return result;
  }
  
  /// 获取单个字符串
  String? getString(String rule) {
    final ruleAnalyzer = RuleAnalyzer(rule);
    final rules = ruleAnalyzer.splitRule(['&&', '||']);
    
    if (rules.length == 1) {
      // 优先按标量取值：对齐原项目对 string()/count() 等的支持。
      // 非标量（节点）结果为 null，继续走下方原有逻辑。
      final scalar = _evaluateAsScalar(rule);
      if (scalar != null) return scalar;

      final nodes = _getResult(rule);
      if (nodes != null && nodes.isNotEmpty) {
        final texts = nodes.map((node) {
          if (node is xml.XmlElement) {
            return node.innerText.trim();
          } else if (node is xml.XmlText) {
            return node.value.trim();
          } else if (node is xml.XmlAttribute) {
            // 对齐原项目：`//a/@href` 这类表达式应取属性值，
            // 此前 XmlAttribute 未处理，会返回空串导致取值失败。
            return node.value.trim();
          }
          return '';
        }).toList();

        // 对齐原项目：原项目是 `getResult(rule)?.map { result.add(it.asString()) }`
        // ——**每个节点都加进去**，空节点会在结果里留下空行。
        // 本端原先多了一道 `.where((t) => t.isNotEmpty)` 过滤，
        // 静默丢掉空节点，行数与原项目不同。
        //
        // 注：各节点的 trim 保留（jsoup/JXNode 的 `asString()` 空白行为未从
        // 源码确认，trim 是无损的呈现细节）。
        if (texts.isNotEmpty) {
          return texts.join('\n');
        }
      }
      return null;
    } else {
      final textList = <String>[];
      for (final rl in rules) {
        final temp = getString(rl.trim());
        if (temp != null && temp.isNotEmpty) {
          textList.add(temp);
          // 对于||操作符，找到第一个非空结果就退出
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
          // 对于&&操作符，继续处理所有规则
        }
      }
      return textList.isEmpty ? null : textList.join('\n');
    }
  }
}
