import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// HTML 解析扩展工具类 - 对应原 Android 项目的 JsoupExtensions.kt
/// 提供便捷的 HTML 解析和元素选择功能
class HtmlExtensions {
  /// 解析 HTML 字符串为 Document
  static dom.Document? parseHtml(String html) {
    if (html.isEmpty) return null;
    try {
      return html_parser.parse(html);
    } catch (e) {
      return null;
    }
  }

  /// 解析 HTML 片段为 DocumentFragment
  static dom.DocumentFragment? parseFragment(String html) {
    if (html.isEmpty) return null;
    try {
      return html_parser.parseFragment(html);
    } catch (e) {
      return null;
    }
  }

  /// 通过 CSS 选择器获取单个元素
  static dom.Element? selectOne(dom.Document document, String cssSelector) {
    try {
      return document.querySelector(cssSelector);
    } catch (e) {
      return null;
    }
  }

  /// 通过 CSS 选择器获取多个元素
  static List<dom.Element> selectAll(
    dom.Document document,
    String cssSelector,
  ) {
    try {
      return document.querySelectorAll(cssSelector).toList();
    } catch (e) {
      return [];
    }
  }

  /// 获取元素的文本内容
  static String getText(dom.Element? element, {String defaultValue = ''}) {
    if (element == null) return defaultValue;
    return element.text.trim();
  }

  /// 获取元素的 HTML 内容
  static String getHtml(dom.Element? element, {String defaultValue = ''}) {
    if (element == null) return defaultValue;
    return element.innerHtml;
  }

  /// 获取元素的属性值
  static String getAttribute(
    dom.Element? element,
    String attributeName, {
    String defaultValue = '',
  }) {
    if (element == null) return defaultValue;
    return element.attributes[attributeName] ?? defaultValue;
  }

  /// 获取链接的 href 属性
  static String getLinkHref(dom.Element? element, {String defaultValue = ''}) {
    return getAttribute(element, 'href', defaultValue: defaultValue);
  }

  /// 获取图片的 src 属性
  static String getImageSrc(dom.Element? element, {String defaultValue = ''}) {
    return getAttribute(element, 'src', defaultValue: defaultValue);
  }

  /// 获取所有链接
  static List<Map<String, String>> getAllLinks(dom.Document document) {
    final links = <Map<String, String>>[];
    final elements = selectAll(document, 'a');

    for (final element in elements) {
      final href = getLinkHref(element);
      final text = getText(element);

      if (href.isNotEmpty) {
        links.add({'href': href, 'text': text});
      }
    }

    return links;
  }

  /// 获取所有图片
  static List<Map<String, String>> getAllImages(dom.Document document) {
    final images = <Map<String, String>>[];
    final elements = selectAll(document, 'img');

    for (final element in elements) {
      final src = getImageSrc(element);
      final alt = getAttribute(element, 'alt');

      if (src.isNotEmpty) {
        images.add({'src': src, 'alt': alt});
      }
    }

    return images;
  }

  /// 移除 HTML 标签，只保留文本
  static String removeTags(String html) {
    final document = parseHtml(html);
    if (document == null) return html;
    return document.body?.text.trim() ?? html;
  }

  /// 清理 HTML（移除脚本、样式等）
  static String cleanHtml(String html) {
    final document = parseHtml(html);
    if (document == null) return html;

    // 移除 script 标签
    document.querySelectorAll('script').forEach((e) => e.remove());

    // 移除 style 标签
    document.querySelectorAll('style').forEach((e) => e.remove());

    // 移除注释
    document.querySelectorAll('*').forEach((e) {
      e.nodes.whereType<dom.Comment>().forEach((comment) => comment.remove());
    });

    return document.body?.innerHtml ?? html;
  }

  /// 提取正文内容（启发式实现，无原项目对应方法）
  static String extractContent(dom.Document document) {
    // 尝试查找 article、main、content 等常见容器
    final containers = [
      'article',
      'main',
      '#content',
      '.content',
      '.post',
      '.entry',
    ];

    for (final selector in containers) {
      final element = selectOne(document, selector);
      if (element != null) {
        return getText(element);
      }
    }

    // 如果没找到，返回 body 文本
    return document.body?.text.trim() ?? '';
  }

  /// 提取标题
  static String extractTitle(dom.Document document) {
    // 尝试多种标题选择器
    final selectors = ['h1', 'title', '.title', '.article-title', 'h2'];

    for (final selector in selectors) {
      final element = selectOne(document, selector);
      final text = getText(element);
      if (text.isNotEmpty) {
        return text;
      }
    }

    return '';
  }

  /// 提取元数据
  static Map<String, String> extractMetadata(dom.Document document) {
    final metadata = <String, String>{};

    // 提取 meta 标签
    final metas = selectAll(document, 'meta');
    for (final meta in metas) {
      final name = getAttribute(meta, 'name');
      final property = getAttribute(meta, 'property');
      final content = getAttribute(meta, 'content');

      if (content.isNotEmpty) {
        if (name.isNotEmpty) {
          metadata[name] = content;
        } else if (property.isNotEmpty) {
          metadata[property] = content;
        }
      }
    }

    return metadata;
  }

  /// 相对 URL 转绝对 URL
  static String toAbsoluteUrl(String baseUrl, String relativeUrl) {
    if (relativeUrl.isEmpty) return baseUrl;

    // 如果已经是绝对 URL，直接返回
    if (relativeUrl.startsWith('http://') ||
        relativeUrl.startsWith('https://')) {
      return relativeUrl;
    }

    // 处理协议相对 URL
    if (relativeUrl.startsWith('//')) {
      final uri = Uri.parse(baseUrl);
      return '${uri.scheme}:$relativeUrl';
    }

    // 处理根路径相对 URL
    if (relativeUrl.startsWith('/')) {
      final uri = Uri.parse(baseUrl);
      return '${uri.scheme}://${uri.host}$relativeUrl';
    }

    // 处理相对路径
    try {
      final baseUri = Uri.parse(baseUrl);
      final resolved = baseUri.resolve(relativeUrl);
      return resolved.toString();
    } catch (e) {
      return relativeUrl;
    }
  }

  /// 批量转换相对 URL 为绝对 URL
  static List<String> toAbsoluteUrls(
    String baseUrl,
    List<String> relativeUrls,
  ) {
    return relativeUrls.map((url) => toAbsoluteUrl(baseUrl, url)).toList();
  }

  /// 检查元素是否包含特定类
  static bool hasClass(dom.Element? element, String className) {
    if (element == null) return false;
    return element.classes.contains(className);
  }

  /// 获取元素的父元素
  static dom.Element? getParent(dom.Element? element) {
    return element?.parent;
  }

  /// 获取元素的子元素
  static List<dom.Element> getChildren(dom.Element? element) {
    if (element == null) return [];
    return element.children.toList();
  }

  /// 获取元素的兄弟元素
  static List<dom.Element> getSiblings(dom.Element? element) {
    if (element == null || element.parent == null) return [];
    return element.parent!.children.where((e) => e != element).toList();
  }

  /// 查找祖先元素
  static dom.Element? findAncestor(dom.Element? element, String cssSelector) {
    var current = element?.parent;

    while (current != null) {
      if (_matchesSelector(current, cssSelector)) {
        return current;
      }
      current = current.parent;
    }

    return null;
  }

  /// 检查元素是否匹配选择器
  static bool _matchesSelector(dom.Element element, String cssSelector) {
    try {
      // 简单实现：检查标签名、类名、ID
      if (cssSelector.startsWith('.')) {
        return element.classes.contains(cssSelector.substring(1));
      } else if (cssSelector.startsWith('#')) {
        return element.id == cssSelector.substring(1);
      } else {
        return element.localName == cssSelector;
      }
    } catch (e) {
      return false;
    }
  }
}

/// String 扩展 - 便捷 HTML 解析
extension HtmlStringExtension on String {
  /// 解析为 HTML Document
  dom.Document? parseHtml() => HtmlExtensions.parseHtml(this);

  /// 解析为 HTML Fragment
  dom.DocumentFragment? parseFragment() => HtmlExtensions.parseFragment(this);

  /// 移除 HTML 标签
  String removeHtmlTags() => HtmlExtensions.removeTags(this);

  /// 清理 HTML
  String cleanHtml() => HtmlExtensions.cleanHtml(this);
}

/// dom.Element 扩展 - 便捷元素操作
extension HtmlElementExtension on dom.Element? {
  /// 获取文本内容
  String get text => HtmlExtensions.getText(this);

  /// 获取 HTML 内容
  String get html => HtmlExtensions.getHtml(this);

  /// 获取属性值
  String attr(String name, {String defaultValue = ''}) =>
      HtmlExtensions.getAttribute(this, name, defaultValue: defaultValue);

  /// 获取链接地址
  String get linkHref => HtmlExtensions.getLinkHref(this);

  /// 获取图片地址
  String get imageSrc => HtmlExtensions.getImageSrc(this);

  /// 检查是否包含类
  bool hasClass(String className) => HtmlExtensions.hasClass(this, className);

  /// 获取父元素
  dom.Element? get parent => HtmlExtensions.getParent(this);

  /// 获取子元素
  List<dom.Element> get children => HtmlExtensions.getChildren(this);

  /// 获取兄弟元素
  List<dom.Element> get siblings => HtmlExtensions.getSiblings(this);

  /// 查找祖先元素
  dom.Element? findAncestor(String cssSelector) =>
      HtmlExtensions.findAncestor(this, cssSelector);
}

/// dom.Document 扩展 - 便捷文档操作
extension HtmlDocumentExtension on dom.Document? {
  /// 通过 CSS 选择器获取单个元素
  dom.Element? selectOne(String cssSelector) =>
      this != null ? HtmlExtensions.selectOne(this!, cssSelector) : null;

  /// 通过 CSS 选择器获取多个元素
  List<dom.Element> selectAll(String cssSelector) =>
      this != null ? HtmlExtensions.selectAll(this!, cssSelector) : [];

  /// 获取所有链接
  List<Map<String, String>> get allLinks =>
      this != null ? HtmlExtensions.getAllLinks(this!) : [];

  /// 获取所有图片
  List<Map<String, String>> get allImages =>
      this != null ? HtmlExtensions.getAllImages(this!) : [];

  /// 提取正文内容
  String get content =>
      this != null ? HtmlExtensions.extractContent(this!) : '';

  /// 提取标题
  String get title => this != null ? HtmlExtensions.extractTitle(this!) : '';

  /// 提取元数据
  Map<String, String> get metadata =>
      this != null ? HtmlExtensions.extractMetadata(this!) : {};
}
