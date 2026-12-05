import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('校验结果弹窗支持持久化回退与四类状态', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('getPersistedResults()'), isTrue);
    expect(service.contains("'NOT_COMPLETED'"), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    final dialog = activity.substring(
      activity.indexOf('Future<void> _showCheckResultDialog('),
      activity.indexOf('/// 从书源分组里挑出'),
    );
    expect(dialog.contains('getPersistedResults()'), isTrue);
    expect(dialog.contains('recentFinishedCheckSnapshots'), isTrue);
    expect(dialog.contains('resultsFromSnapshot('), isTrue);
    expect(dialog.contains("'recent_check_result'.getString(context)"), isTrue);
    expect(dialog.contains('DropdownButton<int>'), isTrue);
    expect(dialog.contains("countOf(results, 'PASSED')"), isTrue);
    expect(dialog.contains("countOf(results, 'FAILED')"), isTrue);
    expect(dialog.contains("countOf(results, 'UNCHECKABLE')"), isTrue);
    expect(dialog.contains("countOf(results, 'NOT_COMPLETED')"), isTrue);
    expect(dialog.contains('Icons.help_outline'), isTrue);
  });

  test('检验状态直接使用 JOIN 视图字段', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('source.checkStatus.toUpperCase()'), isTrue);
    final subscribe = vm.substring(
      vm.indexOf('void _subscribeToSources()'),
      vm.indexOf('static bool _sourcesEqualByOrder'),
    );
    expect(subscribe.contains('unawaited(_loadCheckStatuses());'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('checkStatus: source.checkStatus,'), isTrue);
    expect(activity.contains("'status': source.checkStatus,"), isTrue);
  });

  test('列表构建只取一次 pendingUrls', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(
      activity.contains('final pendingUrls = checkSourceService.pendingUrls;'),
      isTrue,
    );
    expect(
      activity.contains(
        'isPendingCheck: pendingUrls.contains(source.bookSourceUrl)',
      ),
      isTrue,
    );
  });

  test('缓存批量查询按 SQLite 上限分片', () {
    final dao = read('lib/data/dao/cache_dao.dart');
    expect(dao.contains('_queryChunkSize = 900'), isTrue);
    expect(dao.contains('i += _queryChunkSize'), isTrue);
    expect(dao.contains('t.key.isIn(chunk)'), isTrue);
  });

  test('书源管理列表流携带校验 Revision', () {
    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(dao.contains('Stream<List<BookSourcePart>> _watchParts('), isTrue);
    for (final method in [
      'flowAll() ',
      'flowSearch(String searchKey) ',
      'flowEnabled() ',
      'flowDisabled() ',
      'flowLogin() ',
      'flowNoGroup() ',
      'flowGroupSearch(String searchKey) ',
      'flowSearchWithCheckDetail(String searchKey) ',
      'flowEnabledExplore() ',
      'flowDisabledExplore() ',
    ]) {
      final start = dao.indexOf('  Stream<List<BookSourcePart>> $method');
      expect(start, greaterThanOrEqualTo(0), reason: method);
      final end = dao.indexOf('\n  ///', start);
      final body = dao.substring(start, end);
      expect(body.contains('_watchParts('), isTrue, reason: method);
    }
  });

  test('检验状态筛选统一按大写比较', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('source.checkStatus.toUpperCase()'), isTrue);
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains("'source_check_all'.getString(context)"), isTrue);
  });

  test('书源管理与校验剩余未对齐项已修复', () {
    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(dao.contains("OR COALESCE(c.detail, '') LIKE ?"), isTrue);
    expect(dao.contains('attachedDatabase.bookSourceCheckStates'), isTrue);

    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('state.visibleSelectedSources'), isTrue);
    expect(vm.contains('_getBookSourcesForExport'), isFalse);
    expect(vm.contains('static String get enabled'), isTrue);
    expect(vm.contains('Future<void> persistOrder()'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('currentState.visibleSelectedSources'), isTrue);
    expect(activity.contains('RestorationMixin'), isTrue);

    final api = read('lib/api/controller/book_source_check_controller.dart');
    expect(api.contains('bookSourceQueryChunkSize = 900'), isTrue);
    expect(api.contains('_getBookSourcesChunked('), isTrue);
    expect(api.contains('putIfAbsent('), isTrue);

    final mcp = read('lib/web/mcp/mcp_tool_server.dart');
    expect(mcp.contains("'search': {"), isTrue);
    expect(mcp.contains('_tryAcquireDebugMutex()'), isTrue);
    expect(mcp.contains('CheckSessionCoordinator.acquire()'), isTrue);
    expect(mcp.contains('Debug.getCheckSnapshot('), isTrue);
    expect(mcp.contains('Debug.getCheckSnapshot('), isTrue);
    expect(mcp.contains('Debug.takeCheckSnapshot('), isFalse);
    expect(mcp.contains('notifications/cancelled'), isTrue);
  });

  test('校验登记失败保留日志', () {
    final service = read('lib/services/check_source_service.dart');
    final start = service.indexOf('static Future<String?> beginCheck(');
    final end = service.indexOf('/// 原子写回单源校验结果', start);
    final body = service.substring(start, end);
    expect(body.contains('catch (e)'), isTrue);
    expect(body.contains('AppLog().put('), isTrue);
    expect(body.contains("'校验登记失败"), isTrue);
  });
}
