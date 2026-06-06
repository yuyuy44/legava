/// CSS选择器解析器（JSoup）
/// 
/// 使用html包来解析HTML文档，支持CSS选择器
/// 对齐原项目 AnalyzeByJSoup.kt，支持 XML 解析模式
library;

import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as parser;
import 'package:xml/xml.dart' as xml;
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
      print('[JSoup] XML解析失败，回退到HTML解析: $e');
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
  List<html.Element>? _getResult(String selector) {
    try {
      if (_element != null) {
        return _element!.querySelectorAll(selector).toList();
      } else if (_document != null) {
        return _document!.querySelectorAll(selector).toList();
      }
      return null;
    } catch (e) {
      print('[CSS] Error executing selector "$selector": $e');
      return null;
    }
  }
  
  /// 获取元素列表
  List<html.Element>? getElements(String selector) {
    if (selector.isEmpty) return null;
    
    final ruleAnalyzer = RuleAnalyzer(selector);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      return _getResult(rules[0]);
    } else {
      final results = <List<html.Element>>[];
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
      
      final elements = <html.Element>[];
      if (ruleAnalyzer.elementsType == '%%') {
        // 交错合并
        for (var i = 0; i < results[0].length; i++) {
          for (final temp in results) {
            if (i < temp.length) {
              elements.add(temp[i]);
            }
          }
        }
      } else {
        // 顺序合并
        for (final temp in results) {
          elements.addAll(temp);
        }
      }
      
      return elements;
    }
  }
  
  /// 获取文本列表
  List<String> getStringList(String selector) {
    final result = <String>[];
    final ruleAnalyzer = RuleAnalyzer(selector);
    final rules = ruleAnalyzer.splitRule(['&&', '||', '%%']);
    
    if (rules.length == 1) {
      final elements = _getResult(selector);
      if (elements != null) {
        for (final element in elements) {
          final text = element.text.trim();
          if (text.isNotEmpty) {
            result.add(text);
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
    // 解析 @属性名 后缀（阅读 APP 书源规则语法）
    String selector = rule;
    String attribute = 'text'; // 默认提取文本
    
    final atIndex = rule.lastIndexOf('@');
    if (atIndex > 0) {
      final possibleAttr = rule.substring(atIndex + 1);
      // 检查是否是合法的属性名（不区分大小写）
      final knownAttrs = ['text', 'href', 'src', 'html', 'innerhtml', 'alt', 'title', 'owntext', 'textnodes'];
      if (knownAttrs.contains(possibleAttr.toLowerCase())) {
        attribute = possibleAttr.toLowerCase();
        selector = rule.substring(0, atIndex);
      } else {
        // 自定义属性（如 data-id、class 等）
        attribute = possibleAttr;
        selector = rule.substring(0, atIndex);
      }
    }
    
    final ruleAnalyzer = RuleAnalyzer(selector);
    final rules = ruleAnalyzer.splitRule(['&&', '||']);
    
    if (rules.length == 1) {
      final elements = _getResult(selector);
      if (elements != null && elements.isNotEmpty) {
        return _extractAttribute(elements, attribute);
      }
      return null;
    } else {
      final textList = <String>[];
      for (final rl in rules) {
        final temp = getString(rl);
        if (temp != null && temp.isNotEmpty) {
          textList.add(temp);
          if (ruleAnalyzer.elementsType == '||') {
            break;
          }
        }
      }
      return textList.isEmpty ? null : textList.join('\n');
    }
  }
  
  /// 获取一个字符串（只取第一个结果）
  /// 对齐原项目 AnalyzeByJSoup.getString0()
  /// 在 isUrl 模式下使用，避免多结果拼接导致URL错误
  String getString0(String rule) {
    final list = getStringList(rule);
    if (list.isEmpty) return '';
    return list[0];
  }
  
  /// 提取元素的指定属性
  String? _extractAttribute(List<html.Element> elements, String attribute) {
    switch (attribute) {
      case 'text':
        final texts = elements
            .map((e) => e.text.trim())
            .where((t) => t.isNotEmpty)
            .toList();
        return texts.isEmpty ? null : texts.join('\n');
        
      case 'owntext':
        // 只获取直接文本节点，不包括子元素
        final texts = <String>[];
        for (final e in elements) {
          final directTexts = e.nodes
              .whereType<html.Text>()
              .map((n) => n.text.trim())
              .where((t) => t.isNotEmpty);
          if (directTexts.isNotEmpty) {
            texts.add(directTexts.join(' '));
          }
        }
        return texts.isEmpty ? null : texts.join('\n');
        
      case 'textnodes':
        // 获取所有文本节点
        final texts = elements
            .map((e) => _getAllTextNodes(e).trim())
            .where((t) => t.isNotEmpty)
            .toList();
        return texts.isEmpty ? null : texts.join('\n');
        
      case 'href':
        final hrefs = elements
            .map((e) => e.attributes['href'])
            .where((h) => h != null && h.isNotEmpty)
            .cast<String>()
            .toList();
        return hrefs.isEmpty ? null : hrefs.join('\n');
        
      case 'src':
        final srcs = elements
            .map((e) => e.attributes['src'])
            .where((s) => s != null && s.isNotEmpty)
            .cast<String>()
            .toList();
        return srcs.isEmpty ? null : srcs.join('\n');
        
      case 'alt':
        final alts = elements
            .map((e) => e.attributes['alt'])
            .where((a) => a != null && a.isNotEmpty)
            .cast<String>()
            .toList();
        return alts.isEmpty ? null : alts.join('\n');
        
      case 'title':
        final titles = elements
            .map((e) => e.attributes['title'])
            .where((t) => t != null && t.isNotEmpty)
            .cast<String>()
            .toList();
        return titles.isEmpty ? null : titles.join('\n');
        
      case 'html':
        final htmls = elements
            .map((e) => e.outerHtml)
            .where((h) => h.isNotEmpty)
            .toList();
        return htmls.isEmpty ? null : htmls.join('\n');
        
      case 'innerhtml':
        final innerHtmls = elements
            .map((e) => e.innerHtml)
            .where((h) => h.isNotEmpty)
            .toList();
        return innerHtmls.isEmpty ? null : innerHtmls.join('\n');
        
      default:
        // 自定义属性
        final values = elements
            .map((e) => e.attributes[attribute])
            .where((v) => v != null && v.isNotEmpty)
            .cast<String>()
            .toList();
        return values.isEmpty ? null : values.join('\n');
    }
  }
  
  /// 递归获取所有文本节点
  String _getAllTextNodes(html.Node node) {
    if (node is html.Text) {
      return node.text;
    } else if (node is html.Element) {
      return node.nodes.map(_getAllTextNodes).join('');
    }
    return '';
  }
  
  /// 获取属性值
  String? getAttr(String selector, String attr) {
    final elements = getElements(selector);
    if (elements == null || elements.isEmpty) return null;
    return elements.first.attributes[attr];
  }
  
  /// 获取HTML内容
  String? getHtml(String selector) {
    final elements = getElements(selector);
    if (elements == null || elements.isEmpty) return null;
    return elements.map((e) => e.outerHtml).join('\n');
  }
  
  /// 获取内部HTML
  String? getInnerHtml(String selector) {
    final elements = getElements(selector);
    if (elements == null || elements.isEmpty) return null;
    return elements.map((e) => e.innerHtml).join('\n');
  }

  /// 获取文本节点内容
  String? getTextNodes(String selector) {
    final elements = getElements(selector);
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
    final elements = getElements(selector);
    if (elements == null || elements.isEmpty) return null;
    
    final ownTexts = <String>[];
    for (final element in elements) {
      // 获取元素直属文本节点
      for (final node in element.nodes) {
        if (node is html.Text) {
          final text = node.text.trim();
          if (text.isNotEmpty) {
            ownTexts.add(text);
          }
        }
      }
    }
    
    return ownTexts.isEmpty ? null : ownTexts.join('\n');
  }

  /// 获取清理后的HTML（移除script和style标签）
  String? getCleanHtml(String selector) {
    final elements = getElements(selector);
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

/// 索引筛选器
class ElementsSingle {
  String split = '.';
  String beforeRule = '';
  List<int> indexDefault = [];
  List<dynamic> indexes = [];

  /// 获取Elements按照一个规则
  List<html.Element> getElementsSingle(html.Element temp, String rule) {
    findIndexSet(rule); // 执行索引列表处理器

    /// 获取所有元素
    final elements = beforeRule.isEmpty 
        ? temp.children.toList() // 允许索引直接作为根元素，此时前置规则为空，效果与children相同
        : _selectElements(temp, beforeRule);

    final len = elements.length;
    final lastIndex = indexDefault.isNotEmpty ? indexDefault.length - 1 : indexes.length - 1;
    final indexSet = <int>{};

    /// 获取无重且不越界的索引集合
    if (indexes.isEmpty) {
      for (var ix = lastIndex; ix >= 0; ix--) { // indexes为空，表明是非[]式索引，集合是逆向遍历插入的，所以这里也逆向遍历，好还原顺序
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
      for (var ix = lastIndex; ix >= 0; ix--) { // indexes不空，表明是[]式索引，集合是逆向遍历插入的，所以这里也逆向遍历，好还原顺序
        if (ix < indexes.length && indexes[ix] is List) { // 区间 [start, end, step]
          final interval = indexes[ix] as List<int>;
          if (interval.length >= 2) {
            var start = interval[0];
            var end = interval[1];
            final step = interval.length > 2 ? interval[2] : 1;

            if (start < 0) start += len; // 将负索引转正
            if (end < 0) end += len; // 将负索引转正

            // 边界检查
            if (start < 0) start = 0;
            if (start >= len) start = len - 1;
            if (end < 0) end = 0;
            if (end >= len) end = len - 1;

            // 添加区间内的索引
            if (start <= end) {
              for (var i = start; i <= end; i += step) {
                if (i < len) indexSet.add(i);
              }
            } else {
              for (var i = start; i >= end; i -= step) {
                if (i >= 0) indexSet.add(i);
              }
            }
          }
        } else if (ix < indexes.length) { // 单个索引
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
    if (split == '!') { // 排除
      final result = <html.Element>[];
      for (var i = 0; i < elements.length; i++) {
        if (!indexSet.contains(i)) {
          result.add(elements[i]);
        }
      }
      return result;
    } else { // 选择
      final result = <html.Element>[];
      for (final pcInt in indexSet) {
        if (pcInt < elements.length) {
          result.add(elements[pcInt]);
        }
      }
      return result;
    }
  }

  /// 解析索引设置
  void findIndexSet(String rule) {
    final rus = rule.trim();
    
    // 重置
    indexDefault.clear();
    indexes.clear();
    split = '.';
    beforeRule = '';

    // 检查是否为索引格式 [xxx]
    if (rus.contains('[') && rus.contains(']')) {
      // 解析索引部分
      final bracketStart = rus.lastIndexOf('[');
      beforeRule = rus.substring(0, bracketStart);
      
      final indexPart = rus.substring(bracketStart + 1, rus.lastIndexOf(']')); // 去掉 [ 和 ]
      
      // 解析索引，支持逗号分隔的多个索引或区间
      final parts = indexPart.split(',');
      for (var part in parts) {
        part = part.trim();
        if (part.contains(':')) {
          // 区间格式，如 "0:5:2"
          final rangeParts = part.split(':');
          final start = int.tryParse(rangeParts[0].trim()) ?? 0;
          final end = int.tryParse(rangeParts[1].trim()) ?? -1;
          final step = rangeParts.length > 2 ? int.tryParse(rangeParts[2].trim()) ?? 1 : 1;
          indexes.add([start, end, step]);
        } else {
          // 单个索引
          final index = int.tryParse(part);
          if (index != null) {
            indexes.add(index);
          }
        }
      }
    } else {
      // 传统格式，如 "tag.class.0:2" 或 "tag.class!0"
      var lastDot = rus.lastIndexOf('.');
      if (lastDot != -1) {
        beforeRule = rus.substring(0, lastDot);
        var indexPart = rus.substring(lastDot + 1);
        
        if (indexPart.startsWith('!')) {
          split = '!';
          indexPart = indexPart.substring(1);
        }
        
        // 解析索引
        final index = int.tryParse(indexPart);
        if (index != null) {
          indexDefault.add(index);
        }
      } else {
        beforeRule = rus;
      }
    }
  }

  /// 根据选择器获取元素
  List<html.Element> _selectElements(html.Element temp, String selector) {
    if (selector.startsWith('children.')) {
      return temp.children.toList();
    } else if (selector.startsWith('class.')) {
      final className = selector.substring(6); // 'class.'.length
      return temp.querySelectorAll('.$className').toList();
    } else if (selector.startsWith('tag.')) {
      final tagName = selector.substring(4); // 'tag.'.length
      return temp.querySelectorAll(tagName).toList();
    } else if (selector.startsWith('id.')) {
      final id = selector.substring(3); // 'id.'.length
      final element = temp.querySelector('#$id');
      return element != null ? [element] : [];
    } else {
      return temp.querySelectorAll(selector).toList();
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