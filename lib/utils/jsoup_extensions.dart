/// Jsoup 扩展方法
///
/// 对应原 Android 项目: io/legado/app/utils/JsoupExtensions.kt
///
/// 使用 html 包（Dart 版 Jsoup 等价物）提供 HTML 元素的扩展方法。
/// 原项目使用 org.jsoup 库，Flutter 中使用 package:html 替代。
library;

import 'package:html/dom.dart' as dom;
import 'package:legado_flutter/utils/string_extensions.dart';

/// dom.Element 扩展 - Jsoup 风格的文本提取和命名空间查询
extension JsoupElementExtensions on dom.Element {
  /// 将元素的文本内容按行分割为数组
  ///
  /// 对应原项目 Element.textArray()
  ///
  /// 遍历元素的所有节点，按照块级元素和换行符分割文本，
  /// 返回非空的文本行数组。
  List<String> textArray() {
    final lines = <String>[];
    final buffer = StringBuffer();

    _collectTextNodes(this, buffer, lines);

    // 处理最后一段缓冲区内容
    final lastText = buffer.toString().trim();
    if (lastText.isNotEmpty) {
      lines.addAll(lastText.splitNotBlank('\n'));
    }

    return lines;
  }

  /// 在命名空间中查找指定标签的元素
  ///
  /// 对应原项目 Element.findNS(tag, namespace)
  ///
  /// [tag] 要查找的标签名（不含命名空间前缀）
  /// [namespace] 命名空间前缀集合
  ///
  /// 返回匹配的元素列表
  List<dom.Element> findNS(String tag, Set<String> namespace) {
    final results = <dom.Element>[];

    // 使用通用选择器查找所有匹配 |tag 的元素
    final allElements = querySelectorAll('*');
    for (final el in allElements) {
      final tagName = el.localName ?? '';
      // 检查标签名是否以 namespace:tag 的形式匹配
      final colonIndex = tagName.indexOf(':');
      if (colonIndex > 0) {
        final prefix = tagName.substring(0, colonIndex);
        final localName = tagName.substring(colonIndex + 1);
        if (namespace.contains(prefix) && localName == tag) {
          results.add(el);
        }
      } else if (tagName == tag && namespace.isEmpty) {
        results.add(el);
      }
    }

    return results;
  }

  /// 查找指定命名空间 URI 的前缀集合
  ///
  /// 对应原项目 Element.findNSPrefix(namespaceURI)
  ///
  /// [namespaceURI] 命名空间 URI（如 "DAV:"）
  ///
  /// 返回匹配的命名空间前缀集合
  Set<String> findNSPrefix(String namespaceURI) {
    final prefixes = <String>{};

    // 查找所有包含 xmlns: 属性的元素
    final allElements = querySelectorAll('*');
    for (final el in allElements) {
      for (final attr in el.attributes.entries) {
        // 检查 xmlns: 前缀的属性
        final attrKey = attr.key.toString();
        if (attrKey.startsWith('xmlns:') && attr.value == namespaceURI) {
          prefixes.add(attrKey.substring(6)); // 移除 "xmlns:" 前缀
        }
      }
    }

    // 也检查当前元素自身的属性
    for (final attr in attributes.entries) {
      final attrKey = attr.key.toString();
      if (attrKey.startsWith('xmlns:') && attr.value == namespaceURI) {
        prefixes.add(attrKey.substring(6));
      }
    }

    return prefixes;
  }
}

/// 递归收集文本节点，按块级元素分割
void _collectTextNodes(
  dom.Element element,
  StringBuffer buffer,
  List<String> lines,
) {
  final blockTags = {
    'p', 'div', 'br', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
    'li', 'tr', 'td', 'th', 'blockquote', 'pre', 'hr', 'table',
  };

  for (final node in element.nodes) {
    if (node is dom.Text) {
      final text = node.text;
      if (text.isNotEmpty) {
        // 规范化空白字符
        final normalized = text.replaceAll(RegExp(r'\s+'), ' ');
        buffer.write(normalized);
      }
    } else if (node is dom.Element) {
      final tagName = node.localName?.toLowerCase() ?? '';

      // 块级元素前添加换行
      if (blockTags.contains(tagName)) {
        final currentText = buffer.toString().trim();
        if (currentText.isNotEmpty) {
          lines.addAll(currentText.splitNotBlank('\n'));
          buffer.clear();
        }
      }

      // 递归处理子元素
      _collectTextNodes(node, buffer, lines);

      // 块级元素后添加换行
      if (blockTags.contains(tagName)) {
        final currentText = buffer.toString().trim();
        if (currentText.isNotEmpty) {
          lines.addAll(currentText.splitNotBlank('\n'));
          buffer.clear();
        }
      }
    }
  }
}

/// `List<dom.Element>` 扩展 - 便捷转换为元素列表
extension JsoupElementListExtensions on List<dom.Element> {
  /// 转换为元素列表（对应原项目 `List<Element>.toElements()`）
  ///
  /// 在 Dart 的 html 包中，`List<Element>` 已经是标准的列表类型，
  /// 此方法保留以对齐原项目 API
  List<dom.Element> toElements() => this;
}
