/// RSS默认解析器 - 对应原 Android 项目的 model/rss/RssParserDefault.kt
///
/// 使用XML Pull Parser解析标准RSS/Atom格式
library;

import '../../data/entities/rss_article.dart';
import '../debug.dart';
import 'package:xml/xml.dart' as xmllib;

/// RSS默认解析器
class RssParserDefault {
  /// 解析XML内容
  ///
  /// [sortName] 分类名称
  /// [xml] XML字符串
  /// [sourceUrl] 源URL
  ///
  /// 返回: (文章列表, null)
  static (List<RssArticle>, String?) parseXML({
    required String sortName,
    required String xml,
    required String sourceUrl,
  }) {
    final articleList = <RssArticle>[];

    try {
      final document = xmllib.XmlDocument.parse(xml);

      // 查找所有item元素（RSS 2.0）或entry元素（Atom）
      final items = document.findAllElements('item').isEmpty
          ? document.findAllElements('entry').toList()
          : document.findAllElements('item').toList();

      for (var index = 0; index < items.length; index++) {
        final item = items[index];
        final currentArticle = RssArticle();

        // 获取标题
        final title = item.findElements('title').firstOrNull?.innerText;
        if (title != null) {
          currentArticle.title = title.trim();
        }

        // 获取链接
        final linkElement = item.findElements('link').firstOrNull;
        if (linkElement != null) {
          final link = linkElement.innerText.isNotEmpty
              ? linkElement.innerText
              : linkElement.getAttribute('href');
          if (link != null) {
            currentArticle.link = link.trim();
          }
        }

        // 获取图片（media:thumbnail）
        // 对齐原项目：原项目使用 isNamespaceAware=false，直接用标签名匹配
        // xml 包中带命名空间的元素需要用 prefix:localName 或 localName+namespaceUri 查找
        var thumbnail = item.findElements('media:thumbnail').firstOrNull;
        // 备选：使用 localName + namespaceUri 查找
        thumbnail ??= item
            .findElements('thumbnail',
                namespaceUri: 'http://search.yahoo.com/mrss/')
            .firstOrNull;
        if (thumbnail != null) {
          currentArticle.image = thumbnail.getAttribute('url');
        }

        // 获取enclosure中的图片（对应原项目 Line 71-76）
        if (currentArticle.image == null) {
          final enclosure = item.findElements('enclosure').firstOrNull;
          if (enclosure != null) {
            final type = enclosure.getAttribute('type');
            if (type != null && type.contains('image/')) {
              currentArticle.image = enclosure.getAttribute('url');
            }
          }
        }

        // 获取描述（对应原项目 Line 78-82）
        final description =
            item.findElements('description').firstOrNull?.innerText;
        if (description != null) {
          currentArticle.description = description.trim();
          // 如果还没有图片，从描述中提取
          currentArticle.image ??= _getImageUrl(description);
        }

        // 获取内容（对应原项目 Line 84-89: content:encoded 和 content）
        // 原项目先检查 content:encoded（RSS），再检查 content（Atom）
        // xml 包中 content:encoded 的 localName 是 "encoded"，prefix 是 "content"
        final contentEncoded = item
            .findElements('content:encoded')
            .firstOrNull
            ?.innerText;
        // 备选：使用 localName + namespaceUri 查找
        final contentEncodedAlt = contentEncoded ??
            item
                .findElements('encoded',
                    namespaceUri: 'http://purl.org/rss/1.0/modules/content/')
                .firstOrNull
                ?.innerText;
        final contentAtom =
            item.findElements('content').firstOrNull?.innerText;
        final content = contentEncodedAlt ?? contentAtom;
        if (content != null) {
          // 对应原项目: currentArticle.content = content（之前缺失！）
          currentArticle.content = content.trim();
          // 如果还没有图片，从内容中提取
          currentArticle.image ??= _getImageUrl(content);
        }

        // 获取 Atom 的 summary 标签（对应 Atom feed 的 summary，相当于 RSS 的 description）
        if (currentArticle.description == null || currentArticle.description!.isEmpty) {
          final summary = item.findElements('summary').firstOrNull?.innerText;
          if (summary != null) {
            currentArticle.description = summary.trim();
            currentArticle.image ??= _getImageUrl(summary);
          }
        }

        // 获取发布时间（对应原项目 Line 91-98）
        // 原项目支持: pubDate, published, updated, time
        final pubDate =
            item.findElements('pubDate').firstOrNull?.innerText ??
            item.findElements('published').firstOrNull?.innerText ??
            item.findElements('updated').firstOrNull?.innerText ??
            item.findElements('time').firstOrNull?.innerText; // 对应原项目 RSS_ITEM_TIME
        if (pubDate != null) {
          currentArticle.pubDate = pubDate.trim();
        }

        // 设置分类和来源
        currentArticle.sort = sortName;
        currentArticle.origin = sourceUrl;

        // 只有标题不为空才添加
        if (currentArticle.title.isNotEmpty) {
          articleList.add(currentArticle);
        }

        // 输出第一篇文章的调试日志（对应原项目 Line 100-115）
        if (index == 0) {
          Debug.log(sourceUrl: sourceUrl, msg: '┌默认解析第一篇');
          Debug.log(sourceUrl: sourceUrl, msg: '└标题:${currentArticle.title}');
          Debug.log(sourceUrl: sourceUrl, msg: '  链接:${currentArticle.link}');
          Debug.log(sourceUrl: sourceUrl, msg: '  时间:${currentArticle.pubDate}');
          Debug.log(sourceUrl: sourceUrl, msg: '  描述:${currentArticle.description}');
          Debug.log(sourceUrl: sourceUrl, msg: '  图片:${currentArticle.image}');
        }
      }
    } catch (e) {
      Debug.log(sourceUrl: sourceUrl, msg: '默认解析失败: $e');
      return (<RssArticle>[], null);
    }

    return (articleList, null);
  }

  /// 从HTML内容中提取第一张图片URL（对应原项目 getImageUrl）
  static String? _getImageUrl(String input) {
    // 匹配<img标签
    final imgPattern = RegExp(
        r'<img\s+[^>]*src\s*=\s*["\x27]([^"\x27]+)["\x27][^>]*>',
        caseSensitive: false);
    final match = imgPattern.firstMatch(input);

    if (match != null && match.groupCount >= 1) {
      return match.group(1)?.trim();
    }

    return null;
  }
}
