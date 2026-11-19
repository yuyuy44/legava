import '../../data/entities/rss_article.dart';
import 'package:html/parser.dart' as html_parser;

/// 从 RSS 文章中提取视频直链（对应上游 VideoPlay 的 ruleContent 解析）
class RssVideoUrlResolver {
  RssVideoUrlResolver._();

  /// 从 HTML 里取第一个可播放的视频地址
  ///
  /// 优先级：`<video src>` → `<video><source src>` → `<source src>`，
  /// 并跳过 data: / blob: 等非网络地址（播放器无法处理）。
  static String? fromHtml(String? html) {
    if (html == null || html.trim().isEmpty) return null;
    try {
      final doc = html_parser.parseFragment(html);
      for (final video in doc.querySelectorAll('video')) {
        final src = _valid(video.attributes['src']);
        if (src != null) return src;
        for (final source in video.querySelectorAll('source')) {
          final s = _valid(source.attributes['src']);
          if (s != null) return s;
        }
      }
      for (final source in doc.querySelectorAll('source')) {
        final s = _valid(source.attributes['src']);
        if (s != null) return s;
      }
    } catch (_) {}
    return null;
  }

  /// 综合解析：先用列表自带的 content/description，够用就不联网
  static String? fromArticle(RssArticle article) {
    return fromHtml(article.content) ?? fromHtml(article.description);
  }

  static String? _valid(String? raw) {
    if (raw == null) return null;
    final src = raw.trim();
    if (src.isEmpty || src.startsWith('data:') || src.startsWith('blob:')) {
      return null;
    }
    return src;
  }
}
