import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('检验状态支持本端未兼容筛选', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains("'NOT_COMPATIBLE'"), isTrue);
    expect(
      activity.contains("'source_check_not_compatible'.getString(context)"),
      isTrue,
    );

    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains("normalizedFilter == 'NOT_COMPATIBLE'"), isTrue);
    expect(vm.contains('MissingPackageCollector.compatGroup'), isTrue);

    for (final locale in [
      'zh',
      'en',
      'zh_TW',
      'zh_HK',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(
        data['source_check_not_compatible'],
        isA<String>(),
        reason: locale,
      );
    }
  });

  test('三条入口统一经协调器申请并启动会话', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    final api = read('lib/api/controller/book_source_check_controller.dart');
    final mcp = read('lib/web/mcp/mcp_tool_server.dart');
    final coordinator = read('lib/services/check_session_coordinator.dart');
    for (final source in [activity, api, mcp]) {
      expect(source.contains('CheckSessionCoordinator.acquire()'), isTrue);
      expect(source.contains('CheckSessionCoordinator.start('), isTrue);
    }
    expect(coordinator.contains('static int? acquire()'), isTrue);
    expect(coordinator.contains('static bool start('), isTrue);
    expect(coordinator.contains('required int session'), isTrue);
  });

  test('管理页状态不再副本保存检验状态', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('final Map<String, String> checkStatuses;'), isFalse);
    expect(vm.contains('this.checkStatuses'), isFalse);
    expect(vm.contains('state.copyWith(checkStatuses:'), isFalse);
    expect(vm.contains('Future<void> loadCheckStatuses()'), isTrue);
  });

  test('会话快照读取不做全量 Map 拷贝', () {
    final debug = read('lib/models/debug.dart');
    final start = debug.indexOf('static CheckSourceSnapshot getCheckSnapshot(');
    final end = debug.indexOf('/// 最近 4 个已完成会话', start);
    final body = debug.substring(start, end);
    expect(body.contains('Map<String, String>.of('), isFalse);
    expect(body.contains('Map<String, CheckSourceResult>.of('), isFalse);
    expect(body.contains('for (final url in sourceUrls)'), isTrue);
  });

  test('列表订阅捕获当次筛选与排序参数', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    final start = vm.indexOf('void _subscribeToSources()');
    final end = vm.indexOf('static bool _sourcesEqualByOrder', start);
    final body = vm.substring(start, end);
    for (final value in [
      'final searchKey = state.searchKey;',
      'final checkStatusFilter = state.checkStatusFilter;',
      'final sortType = state.sortType;',
      'final sortAscending = state.sortAscending;',
      'final stream = _getSearchStream(searchKey);',
      '_sortSources(filtered, sortType, sortAscending)',
    ]) {
      expect(body.contains(value), isTrue, reason: value);
    }
  });

  test('分组管理使用批量事务写入', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    for (final method in ['addGroup(', 'delGroup(', 'upGroup(']) {
      final start = vm.indexOf('Future<void> $method');
      expect(start, greaterThanOrEqualTo(0), reason: method);
      final end = vm.indexOf('\n  }', start);
      expect(
        vm.substring(start, end).contains('await _bookSourceDao.upGroups('),
        isTrue,
        reason: method,
      );
    }
  });

  test('通知进度节流不拦截最终进度', () {
    final notification = read(
      'lib/helpers/notification/check_source_notification.dart',
    );
    expect(notification.contains('_progressThrottle'), isTrue);
    expect(
      notification.contains('isFinal = total > 0 && completed >= total'),
      isTrue,
    );
    expect(notification.contains('if (!isFinal &&'), isTrue);
    expect(notification.contains('CheckSourceNotification.finish('), isFalse);
  });

  test('启动校验失败不清空已有进度', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    final start = activity.indexOf(
      'final started = CheckSessionCoordinator.start(',
    );
    final end = activity.indexOf('if (!context.mounted) return;', start);
    final body = activity.substring(start, end);
    expect(
      body.indexOf('_clearCheckSnackBars()'),
      greaterThan(body.indexOf('if (!started)')),
    );
  });

  test('UI 校验会话具备归属与异常清理', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('RestorableInt _restoredCheckSession'), isTrue);
    expect(activity.contains('sessionId: _checkSessionId'), isTrue);
    expect(activity.contains('void _stopOwnCheck()'), isTrue);
    expect(activity.contains('CheckSessionCoordinator.stop(session)'), isTrue);
    expect(activity.contains('CheckSessionCoordinator.abandon('), isTrue);

    final api = read('lib/api/controller/book_source_check_controller.dart');
    expect(api.contains('CheckSessionCoordinator.abandon(session)'), isTrue);
  });

  test('关闭书架数量开关时取消监听', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    final start = vm.indexOf('Future<void> _loadBookshelfCounts()');
    final end = vm.indexOf('/// 填充服务层的持久化校验状态入口', start);
    final body = vm.substring(start, end);
    expect(body.contains('_cancelBookshelfCountListener?.call();'), isTrue);
    expect(body.contains('_cancelBookshelfCountListener = null;'), isTrue);
    expect(
      body.contains('_cancelBookshelfCountListener ??= observeEvent('),
      isTrue,
    );
  });

  test('校验中列表项按 300ms 刷新', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('Duration(milliseconds: 300)'), isTrue);
    expect(activity.contains('ValueListenableBuilder<int>('), isTrue);
    expect(activity.contains('valueListenable: _checkRowTick'), isTrue);
    expect(activity.contains('_startCheckRowRefreshTimer();'), isTrue);
    expect(activity.contains('_stopCheckRowRefreshTimer();'), isTrue);
  });

  test('筛选态保留书源管理公共按钮', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('buildManageActions'), isTrue);
    expect(activity.contains("value: 'sort_desc'"), isTrue);
    expect(activity.contains("value: 'group_manage'"), isTrue);
    expect(activity.contains("value: 'more_options'"), isFalse);
    expect(activity.contains("tooltip: 'more_options'"), isTrue);
    // 筛选态与普通态都引用公共按钮方法。
    expect(
      RegExp(r'\.\.\.buildManageActions\(context, state, ref\)')
          .allMatches(activity)
          .length,
      2,
    );
    expect(activity.contains('const Duration(milliseconds: 1200)'), isTrue);
    expect(activity.contains('_checkSnackBarIsFinal'), isTrue);
  });

  test('子弹窗不关闭父弹窗', () {
    final sourceManage = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(sourceManage.contains('Widget _buildResultButton'), isTrue);
    expect(RegExp(r'Widget _buildResultButton').hasMatch(sourceManage), isTrue);
    expect(
      !sourceManage.contains(
        'Navigator.pop(ctx);\n                  _showMissingPackagesDialog',
      ),
      isTrue,
    );

    final importSource = read(
      'lib/ui/association/import_book_source_dialog.dart',
    );
    expect(
      !importSource.contains(
        'Navigator.pop(ctx);\n                  unawaited(_showRulePicker',
      ),
      isTrue,
    );

    for (final path in [
      'lib/ui/book/read/config/speak_engine_dialog.dart',
      'lib/ui/book/read/config/speak_engine_list_dialog.dart',
    ]) {
      final text = read(path);
      expect(text.contains('setDialogState(() {});'), isTrue, reason: path);
      expect(
        !text.contains(
          'Navigator.of(dialogContext).pop();\n                                _importOnline();',
        ),
        isTrue,
        reason: path,
      );
    }
  });
  test('书源管理首屏不与大字段迁移竞争', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('Future.microtask(_subscribeToSources)'), isTrue);
    expect(vm.contains('const BookSourceManageState(isLoading: true)'), isTrue);
    final main = read('lib/main.dart');
    expect(
      main.contains('appContainer.read(bookSourceManageProvider)'),
      isTrue,
    );
    expect(vm.contains('_firstListLoaded'), isTrue);

    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(dao.contains('getGroupMigrationRows()'), isTrue);
    expect(dao.contains('SELECT book_source_url, book_source_group'), isTrue);
    expect(dao.contains('upGroups(Map<String, String> groups)'), isTrue);

    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('getGroupMigrationRows()'), isTrue);
    expect(service.contains('bookSourceDao.allPart'), isTrue);
  });
}
