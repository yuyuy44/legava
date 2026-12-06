import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P2-B 护栏：在线导入 /autoTask 路径、readConfig 确认、
/// determineType 统一识别、group: 过滤、验证码鉴权、配置回滚。
void main() {
  test('在线导入含 /autoTask 路径与 readConfig 确认', () {
    final src = File('lib/ui/association/on_line_import_activity.dart')
        .readAsStringSync();
    expect(src.contains("case '/autoTask':"), isTrue);
    expect(src.contains('ImportAutoTaskDialog('), isTrue);
    expect(src.contains('confirm_read_config_import'), isTrue);
    expect(src.contains('cancelReadConfigImport()'), isTrue);
  });

  test('determineType 复用统一识别而非重复判定', () {
    final src = File('lib/ui/association/on_line_import_view_model.dart')
        .readAsStringSync();
    expect(src.contains('return detectImportType(map);'), isTrue);
    // 不应再有散落的 pattern/themeName 判定
    final detect = src.substring(src.indexOf('Future<String?> determineType'));
    expect(detect.contains("map.containsKey('themeName')"), isFalse);
  });

  test('书源导入支持 group: 前缀精确过滤', () {
    final src = File('lib/ui/association/import_book_source_view_model.dart')
        .readAsStringSync();
    expect(src.contains("key.startsWith('group:')"), isTrue);
    expect(src.contains('splitNotBlankRegex('), isTrue);
    expect(src.contains('AppPattern.splitGroupRegex.pattern'), isTrue);
  });

  test('WebSocket 搜索连接使用独立搜索状态', () {
    final src = File('lib/web/socket/book_search_websocket.dart')
        .readAsStringSync();
    expect(src.contains('ProviderContainer('), isTrue);
    expect(src.contains('parent: appContainer'), isTrue);
    expect(src.contains('searchModelProvider.overrideWith('), isTrue);
    expect(src.contains('_requestReceived'), isTrue);
    expect(src.contains('认证超时'), isTrue);
    expect(src.contains('_cleanedUp'), isTrue);
  });

  test('RSS 文章投影保留类型与播放进度', () {
    final dao = File('lib/data/dao/rss_article_dao.dart').readAsStringSync();
    final start = dao.indexOf('SELECT t1.link, t1.sort');
    final end = dao.indexOf('FROM rssArticles as t1', start);
    final projection = dao.substring(start, end);
    expect(projection.contains('t1.type'), isTrue);
    expect(projection.contains('t1.dur_pos'), isTrue);
    expect(dao.contains("durPos: row.data['dur_pos'] as int? ?? 0"), isTrue);
  });

  test('正文图片预览复用 PhotoDialog 的缓存与鉴权链路', () {
    final src = File('lib/ui/book/read/page/page_view.dart').readAsStringSync();
    expect(src.contains('PhotoDialog(src: imageUrl'), isTrue);
    expect(src.contains('sourceOrigin: sourceOrigin'), isTrue);
    expect(src.contains('Image.network('), isFalse);

    final dialog = File('lib/ui/widget/dialog/photo_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains('BookHelp.getImage(book, widget.src)'), isTrue);
    expect(dialog.contains('if (!mounted) return;'), isTrue);
  });

  test('封面显示与缓存清理复用同一个 provider', () {
    final src = File('lib/ui/widget/image/cover_image_view.dart')
        .readAsStringSync();
    expect(src.contains('ImageProvider<Object>? _imageProvider;'), isTrue);
    expect(src.contains('_imageProvider ??= _getImageProvider('), isTrue);
    expect(src.contains('image: provider,'), isTrue);
    expect(
      src.contains('RustNetworkImageProvider(path, headers: headers)'),
      isFalse,
    );
  });

  test('验证码图用带源鉴权的图片 provider', () {
    final src = File('lib/ui/association/verification_code_dialog.dart')
        .readAsStringSync();
    expect(src.contains('RustNetworkImageProvider('), isTrue);
    expect(src.contains('sourceOrigin: widget.sourceOrigin'), isTrue);
    expect(src.contains('Image.network('), isFalse);
  });

  test('阅读配置导入有事务回滚与最少配置兜底', () {
    final src = File('lib/ui/association/on_line_import_view_model.dart')
        .readAsStringSync();
    final m = src.substring(src.indexOf('Future<void> importReadConfig'));
    expect(
      m.contains('final previous = ReadBookConfig.configList.toList()'),
      isTrue,
    );
    expect(m.contains('ReadBookConfig.configList.length < 5'), isTrue);
    expect(m.contains('ReadBookConfig.resetAll()'), isTrue);
    expect(m.contains('..addAll(previous)'), isTrue);
  });

  test('8 语言含 readConfig 确认文案', () {
    for (final lang in ['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi']) {
      final s = File('assets/i18n/$lang.json').readAsStringSync();
      expect(
        s.contains('"confirm_read_config_import"'),
        isTrue,
        reason: '$lang 缺确认文案',
      );
    }
  });
}
