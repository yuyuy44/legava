import 'package:material_ui/material_ui.dart';

import 'package:legava/data/entities/rss_read_record.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/rss/rss_video_url_resolver.dart';
import 'package:legava/ui/rss/read/read_rss_activity.dart';
import 'package:legava/ui/video/video_player_activity.dart';

/// 阅读记录项的统一打开逻辑（对应上游 ReadRss.readRss(record)）。
///
/// 三个入口（订阅源分类页 / WebView 阅读页 / 单 URL 页）共用，
/// 避免任一处漏传 onRecordTap 导致点击记录只关对话框。
Future<void> openRssReadRecord(
  BuildContext context,
  RssReadRecord record, {
  RssSourceLookup? sourceLookup,
}) async {
  if (!context.mounted) return;
  final article = record.toRssArticle();
  // 上游 ReadRss.kt：视频历史项(type==2)直接跳播放器
  if (article.type == 2) {
    final source = sourceLookup?.call(article.origin);
    final directUrl = await RssVideoUrlResolver.resolveWithContent(
      article,
      source,
    );
    if (!context.mounted) return;
    if (directUrl != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPlayerActivity(
            bookUrl: article.link,
            origin: article.origin,
            record: article.link,
            directUrl: directUrl,
            videoTitle: article.title,
          ),
        ),
      );
      return;
    }
  }
  if (!context.mounted) return;
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ReadRssActivity(
        origin: article.origin,
        link: article.link,
        title: article.title,
      ),
    ),
  );
}

/// 按 origin 查源，供视频记录解析正文规则用；无源时可返回 null。
typedef RssSourceLookup = RssSource? Function(String origin);
