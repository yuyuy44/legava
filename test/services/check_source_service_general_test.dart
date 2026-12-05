import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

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
    expect(service.contains("'校验结果写回失败"), isTrue);
    expect(service.contains("'清理校验状态失败"), isTrue);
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

  test('校验对齐：会话监听器、配置联动与通知动作', () {
    final service = read('lib/services/check_source_service.dart');
    expect(service.contains('static void addListener('), isTrue);
    expect(service.contains('CheckSourceEventHub.addListener('), isTrue);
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
}
