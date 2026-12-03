import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RSS 视频阶段2补全：历史项解析 + 收藏切换
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('历史记录按 ruleContent 联网解析直链', () {
    final resolver = read('lib/helpers/rss/rss_video_url_resolver.dart');
    expect(resolver.contains('static Future<String?> resolveWithContent('), isTrue);
    expect(resolver.contains('RssNotifier.getContentAwait('), isTrue);

    // 历史项解析已抽到独立 navigator
    final navigator = read('lib/ui/rss/article/rss_read_record_navigator.dart');
    expect(navigator.contains('article.type == 2'), isTrue);
    expect(navigator.contains('RssVideoUrlResolver.resolveWithContent('), isTrue);
  });

  test('RssReadRecord.toStar 供收藏切换使用', () {
    final src = read('lib/data/entities/rss_read_record.dart');
    final start = src.indexOf('RssStar toStar()');
    final body = src.substring(start, start + 400);
    expect(body.contains('link: record'), isTrue);
    expect(body.contains('type: type'), isTrue);
    expect(body.contains('durPos: durPos'), isTrue);
  });

  test('播放页有 RSS 收藏切换（增删 rssStar）', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains("value: 'toggle_rss_star'"), isTrue);
    final start = src.indexOf('Future<void> _handleToggleRssStar()');
    final body = src.substring(start, start + 1000);
    expect(body.contains('rssStarDao.get('), isTrue);
    expect(body.contains('rssStarDao.deleteRssStar('), isTrue);
    expect(body.contains('rssStarDao.insertRssStar('), isTrue);
  });
}
