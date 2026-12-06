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

  test('段评图标配置变更时释放位图但淘汰时不立即释放', () {
    final loader = File('lib/helpers/read/review_icon_loader.dart')
        .readAsStringSync();
    expect(loader.contains('image?.dispose();'), isTrue);
    final trim = loader.substring(
      loader.indexOf('static void _trim()'),
      loader.indexOf('/// 配置变更时清空'),
    );
    expect(trim.contains('dispose()'), isFalse);
  });

  test('数据库迁移不重复执行 91→92', () {
    final migrations = File('lib/data/database_migrations.dart')
        .readAsStringSync();
    final start = migrations.indexOf('case 90:');
    final end = migrations.indexOf('case 91:', start);
    final body = migrations.substring(start, end);
    expect(body.contains('_migration_90_91(db)'), isTrue);
    expect(body.contains('_migration_91_92(db)'), isFalse);
  });

  test('目录可见章节列表按状态身份缓存', () {
    final fragment = File('lib/ui/book/toc/chapter_list_fragment.dart')
        .readAsStringSync();
    expect(fragment.contains('_visibleChaptersCache'), isTrue);
    expect(fragment.contains('identical(_visibleChaptersSource'), isTrue);
    expect(fragment.contains('identical(_visibleChaptersFolded'), isTrue);
  });

  test('MCP 批量先分发通知并缓存地址检查', () {
    final web = File('lib/services/web_service.dart').readAsStringSync();
    expect(web.contains('final requests = <Map<String, dynamic>>[];'), isTrue);
    expect(web.contains("if (raw['id'] == null)"), isTrue);
    expect(web.contains('_mcpLocalAddresses ??= localInetAddresses()'), isTrue);
    expect(web.contains('McpSseHub.has(sessionId)'), isTrue);
  });

  test('JS 桥与 ffi 热路径复用资源', () {
    final gate = File('lib/utils/js_engine/isolate_gate.dart')
        .readAsStringSync();
    expect(gate.contains('slot.value = -1;'), isTrue);
    final evaluator = File('lib/utils/js_engine/worker_js_evaluator.dart')
        .readAsStringSync();
    expect(evaluator.contains('if (!_gateReleased)'), isTrue);
    final bridge = File('lib/helpers/js_bridge.dart').readAsStringSync();
    expect(
      bridge.contains('final Map<String, SymmetricCrypto> cryptoHandles'),
      isTrue,
    );
    expect(bridge.contains('void dispose() {'), isTrue);
    final manager = File('lib/utils/js_engine/js_engine_manager.dart')
        .readAsStringSync();
    expect(manager.contains('_bridge?.dispose();'), isTrue);
    final http = File('lib/utils/sync_http_rust.dart').readAsStringSync();
    expect(http.contains('class _RustSymbols'), isTrue);
    expect(http.contains('_symbolsFor(lib)'), isTrue);
    final rpc = File('lib/helpers/webview/web_js_rpc_bridge.dart')
        .readAsStringSync();
    expect(rpc.contains('_parsedSourceLoaded'), isTrue);
  });

  test('恢复与批量删除走批量查询及事务写入', () {
    final restore = File('lib/helpers/storage/restore.dart').readAsStringSync();
    expect(restore.contains('_getBooksByUrls('), isTrue);
    expect(restore.contains('insertBook(booksList: restorable)'), isTrue);
    expect(
      restore.contains('insertReadRecord(recordList: mergedRecords)'),
      isTrue,
    );

    final memo = File('lib/data/dao/book_memo_dao.dart').readAsStringSync();
    expect(memo.contains('currentByUrl'), isTrue);
    expect(memo.contains('insertAllOnConflictUpdate('), isTrue);

    final rule = File('lib/services/rule_update_service.dart')
        .readAsStringSync();
    expect(rule.contains('getBookSources('), isTrue);
    expect(rule.contains('getRssSources('), isTrue);
    expect(rule.contains('findByIds('), isTrue);
    expect(rule.contains('previewChanged'), isTrue);

    final cache = File('lib/data/dao/cache_dao.dart').readAsStringSync();
    expect(cache.contains("key GLOB '"), isTrue);
    final book = File('lib/data/dao/book_dao.dart').readAsStringSync();
    expect(book.contains('selectOnly(books)'), isTrue);
    final search = File('lib/data/dao/search_book_dao.dart').readAsStringSync();
    expect(search.contains('chunkSize = 900'), isTrue);
    final source = File('lib/data/dao/book_source_dao.dart').readAsStringSync();
    expect(source.contains('clearCheckStatuses(urls)'), isTrue);
    final repo = File('lib/data/repository/check_status_repository.dart')
        .readAsStringSync();
    expect(repo.contains('static Future<void> deleteAll('), isTrue);
  });

  test('图片缓存按书隔离并安全释放', () {
    final loader = File('lib/helpers/read/read_image_loader.dart')
        .readAsStringSync();
    expect(loader.contains('String keyOf(String src, Book book)'), isTrue);
    expect(loader.contains('image.dispose();'), isTrue);
    expect(loader.contains('static ui.Image? retain('), isTrue);
    expect(loader.contains('static void release('), isTrue);

    final column = File(
      'lib/view_models/read/page/entities/column/image_column.dart',
    ).readAsStringSync();
    expect(column.contains('final String? bookUrl;'), isTrue);
    expect(
      column.contains('ReadImageLoader.cached(src, bookUrl: bookUrl)'),
      isTrue,
    );
  });

  test('目录搜索使用代次保护且刷新清空标题映射', () {
    final vm = File('lib/ui/book/toc/toc_view_model.dart').readAsStringSync();
    expect(vm.contains('int _searchGeneration = 0;'), isTrue);
    expect(vm.contains('final generation = ++_searchGeneration;'), isTrue);
    expect(vm.contains('if (generation != _searchGeneration) return;'), isTrue);
    expect(vm.contains('displayTitleMap: const {},'), isTrue);
  });

  test('位图缓存设置即时生效且路径判断跨平台', () {
    final config = File('lib/ui/config/other_config_fragment.dart')
        .readAsStringSync();
    expect(
      config.contains('ImageProviderManager.updateCacheSize(value)'),
      isTrue,
    );
    final provider = File('lib/models/image_provider.dart').readAsStringSync();
    expect(
      provider.contains('currentSizeBytes > imageCache.maximumSizeBytes'),
      isTrue,
    );
    final utils = File('lib/utils/file_utils.dart').readAsStringSync();
    expect(utils.contains('static bool isAbsolutePath(String path)'), isTrue);
    expect(utils.contains("RegExp(r'^[A-Za-z]:[\\\\/]')"), isTrue);
    final cover = File('lib/models/book_cover.dart').readAsStringSync();
    expect(cover.contains('FileUtils.isAbsolutePath(path)'), isTrue);
  });

  test('文件缓存以 UTF-8 写入文本', () {
    final cache = File('lib/helpers/cache_manager.dart').readAsStringSync();
    expect(cache.contains('utf8.encode(value)'), isTrue);
    expect(cache.contains('value.codeUnits'), isFalse);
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
