import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 浏览器搜索设置、建议与历史展示开关护栏
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('浏览器地址栏清除与前往按钮仅有内容时显示', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    final start = source.indexOf('Widget _buildSearchBar');
    final body = source.substring(start);
    expect(body.contains('ValueListenableBuilder<TextEditingValue>('), isTrue);
    expect(body.contains('value.text.isEmpty'), isTrue);
    expect(body.contains("tooltip: 'clear'"), isTrue);
    expect(body.contains("tooltip: 'go'"), isTrue);
    expect(body.contains("tooltip: 'history'"), isTrue);
  });

  test('浏览器设置使用下拉框选择引擎、建议来源与搜索框位置', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    expect(source.contains('DropdownButtonFormField<T>'), isTrue);
    expect(
      source.contains("'suggestion_follow_engine'.getString(context)"),
      isTrue,
    );
    expect(
      source.contains("'suggestion_custom_endpoint'.getString(context)"),
      isTrue,
    );
    expect(source.contains("value: 'follow'"), isTrue);
    expect(source.contains("value: 'custom'"), isTrue);
    expect(source.contains("value: 'top'"), isTrue);
    expect(source.contains("value: 'bottom'"), isTrue);
    expect(source.contains('browserSearchSuggestions = true'), isTrue);
    expect(
      source.contains('browserSearchSuggestionUrl = customSuggestionUrl'),
      isTrue,
    );
    expect(source.contains('hintText: defaultSuggestionUrl'), isTrue);
    final settingsStart = source.indexOf('Future<void> _showSettings()');
    final settings = source.substring(
      settingsStart,
      source.indexOf('_suggestions.value = const [];', settingsStart),
    );
    expect(settings.contains('maintainSize: true'), isFalse);
    expect(settings.contains('SwitchListTile('), isFalse);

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
      expect(data['suggestion_follow_engine'], isA<String>(), reason: locale);
      expect(data['suggestion_custom_endpoint'], isA<String>(), reason: locale);
    }

    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('browserSearchSuggestions'), isTrue);
    expect(config.contains('browserSearchSuggestionUrl'), isTrue);
    expect(config.contains('kSearchSuggestionUrls'), isTrue);
    expect(config.contains("contains('%s')"), isTrue);
    expect(config.contains('browserSearchSuggestionsMigrated'), isTrue);
  });

  test('历史显示开关带文字标签', () {
    final source = read('lib/ui/widget/history_toggle.dart');
    expect(source.contains("AppI18n.t('show_search_history')"), isTrue);
    expect(source.contains('SwitchListTile('), isTrue);
  });

  test('无效 Future 关键词不会写入搜索或 URL', () {
    final util = read('lib/utils/search_keyword.dart');
    expect(util.contains('value is Future'), isTrue);
    expect(util.contains("instance of 'future"), isTrue);

    final jsExt = read('lib/helpers/js_extensions.dart');
    expect(jsExt.contains('SearchKeywordInput.clean(key)'), isTrue);
    final search = read('lib/ui/book/search/book_search_activity.dart');
    expect(search.contains('SearchKeywordInput.clean(rawKey)'), isTrue);
    final analyzeUrl = read('lib/models/analyze_rule/analyze_url.dart');
    expect(analyzeUrl.contains('_jsResultToString'), isTrue);
  });

  test('输入时始终显示当前输入项作为即时候选', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    expect(source.contains('class _SuggestionItem'), isTrue);
    expect(source.contains('isSearchAction'), isFalse);
    expect(source.contains('final local = <_SuggestionItem>['), isTrue);
    expect(
      source.contains('_suggestions.value = local.take(8).toList();'),
      isTrue,
    );
    expect(
      source.contains('browserSearchSuggestionsMigrated'),
      isFalse,
      reason: '迁移标记属于 AppConfig，不应散落在页面',
    );
  });

  test('搜索引擎建议兼容 JSON / JSONP / HTML 响应', () {
    final parser = read('lib/helpers/browser/search_suggestion_parser.dart');
    expect(parser.contains('class SearchSuggestionParser'), isTrue);
    expect(parser.contains('jsonDecode(body)'), isTrue);
    expect(parser.contains(r"\bs\s*:\s*(\[[\s\S]*?\])"), isTrue);
    expect(parser.contains('_decodeUnquotedJson'), isTrue);
    expect(parser.contains(r'query="([^"]+)"'), isTrue);

    final page = read('lib/ui/browser/browser_home_page.dart');
    expect(page.contains('AppCharset.getByName'), isTrue);
    expect(page.contains("AppLog().put('搜索建议"), isFalse);
  });

  test('历史显示开关统一放在历史区域右侧', () {
    for (final path in [
      'lib/ui/browser/browser_home_page.dart',
      'lib/ui/book/search/book_search_activity.dart',
      'lib/ui/widget/dialog/import_url_dialog.dart',
      'lib/ui/book/read/config/speak_engine_dialog.dart',
      'lib/ui/book/read/config/speak_engine_list_dialog.dart',
    ]) {
      final source = read(path);
      expect(source.contains('HistoryToggle('), isTrue, reason: path);
    }

    final browser = read('lib/ui/browser/browser_home_page.dart');
    expect(browser.contains("'show_search_history'.getString"), isFalse);
    expect(browser.contains('search_engine_suggestions'), isTrue);
  });

  test('状态切换弹窗保留占位高度', () {
    final browser = read('lib/ui/browser/browser_home_page.dart');
    expect(browser.contains('height: dialogHeight'), isTrue);
    expect(browser.contains('height: dialogHeight'), isTrue);

    for (final path in [
      'lib/ui/widget/dialog/import_url_dialog.dart',
      'lib/ui/book/read/config/speak_engine_dialog.dart',
      'lib/ui/book/read/config/speak_engine_list_dialog.dart',
      'lib/ui/main/bookshelf/base_bookshelf_fragment.dart',
      'lib/ui/video/video_settings_dialog.dart',
    ]) {
      final source = read(path);
      expect(source.contains('maintainSize: true'), isTrue, reason: path);
    }
  });

  test('移动端快捷输入栏已接入浏览器与源编辑器', () {
    final pubspec = read('pubspec.yaml');
    expect(pubspec.contains('keyboard_actions:'), isTrue);

    final shortcuts = read('lib/ui/widget/keyboard/keyboard_shortcut_bar.dart');
    for (final value in [
      'https://',
      'www.',
      '.',
      '/',
      '.com',
      '?',
      '=',
      '&',
      '#',
      ':',
    ]) {
      expect(shortcuts.contains("value: '$value'"), isTrue, reason: value);
    }
    expect(shortcuts.contains("key: '@js:'"), isTrue);
    expect(shortcuts.contains("value: '<js></js>'"), isTrue);
    expect(shortcuts.contains("key: '@'"), isTrue);
    expect(shortcuts.contains('Width = double.infinity'), isFalse);
    expect(shortcuts.contains('width: double.infinity'), isTrue);
    expect(shortcuts.contains('Row('), isTrue);
    expect(shortcuts.contains('keyboardRowsNotifier'), isTrue);
    expect(shortcuts.contains('KeyboardShortcutBar.grid('), isTrue);

    final browserHome = read('lib/ui/browser/browser_home_page.dart');
    expect(browserHome.contains('KeyboardActions('), isTrue);
    expect(browserHome.contains('enabled: true'), isTrue);
    expect(browserHome.contains('KeyboardShortcutBar.browserFooter'), isTrue);
    expect(browserHome.contains('showBar: false'), isTrue);

    final chromeBar = read('lib/ui/widget/browser/browser_chrome_bar.dart');
    expect(chromeBar.contains('KeyboardShortcutBar.browserFooter'), isTrue);
    expect(chromeBar.contains('showBar: false'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('KeyboardShortcutBar.sourceEditorFooter'), isTrue);
    expect(codeView.contains('showBar: false'), isTrue);
    expect(codeView.contains('KeyboardAssistsRepository().all()'), isTrue);

    // 源编辑列表里的 CodeView 不再重复挂 footer，页面级 KeyboardToolPop 统一负责。
    final bookAdapter = read(
      'lib/ui/book/source/edit/book_source_edit_adapter.dart',
    );
    expect(bookAdapter.contains('enableKeyboardShortcuts: false'), isTrue);

    // 源编辑普通输入框复用 KeyboardToolPop，焦点跟随全局主焦点。
    final toolPop = read('lib/ui/widget/keyboard/keyboard_tool_pop.dart');
    expect(toolPop.contains('FocusManager.instance.addListener'), isTrue);
    expect(toolPop.contains('KeyboardShortcutBar.grid('), isTrue);
    expect(toolPop.contains("item.key == '@js:'"), isFalse);
    expect(toolPop.contains('withRequiredSourceAssists'), isTrue);
    expect(toolPop.contains("const Text('❓'"), isFalse);
    expect(toolPop.contains("Icons.help_outline"), isTrue);
    expect(toolPop.contains("Icons.keyboard_hide"), isTrue);
    expect(toolPop.contains('findAncestorWidgetOfExactType<CodeView>'), isTrue);
    for (final path in [
      'lib/ui/book/source/edit/book_source_edit_activity.dart',
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
      'lib/ui/replace/edit/replace_edit_activity.dart',
    ]) {
      expect(
        read(path).contains('KeyboardToolPop(callback: this)'),
        isTrue,
        reason: path,
      );
    }
  });

  test('快捷栏支持 1-5 行配置', () {
    final preferKey = read('lib/constants/prefer_key.dart');
    expect(preferKey.contains("showBoardLine = 'showBoardLine'"), isTrue);

    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('keyboardRowsNotifier'), isTrue);
    expect(config.contains('int get keyboardRows'), isTrue);
    expect(config.contains('.clamp(1, 5)'), isTrue);
    expect(config.contains('keyboardHideNotifier'), isTrue);

    final shortcuts = read('lib/ui/widget/keyboard/keyboard_shortcut_bar.dart');
    expect(shortcuts.contains('hideKeyboard('), isTrue);
    expect(shortcuts.contains('keyboardHideNotifier.value++'), isTrue);

    final toolPop = read('lib/ui/widget/keyboard/keyboard_tool_pop.dart');
    expect(toolPop.contains('keyboardHideNotifier.addListener'), isTrue);
    expect(toolPop.contains('_onKeyboardHide'), isTrue);
    for (final path in [
      'lib/ui/book/source/edit/book_source_edit_activity.dart',
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
    ]) {
      expect(read(path).contains('_onTabChanged'), isTrue, reason: path);
    }
    expect(toolPop.contains('enableKeyboardShortcuts'), isTrue);
    expect(toolPop.contains('findAncestorWidgetOfExactType<CodeView>'), isTrue);
    expect(
      shortcuts.contains('MouseWheelHorizontalScroll('),
      isTrue,
      reason: 'Windows 滚轮横向滚动',
    );
    final mouseScroll = read('lib/ui/widget/mouse_drag_scroll.dart');
    expect(mouseScroll.contains('class MouseWheelHorizontalScroll'), isTrue);
    expect(mouseScroll.contains('PointerScrollEvent'), isTrue);

    final assistsConfig = read(
      'lib/ui/widget/keyboard/keyboard_assists_config.dart',
    );
    expect(assistsConfig.contains('_showRowsDialog'), isTrue);
    expect(assistsConfig.contains('setMinValue(1)'), isTrue);
    expect(assistsConfig.contains('setMaxValue(5)'), isTrue);

    for (final key in [
      'setting_show_line_number',
      'show_line_number',
      'hide_keyboard',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/zh.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(data[key], isA<String>(), reason: key);
    }
  });

  test('批量校验不会无限累积 worker runtime 与结果通道', () {
    final worker = read('lib/utils/js_engine/worker_js_evaluator.dart');
    expect(worker.contains('static const int maxScopes = 8'), isTrue);
    expect(worker.contains('usageOrder.removeAt(0)'), isTrue);
    expect(worker.contains('oldRuntime.dispose()'), isTrue);
    expect(worker.contains("'resetScopes': resetScopes"), isTrue);
    expect(worker.contains("'prelude': prelude"), isTrue);
    expect(worker.contains('preludeDoneByScope'), isTrue);
    expect(worker.contains('_collector.bridges.remove(name)'), isTrue);

    final bridge = read('lib/helpers/js_bridge.dart');
    expect(bridge.contains('void unregister(String name)'), isTrue);

    final collector = read('lib/utils/js_engine/isolate_gate.dart');
    expect(collector.contains('void unregisterBridge(String name)'), isTrue);

    expect(worker.contains('Future<void> _evalQueue'), isTrue);
    expect(
      worker.contains('bool get isError') ||
          worker.contains('evaluated.isError'),
      isTrue,
    );

    final rule = read('lib/models/analyze_rule/analyze_rule_tool.dart');
    expect(
      rule.contains('prelude: _buildBindingsScript(null, script: \'\')'),
      isTrue,
    );
    expect(rule.contains("static const String _asyncResultChannel"), isTrue);
    expect(
      rule.contains('_asyncResultWaiters[asyncResultId] = completer'),
      isTrue,
    );
    expect(rule.contains('_completeAsyncResult'), isTrue);
    expect(rule.contains('void dispose()'), isTrue);
    expect(rule.contains('runtime.dispose()'), isTrue);

    final jsSource = read('lib/helpers/js_source_runtime.dart');
    expect(jsSource.contains('String normalizeInlineJsLib('), isTrue);
  });

  test('批量校验链路释放私有 JS runtime', () {
    for (final path in [
      'lib/models/web_book/book_list.dart',
      'lib/models/web_book/book_info.dart',
      'lib/models/web_book/book_chapter_list.dart',
      'lib/models/web_book/book_content.dart',
    ]) {
      expect(
        read(path).contains('analyzeRule.dispose()'),
        isTrue,
        reason: path,
      );
    }

    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('bool _schedulerActive = false'), isTrue);
    expect(service.contains('Future<void> _runScheduler() async'), isTrue);
    expect(!RegExp(r'_processNextTask\(\)\.then').hasMatch(service), isTrue);

    final analyzeUrl = read('lib/models/analyze_rule/analyze_url.dart');
    expect(analyzeUrl.contains('analyzeRule.dispose()'), isTrue);
    expect(analyzeUrl.contains('manager.disposeSync()'), isTrue);

    final manager = read('lib/utils/js_engine/js_engine_manager.dart');
    expect(manager.contains('void disposeSync()'), isTrue);

    // 批量校验不能全局禁用 worker：iOS 上同步 JS 会阻塞主 isolate。
    expect(service.contains('WorkerJsEvaluator.enabled = false'), isFalse);
    expect(service.contains('_taskTokens'), isTrue);
    expect(service.contains('shouldPersist'), isTrue);
  });

  test('校验错误展示与注释保持单行', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('NoStackTraceException|Exception'), isTrue);
    expect(service.contains('source.addErrorComment(_errorText(e))'), isTrue);
    final source = read('lib/data/entities/book_source.dart');
    expect(source.contains("replaceAll(RegExp(r'\\s+'), ' ')"), isTrue);
    final notification = read(
      'lib/helpers/notification/check_source_notification.dart',
    );
    expect(notification.contains('presentAlert: false'), isTrue);
    expect(notification.contains('requestPermissions(alert: true'), isFalse);
  });

  test('书源校验对齐上游的调度、写回与失败分类', () {
    final service = read('lib/services/check_source_service.dart');

    expect(service.contains('Completer<void>? _slotFreed'), isTrue);
    expect(service.contains('await wake.future'), isTrue);
    expect(service.contains('int _finishedCount = 0'), isTrue);
    expect(
      !service.contains(
        '.where(\n          (t) =>\n              t.status != CheckStatus.waiting',
      ),
      isTrue,
    );

    expect(service.contains('Future<String?> beginCheck('), isTrue);
    expect(service.contains('completeCheckAtomically('), isTrue);
    expect(
      service.contains('selectedCheckRevision: task.source.checkRevision'),
      isTrue,
    );
    expect(service.contains('driftDb.transaction(() async'), isTrue);
    expect(service.contains('source_changed_skip_check_result'), isTrue);
    expect(
      service.contains(
        'final checkRevision = await beginCheck(task.source, source)',
      ),
      isTrue,
    );
    expect(service.contains('CheckSourceStatus.notCompleted, message'), isTrue);

    // 非 HTTP 源不再提前判成 UNCHECKABLE：只有全部检查通过且
    // domainUnchecked=true 时才在 _checkSource 里降级。
    expect(service.contains('bool isCheckableSource('), isFalse);
    expect(service.contains("AppI18n.t('source_not_checkable')"), isFalse);
    expect(service.contains("AppI18n.t('check_source_not_http_url')"), isTrue);
    expect(service.contains('throw NoStackTraceException('), isTrue);
    expect(
      service.contains('throw TocEmptyException(AppI18n.t(\'toc_empty\'))'),
      isTrue,
    );
    expect(service.contains('static bool _isJsCheckError('), isTrue);
    expect(service.contains("'JSError'"), isTrue);
    expect(service.contains("'TypeError'"), isTrue);
    expect(service.contains('e is! NoStackTraceException'), isTrue);

    expect(
      service.contains('if (!Debug.markCheckServiceStarted(session))'),
      isTrue,
    );
    expect(
      service.contains('succeeded: task.status != CheckStatus.failed'),
      isTrue,
    );
    expect(service.contains("checkState.status != 'NEEDS_CHECK'"), isTrue);
  });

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
    expect(vm.contains('CheckSourceService.compatMissingGroup'), isTrue);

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

  test('最近 4 次校验快照可查看', () {
    final debug = read('lib/models/debug.dart');
    expect(debug.contains('maxFinishedCheckSessions = 4'), isTrue);
    expect(debug.contains('get recentFinishedCheckSnapshots'), isTrue);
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
      expect(data['recent_check_result'], isA<String>(), reason: locale);
      expect(data['latest_check'], isA<String>(), reason: locale);
    }
  });

  test('校验分组名稳定且兼容缺口有生产者', () {
    final entity = read('lib/data/entities/book_source.dart');
    expect(entity.contains("checkGroupTimeout = '校验超时'"), isTrue);
    expect(entity.contains('canonicalizeCheckGroup'), isTrue);

    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('BookSource.checkGroupTimeout'), isTrue);
    expect(service.contains('pkgMissingNotify'), isFalse);
    expect(service.contains('recordMissingPackage('), isTrue);
    expect(service.contains('applyCompatibilityGroup('), isTrue);
    expect(service.contains('_queryChunkSize = 900'), isTrue);

    final js = read('lib/helpers/js_packages.dart');
    expect(js.contains("bridge.register('pkgMissingNotify'"), isTrue);
    expect(js.contains('pkgMissingNotify(path'), isTrue);
    expect(js.contains('injectMissingOwner'), isTrue);

    final parts = read('lib/models/analyze_rule/analyze_rule_tool_parts.dart');
    expect(parts.contains('__legavaCurrentSourceUrl'), isTrue);
    for (final path in [
      'lib/data/entities/base_source.dart',
      'lib/models/js_source/js_source_engine.dart',
      'lib/models/analyze_rule/analyze_url.dart',
      'lib/services/cache_book_service.dart',
    ]) {
      expect(read(path).contains('injectMissingOwner('), isTrue, reason: path);
    }
    expect(service.contains('_currentMissingPackageUrl'), isFalse);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains("result['status']?.toUpperCase()"), isTrue);
    expect(activity.contains('checkStatus: source.checkStatus,'), isTrue);
    final restore = activity.substring(
      activity.indexOf('rawFilter = _restoredCheckStatusFilter.value'),
      activity.indexOf('final current = ref.read'),
    );
    expect(
      restore.contains('AppConfig.instance.showSourceCheckStatus'),
      isTrue,
    );
  });

  test('校验状态读取写入统一到仓储', () {
    final repository = read('lib/data/repository/check_status_repository.dart');
    for (final fragment in [
      'class CheckStatusSnapshot',
      'static String statusKey(String url)',
      'static String statusAtKey(String url)',
      'static String revisionKey(String url)',
      'static String logKey(String url)',
      'static Future<CheckStatusSnapshot> read(String url)',
      'static Future<Map<String, CheckStatusSnapshot>> readAll(',
      'static List<CachesCompanion> buildCaches(',
    ]) {
      expect(repository.contains(fragment), isTrue, reason: fragment);
    }

    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('CheckStatusRepository.read('), isTrue);
    expect(service.contains('CheckStatusRepository.readAll('), isTrue);
    expect(service.contains('CheckStatusRepository.buildCaches('), isTrue);

    final api = read('lib/api/controller/book_source_check_controller.dart');
    expect(api.contains('CheckStatusRepository.readAll('), isTrue);
    expect(api.contains('Map<String, CheckStatusSnapshot>'), isTrue);
    expect(api.contains('_statusCacheKey('), isFalse);
    expect(api.contains('class _CheckStateSnapshot'), isFalse);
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

  test('校验会话 token 与停止归属统一', () {
    final coordinator = read('lib/services/check_session_coordinator.dart');
    for (final fragment in [
      'static String? currentToken()',
      'static String tokenFor(int session)',
      'static int? sessionFromToken(String? token)',
      'static bool owns(int session)',
      'static bool stop(int session)',
      'static void abandon(int session)',
    ]) {
      expect(coordinator.contains(fragment), isTrue, reason: fragment);
    }

    final api = read('lib/api/controller/book_source_check_controller.dart');
    expect(api.contains('CheckSessionCoordinator.currentToken()'), isTrue);
    expect(
      api.contains('CheckSessionCoordinator.sessionFromToken(token)'),
      isTrue,
    );
    expect(api.contains('CheckSessionCoordinator.stop(session)'), isTrue);
    expect(api.contains('static final String _processToken'), isFalse);

    final mcp = read('lib/web/mcp/mcp_tool_server.dart');
    expect(mcp.contains('CheckSessionCoordinator.abandon(session)'), isTrue);
    expect(mcp.contains('CheckSessionCoordinator.stop(session)'), isTrue);
    expect(mcp.contains('var serviceRequested = false'), isFalse);
  });

  test('管理页状态不再副本保存检验状态', () {
    final vm = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(vm.contains('final Map<String, String> checkStatuses;'), isFalse);
    expect(vm.contains('this.checkStatuses'), isFalse);
    expect(vm.contains('state.copyWith(checkStatuses:'), isFalse);
    expect(vm.contains('Future<void> loadCheckStatuses()'), isTrue);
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

  test('校验对齐：会话监听器、配置联动与通知动作', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('static void addListener('), isTrue);
    expect(service.contains('static void removeListener('), isTrue);
    expect(service.contains('void _emitProgress('), isTrue);
    expect(service.contains('void _emitComplete('), isTrue);
    expect(service.contains('static Function(String message'), isFalse);
    expect(service.contains('_stoppedManually = true'), isTrue);
    expect(service.contains('notifyCurrentProgress();'), isTrue);
    expect(service.contains('bool start(List<BookSourcePart> sources'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('removeListener(this)'), isTrue);
    expect(activity.contains('addListener('), isTrue);
    expect(activity.contains("label: 'cancel'.getString(context)"), isTrue);
    expect(activity.contains('check_source_busy'), isTrue);
    expect(
      activity.contains('if (!checkSourceService.isRunning) return;'),
      isTrue,
    );

    final mcp = read('lib/web/mcp/mcp_tool_server.dart');
    expect(mcp.contains('CheckSourceService.addListener('), isTrue);
    expect(mcp.contains('completer.future.timeout('), isTrue);
    expect(mcp.contains('CheckSourceService.onProgress ='), isFalse);

    final config = read('lib/ui/config/check_source_config_dialog.dart');
    expect(config.contains('_disableInfoSection()'), isTrue);
    expect(config.contains('_infoSectionDisabled'), isTrue);
    expect(
      config.contains('if (!_checkDomain) _checkDiscovery = true;'),
      isTrue,
    );
    expect(config.contains('if (!_checkDomain) _checkSearch = true;'), isTrue);
    expect(config.contains('await CheckSource.putConfig();'), isTrue);
    expect(config.contains('unawaited(CheckSource.putConfig())'), isFalse);

    // 初始化只影响 enabled 链，不清空已保存值。
    final initBody = config.substring(
      config.indexOf('void initState() {'),
      config.indexOf('Widget build(BuildContext context)'),
    );
    expect(initBody.contains('_checkInfo = false'), isFalse);
    expect(initBody.contains('_checkCategory = false'), isFalse);
    expect(initBody.contains('_checkContent = false'), isFalse);
    expect(initBody.contains('_infoSectionDisabled = false'), isTrue);

    final debug = read('lib/models/debug.dart');
    expect(debug.contains('CheckSource.timeout + spendingTime'), isTrue);

    final api = read('lib/api/controller/book_source_check_controller.dart');
    expect(api.contains("'revision': revision ?? ''"), isTrue);
    expect(api.contains('runInTransaction'), isTrue);
    expect(api.contains('CheckSourceService.checkContentOf(current)'), isTrue);

    final notification = read(
      'lib/helpers/notification/check_source_notification.dart',
    );
    expect(notification.contains('onDidReceiveNotificationResponse'), isTrue);
    expect(notification.contains('AndroidNotificationAction('), isTrue);
    expect(notification.contains('NotificationVisibility.public'), isTrue);
    expect(notification.contains('DarwinNotificationCategory('), isTrue);
    expect(notification.contains('Permission.notification.request()'), isTrue);
    expect(notification.contains('_supported'), isTrue);
    expect(
      notification.contains('Platform.isAndroid || Platform.isIOS'),
      isTrue,
    );
    expect(notification.contains('book_source_activity.dart'), isFalse);

    // Windows 也必须走 worker；禁用 worker 会把同步 JS 放回主 isolate。
    final service2 = read('lib/services/check_source_service.dart');
    expect(service2.contains('WorkerJsEvaluator.enabled = false'), isFalse);
    expect(
      service2.contains('WorkerJsEvaluator.exploreEnabled = false'),
      isFalse,
    );
    expect(
      service2.contains('JsEngineManager.runtimeTimeoutMs = 5000'),
      isTrue,
    );

    final main = read('lib/main.dart');
    expect(main.contains('if (!Platform.isWindows)'), isFalse);
    expect(main.contains('WorkerJsEvaluator.prewarm()'), isTrue);
  });

  test('校验完成通知保留最终进度且列表状态显式刷新', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('String? _lastNotificationMessage'), isTrue);
    expect(service.contains('message: _lastNotificationMessage'), isTrue);

    final notification = read(
      'lib/helpers/notification/check_source_notification.dart',
    );
    expect(notification.contains('String? message'), isTrue);
    expect(notification.contains('body: message ??'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('loadCheckStatuses()'), isTrue);
    expect(activity.contains('_checkProgressMessage'), isTrue);
    expect(
      activity.contains('if (_checkSnackBarController != null) return;'),
      isTrue,
    );
  });

  test('校验完成短暂保留最终进度且防止跨批次清理', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('int? get lastCompletedSessionId'), isTrue);
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('const Duration(milliseconds: 1200)'), isTrue);
    expect(activity.contains('const Duration(milliseconds: 1200)'), isTrue);
    expect(activity.contains('if (!mounted) return;'), isTrue);
    expect(activity.contains('final manualStop'), isTrue);
  });

  test('校验中切换状态标签不会重新弹出进度 Snackbar', () {
    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(activity.contains('_checkSnackBarSuspended'), isTrue);
    expect(activity.contains('if (_checkSnackBarSuspended) return;'), isTrue);
    expect(activity.contains('if (checkSourceService.isRunning)'), isTrue);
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

  test('启动路径并行化且非首帧任务后移', () {
    final main = read('lib/main.dart');
    expect(main.contains('Future.wait(['), isTrue);
    expect(main.contains('AppPaths.migrateLegacyLayout()'), isTrue);
    expect(
      main.contains('WidgetsBinding.instance.addPostFrameCallback'),
      isTrue,
    );
    expect(main.contains('VideoPlayerMediaKit.ensureInitialized('), isTrue);
    final jsIntl = read('lib/helpers/js_intl.dart');
    expect(jsIntl.contains('await Future.wait('), isTrue);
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

  test('校验进度文案对齐上游 progress_show', () {
    final service = read('lib/services/check_source_service.dart');
    // 启动提示按用户确认的语义显示「开始校验」，逐源完成才显示 progress_show。
    expect(
      service.contains(
        "_emitProgress(AppI18n.t('check_source_start'), 0, _tasks.length)",
      ),
      isTrue,
    );
    expect(
      service.contains(
        'final message = I18nFmt.progressShow(sourceName, current, total);',
      ),
      isTrue,
    );
  });

  test('校验完成事件幂等且调度异常也会收尾', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('if (_completedNotified) return;'), isTrue);
    expect(service.contains('_completedNotified = true;'), isTrue);
    expect(service.contains('校验调度异常'), isTrue);
    expect(service.contains('if (!_isRunning) _finishCheckSession();'), isTrue);
    expect(service.contains('for (var i = 0; i < _tasks.length; i++)'), isTrue);
    expect(service.contains("kind.title.startsWith('ERROR:')"), isTrue);
    expect(
      service.contains('WorkerJsEvaluator.avoidMainIsolateFallback = true'),
      isTrue,
    );
  });

  test('JS worker 门闩使用墙钟超时并防止释放竞态', () {
    final gate = read('lib/utils/js_engine/isolate_gate.dart');
    expect(
      gate.contains('DateTime.now().add(Duration(milliseconds: timeoutMs))'),
      isTrue,
    );
    expect(gate.contains('slot.value = -1'), isTrue);
    final worker = read('lib/utils/js_engine/worker_js_evaluator.dart');
    expect(worker.contains('int _activeBridges = 0'), isTrue);
    expect(worker.contains('bool _gateReleased = false'), isTrue);
    expect(worker.contains('if (!_gateReleased)'), isTrue);
    expect(
      worker.contains('Future<dynamic>.sync(() => callback(args))'),
      isTrue,
    );
  });

  test('Windows 校验可暂停/继续/停止且调度会定期让出', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('bool _paused = false'), isTrue);
    expect(service.contains('Completer<void>? _resumeWaiter'), isTrue);
    expect(service.contains('void pause()'), isTrue);
    expect(
      service.contains('if (_paused) throw const _CheckPausedException();'),
      isTrue,
    );
    expect(service.contains('await Future.delayed(Duration.zero);'), isTrue);
    expect(
      service.contains('if (task.status != CheckStatus.waiting &&'),
      isTrue,
    );
    // 手动停止后立即发完成事件清理 Snackbar，并且不再刷新进度。
    expect(service.contains('bool get stoppedManually'), isTrue);
    expect(service.contains('_finishCheckSession();'), isTrue);
    expect(service.contains('if (!_isRunning) return;'), isTrue);
    expect(service.contains('if (!_isRunning) return;'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    // 上游 CHECK_SOURCE_DONE 只清消息，不自动切筛选或弹完成对话框。
    expect(activity.contains('final manualStop'), isTrue);
    expect(
      activity.contains(
        "SnackBar(\n              content: Text(buffer.toString())",
      ),
      isFalse,
    );
    expect(activity.contains('Icons.fact_check_outlined'), isTrue);
    expect(activity.contains('Widget _buildResultButton'), isTrue);
    // 校验结果按钮在检验状态行最右侧，不再占用 AppBar。
    final statusRow = activity.substring(
      activity.indexOf('Widget _buildCheckStatusFilter('),
      activity.indexOf('List<Widget> _buildCheckControlActions('),
    );
    expect(statusRow.contains('_buildResultButton(context)'), isTrue);
    expect(statusRow.contains('const Spacer()'), isTrue);
    // 下拉框固定宽度，不再 Expanded 占满整行。
    expect(statusRow.contains('width: 180'), isTrue);
    expect(statusRow.contains('Expanded('), isFalse);
    // 冷启动后从持久化校验状态恢复结果入口。
    expect(
      statusRow.contains('CheckSourceService.lastCheckStatus.isNotEmpty'),
      isTrue,
    );
    // 搜索/筛选态与普通态共用校验控制按钮，不应只在普通态出现。
    expect(
      RegExp(r'\.\.\._buildCheckControlActions\(context\)').hasMatch(activity),
      isTrue,
    );
    expect(activity.contains('..._buildCheckControlActions(context)'), isTrue);
    expect(activity.contains('Icons.pause'), isTrue);
    expect(activity.contains('Icons.play_arrow'), isTrue);
    expect(activity.contains('Icons.stop_circle_outlined'), isTrue);
    expect(activity.contains('HardwareKeyboard.instance.addHandler'), isTrue);
    expect(activity.contains('LogicalKeyboardKey.escape'), isTrue);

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
      expect(data['check_source_paused'], isA<String>(), reason: locale);
    }
  });

  test('校验书源关键词弹窗对齐上游语义', () {
    final dialog = read(
      'lib/ui/book/source/manage/book_source_activity_parts.dart',
    );
    expect(dialog.contains("'search_book_key'.getString(context)"), isTrue);
    expect(dialog.contains("'check_keyword_hint'.getString(context)"), isTrue);
    expect(dialog.contains("'check_book_source'.getString(context)"), isFalse);

    // 校验配置弹窗叠加显示，关闭后回到关键词弹窗；上游明确避免先 pop。
    expect(dialog.contains('Navigator.pop(dialogContext)'), isTrue);
    expect(
      RegExp(r"state\._showCheckSourceConfigDialog\(\);").hasMatch(dialog),
      isTrue,
    );

    final data = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(data['search_book_key'], '搜索书名、作者');
    expect(data['check_keyword_hint'], contains('校验搜索规则'));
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

  test('源编辑器选择菜单已本地化', () {
    final pubspec = read('pubspec.yaml');
    expect(pubspec.contains('path: third_party/code_forge'), isTrue);
    final menu = read('third_party/code_forge/lib/code_forge/code_area.dart');
    expect(menu.contains("'Cut'"), isFalse);
    expect(menu.contains("'Copy'"), isFalse);
    expect(menu.contains("'Paste'"), isFalse);
    expect(menu.contains("'Select All'"), isFalse);
    expect(
      menu.contains('MaterialLocalizations.of(context).cutButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).copyButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).pasteButtonLabel'),
      isTrue,
    );
    expect(
      menu.contains('MaterialLocalizations.of(context).selectAllButtonLabel'),
      isTrue,
    );
  });

  test('JS lint 复用 Rhino 箭头参数归一化且错误行稳定更新', () {
    final checker = read('lib/helpers/js_syntax_checker.dart');
    expect(checker.contains('normalizeArrowParams(code)'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('void setErrorLine('), isTrue);
    expect(codeView.contains('final textChanged = text != _lastText'), isTrue);

    final adapter = read(
      'lib/ui/book/source/edit/book_source_edit_adapter.dart',
    );
    expect(adapter.contains('_scheduleSyntaxCheck('), isTrue);
    expect(adapter.contains('state?.setErrorLine('), isTrue);
  });

  test('鼠标聚焦不清除 CodeView 外部补全候选', () {
    final codeArea = read(
      'third_party/code_forge/lib/code_forge/code_area.dart',
    );
    expect(codeArea.contains('bool get _ownsSuggestions'), isTrue);
    expect(codeArea.contains('void _clearSuggestionsIfOwned()'), isTrue);
    expect(
      codeArea.contains(
        'controller.enableLocalSuggestions || lspConfig != null',
      ),
      isTrue,
    );
    expect(codeArea.contains('_clearSuggestionsIfOwned();'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('enableLocalSuggestions: false'), isTrue);
  });

  test('书源校验完成后隐藏实时消息并用 URL Set 判断选中', () {
    final adapter = read('lib/ui/book/source/manage/book_source_adapter.dart');
    expect(adapter.contains('final debugMessage = Debug.isChecking'), isTrue);
    expect(
      adapter.contains('? (Debug.debugMessageMap[source.bookSourceUrl]'),
      isTrue,
    );

    final state = read('lib/ui/book/source/manage/book_source_view_model.dart');
    expect(state.contains('final Set<String> selectedSourceUrls'), isTrue);
    expect(
      state.contains('nextSelected.map((s) => s.bookSourceUrl).toSet()'),
      isTrue,
    );
    expect(state.contains('if (contains == selected) return;'), isTrue);

    final activity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(
      activity.contains(
        'state.selectedSourceUrls.contains(source.bookSourceUrl)',
      ),
      isTrue,
    );
    expect(activity.contains('visibleSelectedSources'), isTrue);
  });

  test('大列表使用 SuperSliverList 且恢复标准滚动条', () {
    final list = read('lib/ui/widget/recycler/drag_select_touch_helper.dart');
    expect(list.contains('SuperSliverList.builder('), isTrue);
    expect(list.contains('SliverReorderableList('), isFalse);
    expect(list.contains('maxReorderableItems'), isFalse);
    expect(list.contains('List<RenderSliverMultiBoxAdaptor>'), isTrue);
    expect(list.contains('class _RowReorderHandle'), isTrue);
    expect(list.contains('DelayedMultiDragGestureRecognizer'), isTrue);
    expect(list.contains('prepareLightweightReorder('), isTrue);
    expect(list.contains('beginLightweightReorder('), isTrue);
    expect(list.contains('useExternalDragHandle'), isFalse);
    expect(list.contains('_LightweightReorderDrag'), isTrue);
    expect(list.contains('_moveReorderOverlay(globalPosition)'), isTrue);
    expect(list.contains('int? _reorderTargetIndex'), isTrue);
    expect(list.contains('AnimatedContainer('), isTrue);
    expect(list.contains('AnimatedOpacity('), isTrue);
    expect(list.contains('opacity: isDragged ? 0.65 : 1.0'), isTrue);
    expect(list.contains('OverlayEntry? _reorderOverlay'), isTrue);
    expect(list.contains('_createReorderOverlay('), isTrue);
    expect(list.contains('_moveReorderOverlay(Offset globalPosition)'), isTrue);
    expect(list.contains('toImageSync('), isTrue);
    expect(list.contains('RawImage('), isTrue);
    expect(list.contains('_reorderImage?.dispose()'), isTrue);
    expect(list.contains('final VoidCallback? onReorderCommit'), isTrue);
    expect(list.contains('widget.onReorderCommit?.call()'), isTrue);
    expect(list.contains('_nativeReorderInsertionIndex('), isTrue);
    expect(list.contains('itemMiddle <= proxyEnd'), isTrue);
    expect(list.contains('itemStart <= proxyStart'), isTrue);
    expect(
      list.contains('final clamped = adjusted.clamp(0, widget.itemCount - 1)'),
      isTrue,
    );

    final bookSource = read(
      'lib/ui/book/source/manage/book_source_view_model.dart',
    );
    expect(bookSource.contains('void previewOrder('), isTrue);
    expect(bookSource.contains('Future<void> persistOrder()'), isTrue);

    final rss = read('lib/ui/rss/source/manage/rss_source_activity.dart');
    expect(rss.contains('void _previewReorder('), isTrue);
    expect(rss.contains('Future<void> _persistReorder()'), isTrue);

    final bookshelf = read('lib/ui/book/manage/bookshelf_manage_activity.dart');
    expect(bookshelf.contains('void _previewReorder('), isTrue);
    expect(bookshelf.contains('Future<void> _persistReorder()'), isTrue);
    expect(
      !list.contains('findChildIndexCallback: widget.keyBuilder == null'),
      isTrue,
    );
    final compactSwitch = read('lib/ui/widget/compact_source_switch.dart');
    expect(compactSwitch.contains('width: 50'), isTrue);
    expect(compactSwitch.contains('FittedBox('), isTrue);

    for (final path in [
      'lib/ui/book/source/manage/book_source_adapter.dart',
      'lib/ui/rss/source/manage/rss_source_item.dart',
      'lib/ui/book/toc/rule/txt_toc_rule_adapter.dart',
    ]) {
      final item = read(path);
      expect(item.contains('Checkbox('), isTrue);
      expect(item.contains('onSelectionChanged?.call'), isTrue);
      expect(item.contains('onChanged: (_) {}'), isFalse);
      expect(item.contains('width: 36'), isTrue);
      expect(item.contains('Icons.drag_handle'), isFalse);
      expect(item.contains('onLongPress'), isFalse);
    }

    final sourceActivity = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(sourceActivity.contains('SelectActionBar('), isTrue);
    expect(sourceActivity.contains('visibleSelectedSources'), isTrue);
    expect(sourceActivity.contains('isMultiSelectMode'), isFalse);

    final sourceMenu = read(
      'lib/ui/book/source/manage/book_source_activity.dart',
    );
    expect(sourceMenu.contains("label: 'sort_desc'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_manual'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_auto'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'sort_by_url'"), isTrue);
    expect(sourceMenu.contains("labelKey: 'is_enabled'"), isTrue);
    expect(
      sourceMenu.contains("child: Text('no_group'.getString(context))"),
      isTrue,
    );
    expect(sourceMenu.contains('_checkStatusFilterValues'), isTrue);
    expect(sourceMenu.contains('setCheckStatusFilter('), isTrue);

    final sourceParts = read(
      'lib/ui/book/source/manage/book_source_activity_parts.dart',
    );
    expect(
      sourceParts.indexOf('Icons.delete') < sourceParts.indexOf('启用/禁用发现'),
      isTrue,
    );

    final sourceState = read(
      'lib/ui/book/source/manage/book_source_view_model.dart',
    );
    expect(
      sourceState.contains(
        'sortType == BookSourceSort.defaultSort && !showSourceHost',
      ),
      isTrue,
    );
    expect(sourceState.contains('checkStatusFilter'), isTrue);
    expect(sourceState.contains('visibleSelectedSources'), isTrue);
    expect(sourceState.contains('renameGroupExact'), isTrue);
    expect(sourceState.contains('flowSearchWithCheckDetail'), isTrue);
    expect(sourceState.contains('getSourceHostKey'), isTrue);

    final rssState = read(
      'lib/ui/rss/source/manage/rss_source_view_model.dart',
    );
    expect(rssState.contains('renameGroupExact'), isTrue);

    final dao = read('lib/data/dao/book_source_dao.dart');
    expect(dao.contains('flowSearchWithCheckDetail'), isTrue);

    final txtState = read('lib/ui/book/toc/rule/txt_toc_rule_view_model.dart');
    expect(txtState.contains('previewReorder'), isTrue);
    expect(txtState.contains('persistReorder'), isTrue);
    expect(txtState.contains('removedIds'), isTrue);

    final app = read('lib/legava_app.dart');
    expect(app.contains('ThrottledScrollBehavior'), isFalse);
    expect(app.contains('scrollBehavior:'), isFalse);
  });

  test('所有语言都有新增设置文案', () {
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
      for (final key in [
        'show_search_history',
        'search_engine_suggestions',
        'search_suggestion_url',
      ]) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
