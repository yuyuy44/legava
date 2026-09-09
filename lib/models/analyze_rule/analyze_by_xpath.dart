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
  ///
  /// 注意：[xml.XmlNode.xpath] 来自 `package:xml/xpath.dart`，在 xml 7.x 中仍被
  /// 标记为 experimental API。本项目为获得 XPath 3.1 能力而依赖它
  /// （版本约束与 dependency_overrides 见 pubspec.yaml 中 xml 相关条目）。
  ///
  /// 升级 xml 时需重点复核此处：若该扩展被移除或签名变更，会在此处直接编译报错
  /// （而非静默降级），配合下面的 try/catch 兜底，风险是可控且可观测的。
  Iterable<xml.XmlNode>? _getResult(String xPath) {
    try {
      if (_element != null) {
        return _element!.xpath(xPath); // ignore: experimental_member_use
      } else if (_document != null) {
        return _document!.xpath(xPath); // ignore: experimental_member_use
      }
      return null;
    } catch (e) {
      return null;
    }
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
      final nodes = _getResult(rule);
      if (nodes != null && nodes.isNotEmpty) {
        final texts = nodes.map((node) {
          if (node is xml.XmlElement) {
            return node.innerText.trim();
          } else if (node is xml.XmlText) {
            return node.value.trim();
          }
          return '';
        }).where((t) => t.isNotEmpty).toList();
        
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
