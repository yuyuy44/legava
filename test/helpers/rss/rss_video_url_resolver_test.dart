import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/rss/rss_video_url_resolver.dart';

/// RSS 视频直链解析（阶段2）
void main() {
  test('从 video src 提取直链', () {
    expect(
      RssVideoUrlResolver.fromHtml('<video src="https://a/b.mp3"></video>'),
      'https://a/b.mp3',
    );
  });

  test('video 内 source 标签', () {
    expect(
      RssVideoUrlResolver.fromHtml(
        '<video controls><source src="https://a/c.mp4" type="video/mp4"></video>',
      ),
      'https://a/c.mp4',
    );
  });

  test('跳过 data:/blob: 与空 src', () {
    expect(
      RssVideoUrlResolver.fromHtml('<video src="data:video/mp3;base64,xx"></video>'),
      isNull,
    );
    expect(RssVideoUrlResolver.fromHtml('<video src="  "></video>'), isNull);
  });

  test('无 video 返回 null', () {
    expect(RssVideoUrlResolver.fromHtml('<p>没有视频</p>'), isNull);
    expect(RssVideoUrlResolver.fromHtml(null), isNull);
  });

  test('列表 type==2 直接跳播放器，收藏页同样处理', () {
    final articles = File(
      'lib/ui/rss/article/rss_articles_screen.dart',
    ).readAsStringSync();
    expect(articles.contains('rssArticle.type == 2'), isTrue);
    expect(articles.contains('VideoPlayerActivity('), isTrue);
    expect(articles.contains('RssVideoUrlResolver.fromArticle('), isTrue);

    final favorites = File(
      'lib/ui/rss/favorites/rss_favorites_screen.dart',
    ).readAsStringSync();
    expect(favorites.contains('article.type == 2'), isTrue);
    expect(favorites.contains('VideoPlayerActivity('), isTrue);
  });
}
