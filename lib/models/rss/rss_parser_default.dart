/// RSS默认解析器 - 对应原 Android 项目的 model/rss/RssParserDefault.kt
///
/// 使用XML Pull Parser解析标准RSS/Atom格式
library;

import '../../data/entities/rss_article.dart';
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
          ? document.findAllElements('entry')
          : document.findAllElements('item');

      for (final item in items) {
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

        // 获取图片（media:thumbnail或enclosure）
        final thumbnail = item.findElements('thumbnail').firstOrNull;
        if (thumbnail != null) {
          currentArticle.image = thumbnail.getAttribute('url');
        }

        // 获取enclosure中的图片
        if (currentArticle.image == null) {
          final enclosure = item.findElements('enclosure').firstOrNull;
          if (enclosure != null) {
            final type = enclosure.getAttribute('type');
            if (type != null && type.contains('image/')) {
              currentArticle.image = enclosure.getAttribute('url');
            }
          }
        }

        // 获取描述
        final description = item.findElements('description').firstOrNull?.innerText;
        if (description != null) {
          currentArticle.description = description.trim();
          // 如果还没有图片，从描述中提取
          currentArticle.image ??= _getImageUrl(description);
        }

        // 获取内容
        final content = item.findElements('content').firstOrNull?.innerText ??
                       item.findElements('content', namespace: 'http://purl.org/rss/1.0/modules/content/').firstOrNull?.innerText;
        if (content != null) {
          // 如果还没有图片，从内容中提取
          currentArticle.image ??= _getImageUrl(content);
        }

        // 获取发布时间
        final pubDate = item.findElements('pubDate').firstOrNull?.innerText ??
                       item.findElements('published').firstOrNull?.innerText ??
                       item.findElements('updated').firstOrNull?.innerText;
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
      }
    } catch (e) {
      // 解析失败时返回空列表
      return (<RssArticle>[], null);
    }

    return (articleList, null);
  }

  /// 从HTML内容中提取第一张图片URL
  static String? _getImageUrl(String input) {
    // 匹配<img标签
    final imgPattern = RegExp(r'<img\s+[^>]*src\s*=\s*["\x27]([^"\x27]+)["\x27][^>]*>', caseSensitive: false);
    final match = imgPattern.firstMatch(input);
    
    if (match != null && match.groupCount >= 1) {
      return match.group(1)?.trim();
    }
    
    return null;
  }
}
