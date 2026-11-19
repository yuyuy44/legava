import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RSS 视频链路护栏（阶段 0+1）
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('RssReadRecordDao 有 durPos 更新方法（insertOrIgnore 不会更新）', () {
    final src = read('lib/data/dao/rss_read_record_dao.dart');
    expect(src.contains('Future<void> updateRecordDurPos('), isTrue);
    final start = src.indexOf('Future<void> updateRecordDurPos(');
    expect(
      src.substring(start, start + 500).contains('RssReadRecordsCompanion'),
      isTrue,
    );
  });

  test('RssStar.toRssArticle 保留 type/durPos', () {
    final src = read('lib/data/entities/rss_star.dart');
    final start = src.indexOf('RssArticle toRssArticle()');
    final body = src.substring(start, start + 500);
    expect(body.contains('type: type'), isTrue);
    expect(body.contains('durPos: durPos'), isTrue);
  });

  test('正文 HTML 注入 video 点击脚本（legadovideo scheme）', () {
    final src = read('lib/ui/rss/read/read_rss_view_model.dart');
    expect(src.contains('legadovideo://'), isTrue);
    expect(src.contains("querySelectorAll('video')"), isTrue);
    // 注入脚本不能被"无源样式"分支丢掉
    final start = src.indexOf('static String buildContentHtml(');
    final body = src.substring(start);
    expect(body.contains('if (!hasStyle) return withVideoClick;'), isTrue);
  });

  test('阅读页导航拦截 legadovideo 并打开播放页', () {
    final src = read('lib/ui/rss/read/read_rss_activity.dart');
    final start = src.indexOf('Future<NavigationDecision> _handleNavigationRequest(');
    final body = src.substring(start, start + 1200);
    expect(body.contains("uri.scheme == 'legadovideo'"), isTrue);
    expect(body.contains('VideoPlayerActivity('), isTrue);
    expect(body.contains('NavigationDecision.prevent'), isTrue);
  });

  test('播放页有 RSS 分支：直链播放 + 进度读写 rssRecord/star', () {
    final src = read('lib/ui/video/video_player_activity.dart');
    expect(src.contains('bool get _isRssMode'), isTrue);
    expect(src.contains('_loadRssStartPosition()'), isTrue);
    expect(src.contains('rssStarDao.get(origin, record)'), isTrue);
    expect(src.contains('rssReadRecordDao.getRecord(record, origin)'), isTrue);
    expect(src.contains('rssReadRecordDao.updateRecordDurPos('), isTrue);
    // RSS 模式不写 Book 进度
    final start = src.indexOf('Future<void> _saveProgress()');
    expect(src.substring(start, start + 900).contains('bookDao.updateBook'), isFalse);
  });
}
