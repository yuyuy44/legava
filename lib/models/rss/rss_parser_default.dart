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

    // 无规则的源会走到默认解析：若地址指向的是普通网页（HTML），
    // 严格 XML 解析必然失败（`<link>`/`<meta>` 这类空元素没有闭合标签，
    // 报 `Expected </link>, but found </head>`）。
    // 这里先做一次格式判断：不是 RSS/Atom 就返回空列表并给出可读提示，
    // 而不是抛异常让整个订阅源「打不开」。
    // 真实的 feed 若格式损坏，仍按上游语义向上抛，方便定位。
    if (!_looksLikeFeed(xml)) {
      Debug.log(
        sourceUrl: sourceUrl,
        msg: '⇒内容不是 RSS/Atom（该源未配置列表规则，且地址返回的是网页）',
        state: -1,
      );
      return (articleList, null);
    }

    try {
      final document = xmllib.XmlDocument.parse(_sanitizeXml(xml));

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

        // 对齐上游 RssParserDefault.kt:89-97：END_TAG item 时**无条件**入库，
        // 无标题的条目上游也保留（只影响显示，不影响条数与后续取值）。
        articleList.add(currentArticle);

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
      // 对齐上游 RssParserDefault：解析失败**向上抛**（XmlPullParserException），
      // 由调用方转成「获取文章失败」并在调试面板显示红字。
      // 静默返回空列表会让用户只看到「订阅源一直是空的」而无从排查。
      Debug.log(sourceUrl: sourceUrl, msg: '默认解析失败: $e', state: -1);
      rethrow;
    }

    return (articleList, null);
  }

  /// 内容是否像 RSS/Atom feed
  ///
  /// 只看开头一段，避免对整页做正则扫描；`<rss`/`<feed`/`<rdf:RDF` 三者
  /// 覆盖 RSS 2.0 / Atom / RSS 1.0，`<?xml` 开头的也交给严格解析去判定。
  static bool _looksLikeFeed(String xml) {
    final head = xml.trimLeft();
    if (head.isEmpty) return false;
    final probe = head.length > 2048 ? head.substring(0, 2048) : head;
    final lower = probe.toLowerCase();
    if (lower.startsWith('<?xml')) return true;
    return lower.contains('<rss') ||
        lower.contains('<feed') ||
        lower.contains('<rdf:rdf');
  }

  /// 轻量清洗，提升真实 feed 的解析成功率
  ///
  /// - 去掉 BOM / 前导空白的常见残留；
  /// - 去掉 `<!DOCTYPE>`（部分源带外部 DTD，严格解析会尝试解析实体）；
  /// - 把裸 `&`（未转义）修成 `&amp;`，这是 feed 里最常见的语法错误。
  static String _sanitizeXml(String xml) {
    var text = xml;
    if (text.startsWith('\uFEFF')) {
      text = text.substring(1);
    }
    text = text.replaceFirst(
      RegExp(r'<!DOCTYPE[^>]*>', caseSensitive: false),
      '',
    );
    // 只处理不属于实体的 &（两边不是字母实体或 #数字）
    text = text.replaceAllMapped(
      RegExp(r'&(?!(?:[a-zA-Z][a-zA-Z0-9]{1,10}|#[0-9]{1,6}|#x[0-9a-fA-F]{1,6});)'),
      (_) => '&amp;',
    );
    return text;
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
