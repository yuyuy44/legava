/// 书源校验服务 - 对应原 Android 项目的 service/CheckSourceService.kt
///
/// 负责后台校验书源的可用性
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert' show jsonEncode; // 书源内容指纹
import 'dart:math' show Random;
import 'dart:io' show Socket; // 域名可达性探测

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:drift/drift.dart' show InsertMode, Value; // Value

import '../utils/js_engine/worker_js_evaluator.dart';
import '../utils/js_engine/js_engine_manager.dart';
import '../utils/md5_utils.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/book_source.dart' as bs_source;
import '../../data/entities/book_source.dart';
import '../../data/entities/book.dart';
import '../../exceptions/content_empty_exception.dart'; // ContentEmptyException
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../exceptions/toc_empty_exception.dart'; // TocEmptyException
import '../../helpers/source/book_source_extensions.dart'; // exploreKinds extension
import '../../view_models/web_book.dart';
import '../../models/check_source.dart';
import '../../models/debug.dart';
import '../../helpers/source/source_navigation_policy.dart'; // 校验期抑制书源跳转
import '../../helpers/notification/check_source_notification.dart';

import '../../constants/app_pattern.dart'; // AppPattern（分组分隔符）
import '../../constants/book_source_type.dart';
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex

import 'package:wakelock_plus/wakelock_plus.dart';

import '../../data/app_database.dart' show appDb, driftDb;
import '../../data/app_database_schema.dart'
    show BookSourceCheckStatesCompanion, CachesCompanion;
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../constants/app_log.dart'; // AppLog
import '../../utils/app_i18n.dart';

/// 校验状态枚举
enum CheckStatus {
  /// 等待中
  waiting,

  /// 校验中
  checking,

  /// 通过
  passed,

  /// 失败
  failed,

  /// 跳过
  skipped,

  /// 不可校验（域名未检查：源地址不是 http 链接）
  ///
  /// 与上游一致：先按配置走搜索/发现等校验；只有全部检查通过且
  /// `domainUnchecked == true` 时，才把最终结果降级为 UNCHECKABLE。
  uncheckable,
}

/// 校验项枚举
enum CheckItem {
  /// 搜索
  search,

  /// 发现
  discovery,

  /// 详情
  info,

  /// 目录
  chapterList,

  /// 正文
  content,
}

/// 校验任务
class CheckTask {
  /// 书源
  final BookSourcePart source;

  /// 校验状态
  CheckStatus status;

  /// 校验项结果
  Map<CheckItem, bool> itemResults;

  /// 错误信息
  String? error;

  /// 命中的失效项（可能多个，如「搜索失效」「发现失效」「目录失效」）
  ///
  /// 对应上游 `source.getInvalidGroupNames()`：一次校验可能同时命中多项，
  /// 全部塞进 error 会看起来像「只有一个错误」。
  List<String> failedGroups = const [];

  /// 耗时（毫秒）
  int duration;

  /// 开始时间
  DateTime? startTime;

  CheckTask({
    required this.source,
    this.status = CheckStatus.waiting,
    this.itemResults = const {},
    this.error,
    this.duration = 0,
    this.startTime,
  });
}

/// 书源校验服务
class CheckSourceService {
  static final CheckSourceService _instance = CheckSourceService._internal();
  factory CheckSourceService() => _instance;
  CheckSourceService._internal();

  List<CheckTask> _tasks = [];
  bool _isRunning = false;
  int _currentIndex = 0;

  /// 当前校验会话 id（对应上游 CheckSourceService.checkSessionId）
  ///
  /// 一次「校验书源」= 一个 Debug 会话：进度消息、结果快照都按会话隔离，
  /// 这样 API 侧可以用 sessionToken 查询本次校验的进度与结果。
  int? _sessionId;
  int? _lastCompletedSessionId;

  /// 当前校验会话 id（供 API/界面读取）
  int? get sessionId => _sessionId;

  /// 最近完成的校验会话 id。
  ///
  /// 完成回调发出时当前会话已清空，UI 需要用它判断延迟清理是否仍属于同一批。
  int? get lastCompletedSessionId => _lastCompletedSessionId;

  /// 并发数（对应原项目 threadCount，读取 AppConfig 配置）
  ///
  /// 必须有下限 1：`threadCount` 若被设成 0，`_runningCount >= 0` 恒成立，
  /// `_processNextTask` 会永远停在「等待并发槽位」分支里空转——一个任务都
  /// 不会开始，界面就一直停在「开始校验 N 个书源」。
  int get _concurrentCount {
    final n = AppConfig.instance.threadCount;
    final v = n < 1 ? 1 : n;
    // 上限 = 引擎缓存容量（SharedJsScope.maxRuleRuntimeSize）。
    // 并发远超缓存上限时，任务会疯狂争抢同一批 runtime：排队等锁 +
    // 频繁淘汰重建引擎，批量校验（数百个书源）跑着跑着就停住。
    // 这里并发再高也无收益——JS 求值是同步阻塞主 isolate 的。
    // 上游 threadCount 上限为 9；本端取 8 是桌面端 JS 同步执行的
    // 性能策略差异，刻意不强制对齐。
    return v > 8 ? 8 : v;
  }

  /// 当前正在进行的校验任务数
  int _runningCount = 0;

  /// 已完成（含失败/跳过/不可校验）的任务数。
  ///
  /// 对应上游 CheckSourceService.finishCount：每次完成任务加一，
  /// 不再遍历全部任务统计进度。
  int _finishedCount = 0;

  /// 最后一条进度文案（对应上游 notificationMsg）。
  ///
  /// 完成时上游不重写通知内容，因此这里保留「源名 进度 N/N」用于系统通知收尾。
  String? _lastNotificationMessage;

  /// 是否有任务槽位释放，用于事件驱动唤醒调度循环。
  Completer<void>? _slotFreed;

  /// 是否已有调度循环在运行。
  ///
  /// 旧实现在并发已满时递归调用 [_processNextTask]，而每个任务完成又
  /// 启动一条新链；3923 个源会积累数千条只等 100ms 的 Future 链，即使
  /// 单个源不泄漏也会把内存/事件循环拖垮。现在永远只保留一条调度循环。
  bool _schedulerActive = false;

  /// 本批校验是否已发过完成回调（正常跑完与手动停止共用，防重复）
  bool _completedNotified = false;

  bool _stoppedManually = false;

  /// 用户暂停：调度器在下一个任务边界停止取新任务，
  /// 已开始的单个书源会在校验阶段边界停下。
  bool _paused = false;
  Completer<void>? _resumeWaiter;

  bool get isPaused => _paused;

  /// 本批是否由用户手动停止（用于完成后只清理 Snackbar，不弹「校验完成」）。
  bool get stoppedManually => _stoppedManually;

  /// 每个任务生成唯一 token；超时或停止后旧任务仍可能在后台跑，
  /// 这里用它阻止孤立任务继续发请求/执行 JS/写结果。
  final Map<CheckTask, Object> _taskTokens = <CheckTask, Object>{};

  /// 校验事件监听器。
  ///
  /// 上游用带 sessionId 的 EventBus；本端改为监听器表，避免页面与 MCP
  /// 争抢单个 static 回调，同时按当前会话过滤迟到事件。
  static final Map<Object, _CheckSourceListeners> _listeners =
      <Object, _CheckSourceListeners>{};

  static void addListener(
    Object owner, {
    void Function(String message, int current, int total)? onProgress,
    void Function()? onComplete,
    int? sessionId,
  }) {
    _listeners[owner] = _CheckSourceListeners(
      onProgress: onProgress,
      onComplete: onComplete,
      sessionId: sessionId,
    );
  }

  static void removeListener(Object owner) => _listeners.remove(owner);

  void _emitProgress(String message, int current, int total) {
    // 上游取消后不再刷新进度；否则停止后孤立任务会重新弹出 Snackbar。
    if (!_isRunning) return;
    final session = _sessionId;
    for (final listener in _listeners.values) {
      if (listener.sessionId != null &&
          session != null &&
          listener.sessionId != session) {
        continue;
      }
      listener.onProgress?.call(message, current, total);
    }
  }

  void _emitComplete() {
    // 正常完成、手动停止、调度异常三条路径都会到达，必须幂等。
    if (_completedNotified) return;
    _completedNotified = true;
    final session = _sessionId ?? _lastCompletedSessionId;
    for (final listener in _listeners.values.toList(growable: false)) {
      if (listener.sessionId != null &&
          session != null &&
          listener.sessionId != session) {
        continue;
      }
      listener.onComplete?.call();
    }
  }

  /// 所有任务
  List<CheckTask> get tasks => List.unmodifiable(_tasks);

  /// 是否正在运行
  bool get isRunning => _isRunning;

  /// 当前进度
  int get currentIndex => _currentIndex;

  /// 总任务数
  int get totalCount => _tasks.length;

  /// 进度百分比
  double get progressPercent {
    if (_tasks.isEmpty) return 0.0;
    return _currentIndex / _tasks.length * 100;
  }

  /// 启动服务
  ///
  /// [sessionId] 由 API 侧预申请的校验会话（对应上游 CheckSource.start 传入的
  /// sessionId）；为空时自行申请一个。
  bool start(List<BookSourcePart> sources, {int? sessionId}) {
    if (_isRunning) {
      // 残留状态自愈：上一次流程若因异常中断没复位 _isRunning，
      // 之后所有校验都会被吞掉（界面一直停在「开始校验 N 个书源」）。
      // 判断依据：没有任何任务在跑、也没有任务处于 checking。
      final stuck =
          _runningCount == 0 &&
          !_tasks.any((t) => t.status == CheckStatus.checking);
      if (!stuck) {
        AppLog().putDebug('已有书源在校验，等完成后再试');
        return false;
      }
      AppLog().putDebug('检测到残留校验状态，重置后重新开始');
      // 残留状态也可能持有进度 Snackbar：先按完成收尾清理，再开新批次。
      _isRunning = false;
      _finishCheckSession();
    }

    if (sources.isEmpty) {
      AppLog().putDebug('没有要校验的书源');
      return false;
    }

    // 开启校验会话（对应上游 CheckSource.start → Debug.tryStartCheckSession）
    final session = sessionId ?? Debug.tryStartCheckSession();
    if (session == null) {
      AppLog().putDebug('书源调试通道占用中，无法开始校验');
      return false;
    }
    // 对应上游 CheckSourceService.check()：mark 失败则服务不接管会话，
    // 本端还要主动结束自己刚申请的会话，避免后续一直提示通道占用。
    if (!Debug.markCheckServiceStarted(session)) {
      Debug.finishChecking(session);
      AppLog().putDebug('校验会话未能启动，已结束本次会话');
      return false;
    }
    _sessionId = session;
    // 校验期间主 isolate 兜底求值只给 5 秒；worker 仍失败回落时，
    // 单条脚本最多冻结 UI 5 秒而不是 60 秒。
    JsEngineManager.runtimeTimeoutMs = 5000;
    WorkerJsEvaluator.avoidMainIsolateFallback = true;
    Debug.prepareCheckSession(
      session,
      sources.map((source) => source.bookSourceUrl),
    );

    // 新一轮检查：清空上一轮收集的缺口，避免跨批次累积
    missingPackagesBySource.clear();

    // 按 URL 去重：多选状态在搜索/筛选切换后可能带入重复项，
    // 重复的 URL 会让同一个书源被校验多次。
    final unique = <String, BookSourcePart>{};
    for (final source in sources) {
      unique[source.bookSourceUrl] = source;
    }
    final uniqueSources = unique.values.toList(growable: false);

    _tasks = uniqueSources.map((source) => CheckTask(source: source)).toList();
    _currentIndex = 0;
    _runningCount = 0;
    _finishedCount = 0;
    _lastNotificationMessage = null;
    _slotFreed?.complete();
    _slotFreed = null;
    _completedNotified = false;
    _isRunning = true;
    _stoppedManually = false;
    _paused = false;
    _resumeWaiter?.complete();
    _resumeWaiter = null;
    if (kDebugMode) {
      debugPrint(
        '[check] batch start tasks=${_tasks.length} '
        '(传入 ${sources.length}，去重后 ${uniqueSources.length})',
      );
    }

    // 亮屏生命周期跟随校验任务本身，而不是发起校验的页面：
    // 页面销毁时校验仍在进行，若由页面负责关闭，回调被置空后亮屏将永远无法解除。
    unawaited(WakelockPlus.enable());

    // 输出开始信息
    AppLog().putDebug('开始校验 ${_tasks.length} 个书源');

    // 调用初始进度回调
    _emitProgress(AppI18n.t('check_source_start'), 0, _tasks.length);

    // 后台校验：通知栏进度（离开页面后仍可见，对应原项目 CheckSourceService 的通知）
    unawaited(CheckSourceNotification.start(_tasks.length, sessionId: session));

    // 开始处理
    _processNextTask();
    return true;
  }

  /// 本批校验结果明细（供结果对话框展示）
  ///
  /// 每项含书源名、URL、状态与错误原因。原项目只有一条 toast，
  /// 用户看不到「哪个源失败、为什么失败」，这里补上明细。
  List<Map<String, String>> get results => _tasks
      .map(
        (t) => {
          'name': t.source.bookSourceName,
          'url': t.source.bookSourceUrl,
          'status': t.status.name,
          'error': t.error ?? '',
          // 命中的失效项（多行），与 error 分开：前者是「哪些检查项没通过」，
          // 后者是「具体异常」
          'groups': t.failedGroups.join('\n'),
        },
      )
      .toList(growable: false);

  /// 冷启动/无本批任务时使用的持久化校验结果。
  ///
  /// 对应上游 Debug 快照：status 取 `PASSED/FAILED/UNCHECKABLE/NOT_COMPLETED`，
  /// detail 按「失效组 | 异常消息 | 注释」拼接，这里拆回 groups/error。
  static Future<List<Map<String, String>>> getPersistedResults() async {
    try {
      final urls = lastCheckStatus.keys.toList(growable: false);
      if (urls.isEmpty) return <Map<String, String>>[];
      final parts = await _getBookSourcePartsChunked(urls);
      final nameByUrl = <String, String>{
        for (final part in parts) part.bookSourceUrl: part.bookSourceName,
      };
      final values = await appDb.cacheDao.getValues([
        ...urls.map(_checkStatusCacheKey),
        ...urls.map(_checkStatusAtCacheKey),
      ]);
      final rows = <Map<String, String>>[];
      for (final url in urls) {
        final raw = values[_checkStatusCacheKey(url)];
        if (raw == null || raw.isEmpty) continue;
        final pieces = raw
            .split('|')
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .toList(growable: false);
        if (pieces.isEmpty) continue;
        final status = pieces.first.toUpperCase();
        if (status == 'NEEDS_CHECK') continue;
        final detailParts = pieces.skip(1).toList(growable: false);
        final groups = detailParts
            .where(
              (part) => part.contains('失效') || part == '校验超时',
            )
            .join('\n');
        final error = detailParts
            .where(
              (part) => !(part.contains('失效') || part == '校验超时'),
            )
            .join(' | ');
        final checkedAt = values[_checkStatusAtCacheKey(url)];
        rows.add({
          'name': nameByUrl[url] ?? url,
          'url': url,
          'status': status,
          'error': error,
          'groups': groups,
          'checkedAt': checkedAt ?? '',
        });
      }
      return rows;
    } catch (_) {
      return <Map<String, String>>[];
    }
  }

  /// 把 Debug 会话快照转换成结果弹窗行。
  ///
  /// messages 覆盖本批全部书源，results 只含真正记录了结果的源；
  /// 缺结果的源按上游 NOT_COMPLETED 展示，避免“最后一次校验”少行。
  static Future<List<Map<String, String>>> resultsFromSnapshot(
    CheckSourceSnapshot snapshot,
  ) async {
    final urls = (snapshot.messages.isNotEmpty
            ? snapshot.messages.keys
            : snapshot.results.keys)
        .toList(growable: false);
    if (urls.isEmpty) return <Map<String, String>>[];

    // 单次 IN 查询在书源很多时会超 SQLite 变量上限；
    // allPart 只读轻量字段，一次查询即可拿到名称。
    final parts = await appDb.bookSourceDao.allPart;
    final nameByUrl = <String, String>{
      for (final part in parts) part.bookSourceUrl: part.bookSourceName,
    };

    return urls.map((url) {
      final result = snapshot.results[url];
      final status = result?.status.upperName ?? 'NOT_COMPLETED';
      final pieces = (result?.detail ?? '')
          .split('|')
          .map((part) => part.trim())
          .where((part) => part.isNotEmpty)
          .toList(growable: false);
      final groups = pieces
          .where((part) => part.contains('失效') || part == '校验超时')
          .join('\n');
      var error = pieces
          .where((part) => !(part.contains('失效') || part == '校验超时'))
          .join(' | ');
      if (error.isEmpty) {
        final message = snapshot.messages[url] ?? '';
        error = message.replaceFirst(
          RegExp(r'^\[\d{2}:\d{2}\.\d{3}\]\s*'),
          '',
        );
      }
      return <String, String>{
        'name': nameByUrl[url] ?? url,
        'url': url,
        'status': status,
        'error': error,
        'groups': groups,
        'checkedAt': '',
      };
    }).toList(growable: false);
  }

  /// 本批校验通过的数量（供完成提示展示统计）
  int get passedCount =>
      _tasks.where((t) => t.status == CheckStatus.passed).length;

  /// 本批校验失败的数量
  int get failedCount =>
      _tasks.where((t) => t.status == CheckStatus.failed).length;

  /// 本批中尚未结束的书源 URL（等待中 + 校验中）
  ///
  /// UI 用它决定**哪些行**显示进度条。此前用的是全局 `Debug.isChecking`，
  /// 只要有一批在跑，列表里所有书源都会转圈，看起来像"全部都在校验"。
  Set<String> get pendingUrls => _tasks
      .where(
        (t) =>
            t.status == CheckStatus.waiting || t.status == CheckStatus.checking,
      )
      .map((t) => t.source.bookSourceUrl)
      .toSet();

  /// 主动把当前进度推给已绑定的回调
  ///
  /// 页面重建后 SnackBar 已随旧页面销毁，靠这里把「正在校验 3/10」
  /// 重新显示出来，否则用户回到书源页会以为校验没在跑。
  void notifyCurrentProgress() {
    if (!_isRunning) return;
    // 只重播当前进度，不能走 _updateProgressAfterTask（那会把已完成数加一）。
    _updateProgress('', _finishedCount.clamp(0, _tasks.length), _tasks.length);
  }

  /// 结束当前校验会话（对应上游 finishCheckSession）
  ///
  /// 只结束自己持有的会话，避免把别人的调试/校验通道关掉。
  void _finishCheckSession() {
    final session = _sessionId;
    _lastCompletedSessionId = session;
    _sessionId = null;
    JsEngineManager.runtimeTimeoutMs = 60000;
    WorkerJsEvaluator.avoidMainIsolateFallback = false;
    unawaited(WakelockPlus.disable());

    // 通知栏：把进度条换成结果并允许划走。
    // 放在会话判空之前——即使会话已被别处收尾，用户也应当看到最终结果。
    if (_tasks.isNotEmpty && !_stoppedManually) {
      final total = _tasks.length;
      final passed = _tasks.where((t) => t.status == CheckStatus.passed).length;
      unawaited(
        CheckSourceNotification.finish(
          passed: passed,
          total: total,
          message: _lastNotificationMessage,
          sessionId: session,
        ),
      );
    }

    if (session != null) {
      Debug.finishChecking(session);

      // 本端增强：本批检查结束，输出汇总的 Packages 缺口
      final report = missingPackagesReport();
      if (report != '（无）') {
        AppLog().put('本批 Packages 兼容缺口：\n$report');
      }
    }

    // 完成回调统一在这里发，且只发一次。
    //
    // 两条收尾路径都会走到这里：正常跑完（_processNextTask 的完成分支）
    // 和用户手动 stop（_waitForRunningTasks）。此前只有前者会调用
    // onComplete，用户点「停止」后界面永远收不到「校验完成」，
    // SnackBar 会一直挂在「开始校验 N 个书源」。
    try {
      _emitComplete();
    } catch (e) {
      AppLog().put('校验完成回调异常: $e');
    }
  }

  /// 停止服务
  void stop() {
    _isRunning = false;
    _stoppedManually = true;
    _paused = false;
    _resumeWaiter?.complete();
    _resumeWaiter = null;
    _taskTokens.clear();
    final wake = _slotFreed;
    if (wake != null && !wake.isCompleted) {
      _slotFreed = null;
      wake.complete();
    }
    unawaited(WakelockPlus.disable());
    // 手动停止时立刻撤掉常驻通知，不等正在运行的任务逐个结束。
    unawaited(CheckSourceNotification.cancel());

    // 标记未完成的任务为已取消
    for (final task in _tasks) {
      if (task.status == CheckStatus.waiting ||
          task.status == CheckStatus.checking) {
        task.status = CheckStatus.skipped;
      }
    }

    // 上游 stop 后会立即 post CHECK_SOURCE_DONE，页面据此 dismiss Snackbar。
    // 这里不能等所有在途任务结束：同步 JS 任务可能还要跑很久，
    // 期间页面会一直挂着进度 Snackbar。
    _finishCheckSession();

    // 在途任务仍要等它们越过 await 边界；只做清理，不再发完成事件。
    unawaited(_waitForRunningTasks());
  }

  /// 等待所有正在运行的任务完成
  Future<void> _waitForRunningTasks() async {
    while (_runningCount > 0) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    // 完成事件已在 stop() 里立即发出；这里只等待孤立任务真正退出。
  }

  /// 更新进度（对应原项目 upNotification）
  void _updateProgress(String sourceName, int current, int total) {
    if (!_isRunning) return;
    // 对应上游 progress_show：源名 + 进度 i/N。空源名时就是「进度 0/N」。
    final message = I18nFmt.progressShow(sourceName, current, total);
    _lastNotificationMessage = message;

    // 调用进度回调
    _emitProgress(message, current, total);

    // 通知栏进度（用户可能已经离开书源页）
    unawaited(CheckSourceNotification.update(current, total));

    // 不写日志：每源一条，批量校验几百个源时控制台会被刷满，
    // 真正需要看的失败信息反而被冲掉。
  }

  /// 暂停调度：不杀在途任务，只阻止继续领取新任务。
  void pause() {
    if (!_isRunning || _paused) return;
    _paused = true;
    _emitProgress(
      AppI18n.t('check_source_paused'),
      _finishedCount,
      _tasks.length,
    );
  }

  /// 恢复调度，并兼容原「页面重建时重播进度」语义。
  void resume() {
    if (!_isRunning) return;
    if (_paused) {
      _paused = false;
      _resumeWaiter?.complete();
      _resumeWaiter = null;
      _processNextTask();
    }
    notifyCurrentProgress();
  }

  /// 请求调度下一批任务。
  ///
  /// 同一时刻只允许一条调度循环等待并发槽位；任务结束时只发通知，
  /// 不再启动新的递归链。
  void _processNextTask() {
    if (!_isRunning || _schedulerActive) return;
    _schedulerActive = true;
    unawaited(_runScheduler());
  }

  Future<void> _runScheduler() async {
    try {
      while (_isRunning) {
        // 显式让出事件循环：Windows 上 JS 在主 isolate 同步求值，
        // 任务之间给用户手势/暂停按钮一个派发机会。
        await Future.delayed(Duration.zero);
        if (!_isRunning) return;
        if (_paused) {
          final waiter = _resumeWaiter ??= Completer<void>();
          await waiter.future;
          if (!_isRunning) return;
          continue;
        }
        if (_runningCount >= _concurrentCount) {
          // 等待任务完成事件唤醒；3923 个源不再每 100ms 空转一次。
          final wake = _slotFreed ??= Completer<void>();
          await wake.future;
          if (!_isRunning) return;
          continue;
        }

        var nextIndex = -1;
        // 暂停时较早索引的任务可能回到 waiting，必须从 0 扫描。
        for (var i = 0; i < _tasks.length; i++) {
          // skipped = 已停止/已取消，不能被调度器重新领取。
          if (_tasks[i].status == CheckStatus.waiting) {
            nextIndex = i;
            break;
          }
        }

        if (nextIndex == -1) {
          // 没有待处理任务：等待在途任务结束事件后统一收尾。
          while (_runningCount > 0 && _isRunning) {
            final wake = _slotFreed ??= Completer<void>();
            await wake.future;
            _slotFreed = null;
            if (!_isRunning) return;
          }
          if (!_isRunning) return;
          _isRunning = false;
          _finishCheckSession();
          AppLog().putDebug('校验完成');
          return;
        }

        _currentIndex = nextIndex;
        final task = _tasks[_currentIndex];
        task.status = CheckStatus.checking;
        task.startTime = DateTime.now();
        final token = Object();
        _taskTokens[task] = token;
        _runningCount++;

        unawaited(
          _executeCheckTask(task)
              .catchError((Object e) {
                // 任务级异常已在 _executeCheckTask 内记录，这里只负责吞掉，
                // 避免产生未捕获的 Future 错误。
              })
              .whenComplete(() {
                _taskTokens.remove(task);
                _runningCount--;
                final wake = _slotFreed;
                if (wake != null && !wake.isCompleted) {
                  _slotFreed = null;
                  wake.complete();
                }
                unawaited(
                  Future.delayed(Duration.zero).then((_) {
                    if (_isRunning) _processNextTask();
                  }),
                );
              }),
        );
      }
    } catch (e, stack) {
      AppLog().put('校验调度异常: $e\n$stack');
      _isRunning = false;
      for (final task in _tasks) {
        if (task.status == CheckStatus.waiting ||
            task.status == CheckStatus.checking) {
          task.status = CheckStatus.skipped;
        }
      }
    } finally {
      _schedulerActive = false;
      // 任何异常/提前退出都不能让 Snackbar 会话悬挂。
      if (!_isRunning) _finishCheckSession();
    }
  }

  /// 执行单个校验任务
  Future<void> _executeCheckTask(CheckTask task) async {
    try {
      // 获取完整的 BookSource 实体
      final source = await appDb.bookSourceDao.getBookSource(
        task.source.bookSourceUrl,
      );
      if (source == null) {
        final message = AppI18n.t('source_not_exists');
        task.status = CheckStatus.skipped;
        task.error = message;
        task.duration = DateTime.now()
            .difference(task.startTime!)
            .inMilliseconds;
        final session = _sessionId;
        if (session != null) {
          Debug.updateFinalMessage(session, task.source.bookSourceUrl, message);
          Debug.recordCheckResult(
            session,
            task.source.bookSourceUrl,
            const CheckSourceResult(CheckSourceStatus.notCompleted, '书源已删除'),
          );
        }

        // 更新进度
        _updateProgressAfterTask(task.source.bookSourceName);
        return;
      }

      // 登记本次校验 Revision：写回时用它做乐观锁。
      // 与上游 DAO 一致：当前库里的 lastUpdateTime / checkRevision /
      // sourceRevision 与任务携带值不一致时不进入校验、也不写任何 DB。
      final checkRevision = await beginCheck(task.source, source);
      if (checkRevision == null) {
        final message = AppI18n.t('source_changed_skip_check_result');
        task.status = CheckStatus.skipped;
        task.error = message;
        task.duration = DateTime.now()
            .difference(task.startTime!)
            .inMilliseconds;
        final session = _sessionId;
        if (session != null) {
          Debug.updateCheckMessage(session, source.bookSourceUrl, message);
          Debug.recordCheckResult(
            session,
            source.bookSourceUrl,
            CheckSourceResult(CheckSourceStatus.notCompleted, message),
          );
        }
        _updateProgressAfterTask(task.source.bookSourceName);
        return;
      }
      task.source.checkRevision = checkRevision;

      // 执行校验（含超时控制）
      await _checkSource(source, task, _taskTokens[task]);

      // 暂停会把任务放回 waiting；停止会给它标 skipped，
      // 这两种情况都不能计入完成进度。
      if (task.status != CheckStatus.waiting &&
          task.status != CheckStatus.skipped) {
        _updateProgressAfterTask(task.source.bookSourceName);
      }
    } catch (e) {
      task.status = CheckStatus.failed;
      task.error = _errorText(e);
      task.duration = DateTime.now().difference(task.startTime!).inMilliseconds;

      // 更新进度
      _updateProgressAfterTask(task.source.bookSourceName);

      rethrow;
    }
  }

  /// 任务完成后更新进度
  void _updateProgressAfterTask([String? sourceName]) {
    _finishedCount++;
    _updateProgress(
      sourceName ?? AppI18n.t('check_source_checking'),
      _finishedCount > _tasks.length ? _tasks.length : _finishedCount,
      _tasks.length,
    );
  }

  /// 校验单个书源（对应原项目 checkSource）
  ///
  /// [source] 书源对象
  /// [task] 校验任务
  Future<void> _checkSource(
    BookSource source,
    CheckTask task,
    Object? token,
  ) async {
    // 不再逐源打印 start/checked：批量校验几百个源时会把控制台刷满，
    // 失败信息（`done status=failed`）反而被淹没。
    bool isCurrent() =>
        _isRunning && token != null && _taskTokens[task] == token;
    // 超时结果需要写回；手动停止的孤立任务不能写回。
    var shouldPersist = true;

    try {
      // 超时控制（对应原项目 withTimeout）
      final timeoutDuration = Duration(milliseconds: CheckSource.timeout);
      // 包在校验上下文里（对应原项目 `withContext(SuppressSourceNavigation)`）：
      // 只有「禁止网页跳转」开关打开 **且** 在校验流程中才抑制书源跳转，
      // 正常阅读时仍然允许。
      final domainUnchecked = await SourceNavigationPolicy.run(() async {
        beginMissingPackageCollection(source.bookSourceUrl);
        try {
          await Future.delayed(Duration.zero);
          return await _doCheckSource(source, task, token);
        } finally {
          endMissingPackageCollection();
        }
      }).timeout(timeoutDuration);
      // 超时后底层 Future 仍可能继续跑；代次已失效时不再写回结果。
      if (!isCurrent()) return;
      // 同上：不逐源打印「checked」，控制台只留失败与批次汇总。

      // 域名未能检查（不是 http 链接）：对应原项目
      // `if (status == PASSED && domainUnchecked) status = UNCHECKABLE`
      if (domainUnchecked) {
        task.status = CheckStatus.uncheckable;
        task.error = AppI18n.t('check_source_not_http_url');
        final session = _sessionId;
        if (session != null) {
          Debug.updateFinalMessage(session, source.bookSourceUrl, task.error!);
          Debug.recordCheckResult(
            session,
            source.bookSourceUrl,
            CheckSourceResult(CheckSourceStatus.uncheckable, task.error!),
          );
        }
        return;
      }

      // 校验成功：把本源实际触发的 Packages 缺口固化为分组。
      applyCompatibilityGroup(source);
      task.status = CheckStatus.passed;
      final session = _sessionId;
      if (session != null) {
        Debug.updateFinalMessage(
          session,
          source.bookSourceUrl,
          AppI18n.t('check_source_success'),
        );
        Debug.recordCheckResult(
          session,
          source.bookSourceUrl,
          const CheckSourceResult(CheckSourceStatus.passed),
        );
      }
    } catch (e) {
      if (e is _CheckPausedException) {
        // 暂停时把任务放回等待队列，不写成失败结果。
        shouldPersist = false;
        task.status = CheckStatus.waiting;
        task.error = null;
        return;
      }
      if (!_isRunning) {
        shouldPersist = false;
        return;
      }
      final timedOut = e is TimeoutException;
      // 超时后底层 Future 仍在跑，先作废旧任务，阻止它继续发请求/写结果。
      if (timedOut) _taskTokens.remove(task);
      if (!timedOut && !isCurrent()) {
        shouldPersist = false;
        return;
      }
      // 错误分类（对应原项目 onFailure）
      if (timedOut) {
        source.addGroup(BookSource.checkGroupTimeout);
      } else if (_isJsCheckError(e)) {
        source.addGroup(BookSource.checkGroupJsInvalid);
      } else if (e is! NoStackTraceException) {
        source.addGroup(BookSource.checkGroupWebsiteInvalid);
      }

      if (CheckSource.wSourceComment) {
        source.addErrorComment(_errorText(e));
      }
      final session = _sessionId;
      if (session != null) {
        Debug.updateFinalMessage(
          session,
          source.bookSourceUrl,
          I18nFmt.checkSourceFailedArg(_errorText(e)),
        );
        Debug.recordCheckResult(
          session,
          source.bookSourceUrl,
          CheckSourceResult(CheckSourceStatus.failed, _errorText(e)),
        );
      }

      task.status = CheckStatus.failed;
      task.error = _errorText(e);
    } finally {
      if (shouldPersist) {
        // 更新响应时间（对应原项目 respondTime）
        final session = _sessionId;
        source.respondTime = session != null
            ? Debug.getRespondTimeInSession(
                session,
                source.bookSourceUrl,
                // 上游判断是 `status != FAILED`：UNCHECKABLE 也按成功计时。
                succeeded: task.status != CheckStatus.failed,
              )
            : Debug.getRespondTime(
                source.bookSourceUrl,
                succeeded: task.status != CheckStatus.failed,
              );
        task.duration = DateTime.now()
            .difference(task.startTime!)
            .inMilliseconds;

        // 兼容缺口探测会同步调用 runtime.evaluate，批量校验期间禁用，
        // 避免主 isolate 在任务收尾阶段再次阻塞；上游也没有这一步。

        // 构造与上游一致的 detail：
        // `if (PASSED) "" else listOf(getInvalidGroupNames(), outcome.message,
        //  // Error: 注释行).filter { it.isNotEmpty() }.distinct().joinToString(" | ")`
        var detail = '';
        if (task.status != CheckStatus.passed) {
          final invalidNames = source.getInvalidGroupNames();
          detail = <String>{
            if (invalidNames.isNotEmpty) invalidNames,
            if ((task.error ?? '').isNotEmpty) task.error!,
            if (CheckSource.wSourceComment) _errorCommentOf(source),
          }.where((e) => e.isNotEmpty).join(' | ');
        }

        // 原子写回：校验期间书源被编辑时放弃本次结果，避免覆盖新配置。
        final written = await completeCheckAtomically(
          source,
          task.status,
          detail,
          selectedLastUpdateTime: task.source.lastUpdateTime,
          selectedCheckRevision: task.source.checkRevision,
          fullLog: Debug.checkLogOf(source.bookSourceUrl),
        ).timeout(const Duration(seconds: 5));
        if (!written) {
          task.status = CheckStatus.skipped;
          task.error = AppI18n.t('source_changed_skip_check_result');
          final session = _sessionId;
          if (session != null) {
            Debug.updateFinalMessage(
              session,
              source.bookSourceUrl,
              task.error!,
            );
            Debug.recordCheckResult(
              session,
              source.bookSourceUrl,
              CheckSourceResult(CheckSourceStatus.notCompleted, task.error!),
            );
          }
        }
        // 记录命中的失效项：可能不止一个（搜索失效 + 发现失效 …），
        // 详情里逐条展示，不要挤在一条 error 里
        final invalid = source.getInvalidGroupNames();
        task.failedGroups = invalid.isEmpty
            ? const []
            : invalid
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList(growable: false);

        // 通过的源不留完整日志：批量校验几百个源时缓冲上限会把早期日志挤掉，
        // 清掉成功源的，把容量让给失败源（真正需要排查的那些）。
        if (task.status == CheckStatus.passed) {
          Debug.clearCheckLog(source.bookSourceUrl);
        }

        if (kDebugMode) {
          debugPrint(
            '[check] done ${source.bookSourceUrl} status=${task.status.name}',
          );
        }
      }
    }
  }

  // ==================== 检验状态持久化（对应上游 showSourceCheckStatus）====================

  /// 最近一次检验状态（url -> 'passed' | 'failed'）
  static final Map<String, String> lastCheckStatus = {};

  /// 批量检查期间收集到的 Packages 兼容缺口（书源 URL -> 缺口清单）
  ///
  /// 本端增强：书源把 `Packages.xxx` 调用包在 try/catch 里时，缺实现的
  /// 错误会被静默吞掉，只表现为「列表为空」。检查过程中顺手收集，
  /// 跑完一批就能知道该补哪些类，无需逐个书源开控制台。
  static final Map<String, String> missingPackagesBySource = {};

  /// 当前 JS 求值所属的书源 URL，供 JS 兼容层的缺包桥做归属判断。
  static String? _currentMissingPackageUrl;

  /// 设置当前缺包归属；worker 的桥回调在主 isolate 执行，槽位可跨 isolate 生效。
  static void beginMissingPackageCollection(String url) {
    _currentMissingPackageUrl = url;
  }

  static void endMissingPackageCollection() {
    _currentMissingPackageUrl = null;
  }

  /// JS 兼容层缺包回调：按路径计数并写入当前书源。
  static void recordMissingPackage(String path, {String? url}) {
    // 空串来自未注入 __legavaCurrentSourceUrl 的旧 runtime，等同未提供。
    if (url == null || url.isEmpty) url = _currentMissingPackageUrl;
    if (url == null || url.isEmpty) return;
    final report = missingPackagesBySource[url] ?? '';
    final lines = report.split('\n').where((line) => line.trim().isNotEmpty);
    final counts = <String, int>{};
    final pattern = RegExp(r'^(\d+)×\s+(.+)$');
    for (final line in lines) {
      final match = pattern.firstMatch(line.trim());
      if (match == null) continue;
      counts[match.group(2)!] = int.tryParse(match.group(1)!) ?? 0;
    }
    counts[path] = (counts[path] ?? 0) + 1;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    missingPackagesBySource[url] = sorted
        .map((e) => '${e.value}×  ${e.key}')
        .join('\n');
  }

  /// 兼容缺口的分组名（本端增强）
  ///
  /// 写进书源分组而不是只放内存，才能像「搜索失效」那样被列表筛选、
  /// 被搜索框搜到，并在重启后仍然可见。
  static const String compatMissingGroup = '兼容缺口';

  /// 本源有兼容缺口时写入固定分组，供“未兼容”筛选持久化识别。
  static void applyCompatibilityGroup(BookSource source) {
    final report = missingPackagesBySource[source.bookSourceUrl];
    if (report == null || report.isEmpty) return;
    source.addGroup(compatMissingGroup);
  }

  /// 跨书源聚合缺口，按总调用次数降序
  ///
  /// 输出形如 `12×  java.util.zip.ZipInputStream.<init>`，直接告诉
  /// 兼容层该优先补哪些类。
  static String missingPackagesReport() {
    if (missingPackagesBySource.isEmpty) return '（无）';
    final agg = <String, int>{};
    final lineRe = RegExp(r'^(\d+)×\s+(.+)$');
    for (final text in missingPackagesBySource.values) {
      for (final line in text.split('\n')) {
        final m = lineRe.firstMatch(line.trim());
        if (m == null) continue;
        final count = int.tryParse(m.group(1) ?? '') ?? 0;
        final path = (m.group(2) ?? '').trim();
        if (path.isEmpty) continue;
        agg[path] = (agg[path] ?? 0) + count;
      }
    }
    if (agg.isEmpty) return '（无）';
    final entries = agg.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final buf = StringBuffer();
    for (final e in entries) {
      buf.writeln('${e.value}×  ${e.key}');
    }
    return buf.toString().trimRight();
  }

  static String _checkStatusCacheKey(String bookSourceUrl) =>
      'sourceCheckStatus_$bookSourceUrl';

  /// 校验时间戳单独存一个 key
  ///
  /// 对应上游 `BookSourceCheckState.checkedAt`（毫秒）。不并进 `state|detail`
  /// 字符串：那样会破坏既有格式（第二位就是 detail），旧数据解析会错位。
  /// 单独 key 对存量数据零影响——没有时间戳时按「未知」处理。
  static String _checkStatusAtCacheKey(String bookSourceUrl) =>
      'sourceCheckStatusAt_$bookSourceUrl';

  /// 校验结果对应的书源内容指纹（对应上游 `BookSource.checkContent()`）
  ///
  /// 上游做法：把书源序列化，但把 6 个**不影响抓取结果**的字段归一化后再比。
  /// 即改名、排序、启用开关、更新时间、响应耗时、权重都不算「内容变了」，
  /// 只有规则本身（搜索/发现/详情/目录/正文/请求头/jsLib…）变了才让
  /// 上次的校验结果失效。
  ///
  /// 这里只存 MD5：jsLib 可能有 1MB+，整串塞进 cache 没必要。
  static String checkContentOf(BookSource source) {
    final json = source.toJson();
    json['custom_order'] = 0;
    json['enabled'] = true;
    json['enabled_explore'] = true;
    json['last_update_time'] = 0;
    json['respond_time'] = 0;
    json['weight'] = 0;
    return MD5Utils.md5Encode(jsonEncode(json));
  }

  /// 书源改动是否**不影响**上次校验结果
  ///
  /// 对应上游 `BookSourceDao.update()` 里的
  /// `if (current.checkContent() != source.checkContent()) saveCheckStates(...)`：
  /// 只改了名称/排序/启用状态这类字段时，校验结果继续沿用。
  static bool isSameCheckContent(BookSource a, BookSource b) =>
      checkContentOf(a) == checkContentOf(b);

  static String _checkSourceRevisionCacheKey(String bookSourceUrl) =>
      'sourceCheckRev_$bookSourceUrl';

  /// 读取上次校验时记录的内容指纹
  static Future<String?> getCheckSourceRevision(String bookSourceUrl) async {
    try {
      final cached = await appDb.cacheDao.get(
        _checkSourceRevisionCacheKey(bookSourceUrl),
      );
      final value = cached?.value.value;
      return (value == null || value.isEmpty) ? null : value;
    } catch (_) {
      return null;
    }
  }

  /// 读取本轮校验 revision（对应上游 BookSourceCheckState.revision）。
  ///
  /// 本端 cache 只存规则内容指纹；API 的 revision 与 sourceRevision
  /// 无法完全拆分时，至少保证两个字段都有值且语义明确。
  static Future<String?> getCheckRevision(String bookSourceUrl) async =>
      getCheckSourceRevision(bookSourceUrl);

  /// 读取上次校验时间（毫秒时间戳），无记录返回 null
  static Future<int?> getCheckStatusAt(String bookSourceUrl) async {
    try {
      final cached = await appDb.cacheDao.get(
        _checkStatusAtCacheKey(bookSourceUrl),
      );
      final value = cached?.value.value;
      if (value == null || value.isEmpty) return null;
      return int.tryParse(value);
    } catch (_) {
      return null;
    }
  }

  /// 读取单个书源的持久化检验状态（供书源管理页展示）
  ///
  /// 返回 'passed' / 'failed' / null（从未检验）；同时更新内存映射。
  static Future<String?> getCheckStatus(
    String bookSourceUrl, {

    /// 传了书源就顺带校验「内容指纹是否还对得上」：
    /// 规则被改动过时，上次的校验结果不再可信，按「未校验」返回
    BookSource? source,
  }) async {
    try {
      final cached = await appDb.cacheDao.get(
        _checkStatusCacheKey(bookSourceUrl),
      );
      final value = cached?.value.value;
      if (value == null || value.isEmpty) return null;
      // 书源规则改过 → 上次的校验结果失效（对应上游 sourceRevision 机制）
      if (source != null) {
        final storedRev = await getCheckSourceRevision(bookSourceUrl);
        if (storedRev != null && storedRev != checkContentOf(source)) {
          lastCheckStatus.remove(bookSourceUrl);
          return null;
        }
      }
      final state = value.split('|').first;
      final normalized = state.toUpperCase();
      lastCheckStatus[bookSourceUrl] = normalized;
      return normalized;
    } catch (_) {
      return null;
    }
  }

  /// SQLite `IN` 变量上限余量（对应上游 BOOK_SOURCE_QUERY_CHUNK_SIZE）。
  static const int _queryChunkSize = 900;

  static List<List<T>> _chunks<T>(List<T> values) {
    final chunks = <List<T>>[];
    for (var i = 0; i < values.length; i += _queryChunkSize) {
      chunks.add(
        values.sublist(i, (i + _queryChunkSize).clamp(0, values.length)),
      );
    }
    return chunks;
  }

  static Future<List<BookSourcePart>> _getBookSourcePartsChunked(
    List<String> urls,
  ) async {
    final result = <BookSourcePart>[];
    for (final chunk in _chunks(urls)) {
      result.addAll(await appDb.bookSourceDao.getBookSourceParts(chunk));
    }
    return result;
  }

  /// 批量读取校验状态（返回 url → state）
  ///
  /// 一次查 cache 表；循环里逐个 [getCheckStatus] 在书源上千时是 N 次查询。
  /// 同时批量取回内容指纹：cache 只存 `state|detail` 字符串，无法把
  /// sourceRevision 塞进同一条记录，所以用独立 key 做等价校验——上游
  /// `BookSourceDao.update()` 在内容变化时重置状态，这里让旧状态直接不返回，
  /// 避免规则改了仍显示上一次的通过/失败。
  static Future<Map<String, String>> getCheckStatuses(
    List<String> bookSourceUrls,
  ) async {
    if (bookSourceUrls.isEmpty) return {};
    try {
      final values = <String, String>{};
      final sources = <String, bs_source.BookSource>{};
      for (final chunk in _chunks(bookSourceUrls)) {
        final statusKeys = chunk.map(_checkStatusCacheKey).toList();
        final revisionKeys = chunk.map(_checkSourceRevisionCacheKey).toList();
        final snapshot = await appDb.runInTransaction(() async {
          return (
            values: await appDb.cacheDao.getValues([
              ...statusKeys,
              ...revisionKeys,
            ]),
            sources: await appDb.bookSourceDao.getBookSources(chunk),
          );
        });
        values.addAll(snapshot.values);
        for (final source in snapshot.sources) {
          sources[source.bookSourceUrl] = source;
        }
      }
      final result = <String, String>{};
      for (final url in bookSourceUrls) {
        final value = values[_checkStatusCacheKey(url)];
        if (value == null || value.isEmpty) continue;
        final current = sources[url];
        final storedRev = values[_checkSourceRevisionCacheKey(url)];
        if (current != null &&
            storedRev != null &&
            storedRev.isNotEmpty &&
            storedRev != checkContentOf(current)) {
          lastCheckStatus.remove(url);
          continue;
        }
        result[url] = value.split('|').first;
      }
      lastCheckStatus.addAll(result);
      return result;
    } catch (_) {
      return {};
    }
  }

  /// 读取某个书源持久化的校验详情（重启后仍可查看）
  ///
  /// `getCheckStatus` 只返回 `split('|').first`（状态本身），detail 虽然写进了
  /// cache 却从没被读出来——重启应用后详情弹窗就只剩「失败/成功」。
  /// 这里把 `|` 之后的部分取回。detail 本身可能含 `|`，所以只按第一个切分。
  static Future<String?> getCheckDetail(String bookSourceUrl) async {
    try {
      final cached = await appDb.cacheDao.get(
        _checkStatusCacheKey(bookSourceUrl),
      );
      final value = cached?.value.value;
      if (value == null || value.isEmpty) return null;
      final idx = value.indexOf('|');
      if (idx < 0 || idx == value.length - 1) return null;
      var detail = value.substring(idx + 1).trim();
      // 旧数据（_errorText 引入前写入）带 `Exception: ` 类型前缀；
      // detail 是「失效项 | 异常消息 | 注释」三段拼接，前缀可能出现在
      // 开头或 `| ` 之后，这里两处都清掉，让新旧数据展示一致。
      detail = detail.replaceAllMapped(
        RegExp(
          r'(^|\|\s*)(Exception|Bad state|FormatException|StateError):\s*',
        ),
        (m) => m.group(1) ?? '',
      );
      return detail.isEmpty ? null : detail;
    } catch (_) {
      return null;
    }
  }

  /// 完整调试日志在 cache 表中的键前缀
  ///
  /// 与校验状态分开存：状态是单行（列表项显示），日志是完整过程（可达数 KB）。
  static String _checkLogCacheKey(String bookSourceUrl) =>
      'sourceCheckLog_$bookSourceUrl';

  /// 读取某书源的完整调试日志（重启后仍可查看）
  ///
  /// 原项目只持久化 `checkDetail`（失败原因），完整调试过程是内存态、
  /// 重启即丢。本端把 [Debug] 累积的整段日志也写库，便于事后排查。
  static Future<String?> getCheckLog(String bookSourceUrl) async {
    try {
      final cached = await appDb.cacheDao.get(_checkLogCacheKey(bookSourceUrl));
      final value = cached?.value.value;
      if (value == null || value.isEmpty) return null;
      return value;
    } catch (_) {
      return null;
    }
  }

  /// 开始校验单源前登记 Revision（对应上游 `BookSourceDao.beginCheck`）。
  ///
  /// 先用当前库里的 part 与任务携带的 part 比对 lastUpdateTime /
  /// checkRevision / sourceRevision；任一不一致就返回 null，不写任何 DB。
  /// 一致时一次性把状态重置为 NEEDS_CHECK，并返回新 revision 供写回时
  /// 做乐观锁。[currentSource] 只用来生成本端等价的 sourceRevision 指纹。
  static Future<String?> beginCheck(
    BookSourcePart selected,
    BookSource currentSource,
  ) async {
    try {
      return await driftDb.transaction(() async {
        final current = await appDb.bookSourceDao.getBookSourcePart(
          selected.bookSourceUrl,
        );
        if (current == null ||
            current.lastUpdateTime != selected.lastUpdateTime ||
            current.checkRevision != selected.checkRevision ||
            current.sourceRevision != selected.sourceRevision) {
          return null;
        }
        final revision =
            '${DateTime.now().millisecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}';
        await driftDb
            .into(driftDb.bookSourceCheckStates)
            .insert(
              BookSourceCheckStatesCompanion.insert(
                bookSourceUrl: selected.bookSourceUrl,
                revision: Value(revision),
                sourceRevision: Value(checkContentOf(currentSource)),
                status: const Value('NEEDS_CHECK'),
                checkedAt: const Value(0),
                detail: const Value(''),
              ),
              mode: InsertMode.insertOrReplace,
            );
        return revision;
      });
    } catch (_) {
      return null;
    }
  }

  /// 原子写回单源校验结果（对应上游 completeCheck）。
  ///
  /// 写回前再次读取书的更新时间：校验期间用户编辑了源就放弃本次结果，
  /// 避免长时间校验把新配置覆盖掉。书源、状态、时间、指纹、完整日志在
  /// 同一个事务内落地，避免中途失败留下半套状态。
  static Future<bool> completeCheckAtomically(
    BookSource source,
    CheckStatus status,
    String detail, {
    required int selectedLastUpdateTime,
    required String? selectedCheckRevision,
    String? fullLog,
  }) async {
    try {
      return await driftDb.transaction(() async {
        final current = await appDb.bookSourceDao.getBookSource(
          source.bookSourceUrl,
        );
        if (current == null ||
            current.lastUpdateTime != selectedLastUpdateTime) {
          return false;
        }
        if (selectedCheckRevision != null) {
          final checkState =
              await (driftDb.select(
                    driftDb.bookSourceCheckStates,
                  )..where((t) => t.bookSourceUrl.equals(source.bookSourceUrl)))
                  .getSingleOrNull();
          if (checkState == null ||
              checkState.revision != selectedCheckRevision ||
              checkState.status != 'NEEDS_CHECK' ||
              checkState.sourceRevision != checkContentOf(current)) {
            return false;
          }
        }

        await appDb.bookSourceDao.updateBookSource(source);

        final now = DateTime.now().millisecondsSinceEpoch;
        final state = status.name.toUpperCase();
        final caches = <CachesCompanion>[
          CachesCompanion.insert(
            key: _checkStatusCacheKey(source.bookSourceUrl),
            value: Value(detail.isEmpty ? state : '$state|$detail'),
            deadline: 0,
          ),
          CachesCompanion.insert(
            key: _checkStatusAtCacheKey(source.bookSourceUrl),
            value: Value('$now'),
            deadline: 0,
          ),
          CachesCompanion.insert(
            key: _checkSourceRevisionCacheKey(source.bookSourceUrl),
            value: Value(checkContentOf(source)),
            deadline: 0,
          ),
          if (fullLog != null && fullLog.isNotEmpty)
            CachesCompanion.insert(
              key: _checkLogCacheKey(source.bookSourceUrl),
              value: Value(fullLog),
              deadline: 0,
            ),
        ];
        for (final cache in caches) {
          await driftDb
              .into(driftDb.caches)
              .insert(cache, mode: InsertMode.insertOrReplace);
        }
        await driftDb
            .into(driftDb.bookSourceCheckStates)
            .insert(
              BookSourceCheckStatesCompanion.insert(
                bookSourceUrl: source.bookSourceUrl,
                revision: Value('$now-${Random.secure().nextInt(1 << 30)}'),
                sourceRevision: Value(checkContentOf(source)),
                status: Value(state),
                checkedAt: Value(now),
                detail: Value(detail),
              ),
              mode: InsertMode.insertOrReplace,
            );
        lastCheckStatus[source.bookSourceUrl] = status.name.toUpperCase();
        return true;
      });
    } catch (_) {
      return false;
    }
  }

  /// 保存单个书源的检验状态
  ///
  /// 两种调用方式：
  /// - `saveCheckStatus(url, state: 'uncheckable', detail: ...)`（可表达不可校验）
  /// - `saveCheckStatus(url, passed: true/false)`（兼容原有调用）
  static Future<void> saveCheckStatus(
    String bookSourceUrl, {
    bool? passed,
    String? state,
    String? detail,
    String? fullLog,

    /// 校验时的书源对象：传了就一并记录内容指纹，
    /// 之后书源规则被改动时，这条状态会被判定为失效
    BookSource? source,
  }) async {
    final resolvedState =
        state ??
        (passed == true ? CheckStatus.passed.name : CheckStatus.failed.name);
    final normalizedState = resolvedState.toUpperCase();
    lastCheckStatus[bookSourceUrl] = normalizedState;
    try {
      await appDb.cacheDao.insert(
        cache: CachesCompanion.insert(
          key: _checkStatusCacheKey(bookSourceUrl),
          value: Value(
            detail == null || detail.isEmpty
                ? normalizedState
                : '$normalizedState|$detail',
          ),
          deadline: 0,
        ),
      );
      // 校验时间（对应上游 BookSourceCheckState.checkedAt）
      await appDb.cacheDao.insert(
        cache: CachesCompanion.insert(
          key: _checkStatusAtCacheKey(bookSourceUrl),
          value: Value('${DateTime.now().millisecondsSinceEpoch}'),
          deadline: 0,
        ),
      );
      // 内容指纹（对应上游 BookSourceCheckState.sourceRevision）：
      // 记下「这条状态是针对哪个版本的书源规则」算出来的
      if (source != null) {
        await appDb.cacheDao.insert(
          cache: CachesCompanion.insert(
            key: _checkSourceRevisionCacheKey(bookSourceUrl),
            value: Value(checkContentOf(source)),
            deadline: 0,
          ),
        );
      }
      // 完整调试日志单独存：状态是单行，日志是整段过程
      if (fullLog != null && fullLog.isNotEmpty) {
        await appDb.cacheDao.insert(
          cache: CachesCompanion.insert(
            key: _checkLogCacheKey(bookSourceUrl),
            value: Value(fullLog),
            deadline: 0,
          ),
        );
      }

      // 镜像写入上游的 book_source_check_states 表：
      // cache 仍是读取主存储（避免一次改动切换两条链路），但表结构与
      // revision 乐观锁字段在此保持同步，供 DAO 视图 JOIN 与 API 使用。
      final now = DateTime.now().millisecondsSinceEpoch;
      await driftDb
          .into(driftDb.bookSourceCheckStates)
          .insert(
            BookSourceCheckStatesCompanion.insert(
              bookSourceUrl: bookSourceUrl,
              revision: Value('$now-${Random.secure().nextInt(1 << 30)}'),
              sourceRevision: Value(
                source == null ? '' : checkContentOf(source),
              ),
              status: Value(resolvedState.toUpperCase()),
              checkedAt: Value(now),
              detail: Value(detail ?? ''),
            ),
            mode: InsertMode.insertOrReplace,
          );
    } catch (_) {
      // 状态持久化失败不影响校验流程
    }
  }

  /// 修复历史脏数据：把本地化分组名还原成稳定分组名。
  ///
  /// 早期版本把 `check_source_*_invalid` 的翻译写进书源分组，导致
  /// `getInvalidGroupNames()` 的非中文判据失效，也无法按固定名移除。
  /// 这里只替换已知 key/翻译，用户自定义分组不会被误改。
  static bool _groupMigrated = false;

  static Future<void> migrateLegacyCheckGroups() async {
    // 每个进程只跑一次：改动是幂等的，但读全表在书源很多时不便宜
    if (_groupMigrated) return;
    _groupMigrated = true;
    try {
      final rows = await appDb.bookSourceDao.getGroupMigrationRows();
      final updates = <String, String>{};
      for (final row in rows) {
        final parts = row.group.splitNotBlankByRegex(
          AppPattern.splitGroupRegex,
        );
        var changed = false;
        final fixed = <String>[];
        for (final g in parts) {
          final canonical = BookSource.canonicalizeCheckGroup(g);
          if (canonical != g) {
            changed = true;
            fixed.add(canonical);
          } else {
            fixed.add(g);
          }
        }
        if (changed) updates[row.url] = fixed.join(',');
      }
      if (updates.isEmpty) return;
      await appDb.bookSourceDao.upGroups(updates);
      AppLog().put('修复 ${updates.length} 个书源的历史分组名');
    } catch (e) {
      AppLog().put('修复历史分组名失败: $e');
    }
  }

  /// 清除某个书源的校验状态
  ///
  /// 原项目用 `BookSourceCheckState` 表 + `ForeignKey(onDelete = CASCADE)`
  /// 实现「删书源即级联删状态」；legava 的状态存在 cache 表（无外键），
  /// 必须手动清理，否则删除后重新导入同一个书源，列表里仍挂着上一次的
  /// 「校验失败」小字。
  static Future<void> clearCheckStatus(String bookSourceUrl) async {
    lastCheckStatus.remove(bookSourceUrl);
    try {
      await appDb.cacheDao.deleteByKey(_checkStatusCacheKey(bookSourceUrl));
      // 时间戳与内容指纹都是独立 key，一并清掉
      //（否则重新导入会显示上次的校验时间、或误判新内容已校验过）
      await appDb.cacheDao.deleteByKey(_checkStatusAtCacheKey(bookSourceUrl));
      await appDb.cacheDao.deleteByKey(
        _checkSourceRevisionCacheKey(bookSourceUrl),
      );
      await appDb.cacheDao.deleteByKey(_checkLogCacheKey(bookSourceUrl));
      // 上游状态表由外键级联删除；legava 的 cache 与状态表是双写，
      // 这里必须同步删除，否则 JOIN 查询仍会读到旧 checkStatus/detail。
      await (driftDb.delete(
        driftDb.bookSourceCheckStates,
      )..where((t) => t.bookSourceUrl.equals(bookSourceUrl))).go();
    } catch (_) {
      // 清理失败不影响删除流程
    }
  }

  /// 判断是否为书源 JS 规则错误。
  ///
  /// QuickJS 在 worker/主 isolate 的错误对象没有统一 Dart 类型，统一在这里
  /// 按错误名识别，避免再靠宽泛的 `contains('js')` 把普通网站错误误分类。
  static bool _isJsCheckError(Object e) {
    final text = e.toString();
    const markers = <String>[
      'JSError',
      'ScriptException',
      'WrappedException',
      'TypeError',
      'ReferenceError',
      'SyntaxError',
      'InternalError: interrupted',
      'JS执行失败',
    ];
    for (final marker in markers) {
      if (text.contains(marker)) return true;
    }
    return false;
  }

  /// 取异常的「消息本身」（对应原项目 `Throwable.localizedMessage`）
  ///
  /// 原项目用的是 `localizedMessage`，不含类型前缀；Dart 的 `toString()`
  /// 会带上 `Exception: ` / `Bad state: ` 之类，列表小字里既占宽又没信息量。
  static String _errorText(Object e) {
    final text = e.toString();
    return text.replaceFirst(
      RegExp(
        r'^(NoStackTraceException|Exception|Bad state|FormatException|StateError):\s*',
      ),
      '',
    );
  }

  /// 域名可达性探测（对应原项目 `isDomainReachable`）
  ///
  /// 用 **TCP 连接**判断而不是 ICMP ping：很多站点禁 ping 但 HTTP 正常。
  /// 超时参数照搬原项目：整体 2 秒、连接 1.6 秒
  ///（留 400ms 给 DNS 解析，二者不可等长）。
  /// 取书源注释里的错误行
  ///
  /// 对应原项目 `bookSourceComment?.lineSequence()?.firstOrNull {
  /// it.startsWith("// Error: ") }`：注释里只会有一条错误行。
  String _errorCommentOf(BookSource source) {
    final comment = source.bookSourceComment;
    if (comment == null || comment.isEmpty) return '';
    for (final line in comment.split('\n')) {
      if (line.startsWith('// Error: ')) return line;
    }
    return '';
  }

  /// 解析书源地址的 (host, port)（对应原项目 `parseCheckSourceEndpoint`）
  ///
  /// 返回 null 表示「不是可连接的 http(s) 链接」。原项目此时**不判失效**，
  /// 而是记 `domainUnchecked = true`，校验通过时把状态降级为
  /// `UNCHECKABLE`（消息「无法校验:源地址不是http链接」）。
  (String, int)? _parseEndpoint(String url) {
    try {
      final raw = url.split('#').first;
      final uri = Uri.tryParse(raw);
      if (uri == null || uri.host.isEmpty) return null;
      if (uri.scheme != 'http' && uri.scheme != 'https') return null;
      final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
      return (uri.host, port);
    } catch (_) {
      return null;
    }
  }

  /// 域名可达性探测（对应原项目 `isDomainReachable(endpoint)`）
  Future<bool> _isDomainReachable((String, int) endpoint) async {
    try {
      final (host, port) = endpoint;
      return await Future(() async {
        final socket = await Socket.connect(
          host,
          port,
          timeout: const Duration(milliseconds: 1600),
        );
        socket.destroy();
        return true;
      }).timeout(const Duration(seconds: 2), onTimeout: () => false);
    } catch (_) {
      return false;
    }
  }

  /// 执行校验（对应原项目 doCheckSource）
  ///
  /// [source] 书源对象
  Future<bool> _doCheckSource(
    BookSource source,
    CheckTask task,
    Object? token,
  ) async {
    void ensureActive() {
      if (!_isRunning || token == null || _taskTokens[task] != token) {
        throw const NoStackTraceException('校验已停止');
      }
      if (_paused) throw const _CheckPausedException();
    }

    ensureActive();
    // 域名「未能检查」（不是 http 链接 / 解析不出 host）
    // 对应原项目 domainUnchecked：不判失效，校验通过时降级为 UNCHECKABLE
    var domainUnchecked = false;

    // 开始校验
    final session = _sessionId;
    if (session != null) Debug.startChecking(session, source.bookSourceUrl);

    // 移除无效分组和错误注释
    source.removeInvalidGroups();
    // 一并清掉上一次的「兼容缺口」标记：本次会按实际调用重新判定，
    // 否则该书源修好后旧标记会一直留着。
    source.removeGroup(compatMissingGroup);
    // 错误注释的读写受 wSourceComment 控制（默认开启，与原项目一致）
    if (CheckSource.wSourceComment) {
      source.removeErrorComment();
    }

    // 域名可达性预检（对应原项目 isDomainReachable）
    //
    // 受 CheckSource.checkDomain 控制，**默认关闭**（与原项目一致）：
    // 部分站点对非常规 TCP 探测敏感，误判代价高于收益。
    ensureActive();
    if (CheckSource.checkDomain) {
      await Future.delayed(Duration.zero);
      final endpoint = _parseEndpoint(source.bookSourceUrl);
      if (endpoint == null) {
        // 解析不出 host/port → 只标记「未检查」，不判失效
        domainUnchecked = true;
      } else if (await _isDomainReachable(endpoint)) {
        // 可达：清掉上一次的「域名失效」标记
        source.removeGroup(BookSource.checkGroupDomainInvalid);
      } else {
        source.addGroup(BookSource.checkGroupDomainInvalid);
        // 原项目抛 NoStackTraceException("源地址不可访问")，
        // 分组名与异常消息不是同一句。
        throw NoStackTraceException(
          AppI18n.t('check_source_domain_unreachable'),
        );
      }
    }

    // 校验搜索书籍（对应原项目 159-173行）
    ensureActive();
    if (CheckSource.checkSearch) {
      await Future.delayed(Duration.zero);
      final searchWord = source.getCheckKeyword(CheckSource.keyword);
      if (source.isJsSource ||
          (source.searchUrl != null && source.searchUrl!.isNotEmpty)) {
        source.removeGroup(BookSource.checkGroupSearchRuleEmpty);
        try {
          final searchBooks = await WebBook.searchBookAwait(source, searchWord);
          ensureActive();
          if (searchBooks.isEmpty) {
            source.addGroup(BookSource.checkGroupSearchInvalid);
          } else {
            source.removeGroup(BookSource.checkGroupSearchInvalid);
            await _checkBook(
              searchBooks.first.toBook(),
              source,
              ensureActive: ensureActive,
            );
          }
        } catch (e) {
          // 上游请求异常直接冒泡，统一归类为网站失效。
          rethrow;
        }
      } else {
        // 对齐上游：规则为空只抛异常，不写入分组。
        throw const NoStackTraceException(
          BookSource.checkGroupSearchRuleEmpty,
        );
      }
    }

    // 校验发现书籍（对应原项目 CheckSourceService.kt 175-191行）
    // 对应原项目: if (CheckSource.checkDiscovery && !source.exploreUrl.isNullOrBlank())
    ensureActive();
    await Future.delayed(Duration.zero);
    if (CheckSource.checkDiscovery &&
        source.exploreUrl != null &&
        source.exploreUrl!.trim().isNotEmpty) {
      // 对应原项目: val url = source.exploreKinds().firstOrNull { !it.url.isNullOrBlank() }?.url
      final exploreKinds = await source.exploreKinds();
      ensureActive();

      // 查找第一个有 URL 的分类
      String? url;
      for (final kind in exploreKinds) {
        // 上游同样把发现脚本错误塞进 ExploreKind.url；这里必须识别 ERROR:
        // 前缀，否则会把堆栈当 URL 请求，把单源拖到超时。
        if (kind.title.startsWith('ERROR:')) continue;
        if (kind.url != null && kind.url!.trim().isNotEmpty) {
          url = kind.url;
          break;
        }
      }

      // 对应原项目: if (url.isNullOrBlank())
      if (url == null || url.trim().isEmpty) {
        // 对齐上游：规则为空只抛异常，不写入分组。
        throw const NoStackTraceException(
          BookSource.checkGroupExploreRuleEmpty,
        );
      } else {
        source.removeGroup(BookSource.checkGroupExploreRuleEmpty);
        try {
          final exploreBooks = await WebBook.exploreBookAwait(source, url);
          ensureActive();
          if (exploreBooks.isEmpty) {
            source.addGroup(BookSource.checkGroupExploreInvalid);
          } else {
            source.removeGroup(BookSource.checkGroupExploreInvalid);
            await _checkBook(
              exploreBooks.first.toBook(),
              source,
              ensureActive: ensureActive,
              isSearchBook: false,
            );
          }
        } catch (e) {
          // 上游请求异常直接冒泡，统一归类为网站失效。
          rethrow;
        }
      }
    }

    // 检查最终校验结果（对应原项目 192-196行）
    ensureActive();
    final finalCheckMessage = source.getInvalidGroupNames();
    if (finalCheckMessage.isNotEmpty) {
      throw NoStackTraceException(finalCheckMessage);
    }

    // 域名未能检查（不是 http 链接）：交由 _checkSource 降级为 UNCHECKABLE
    return domainUnchecked;
  }

  /// 校验书源的详情目录正文（对应原项目 checkBook）
  ///
  /// [book] 书籍对象
  /// [source] 书源对象
  /// [isSearchBook] 是否是搜索得到的书籍
  Future<void> _checkBook(
    Book book,
    BookSource source, {
    required void Function() ensureActive,
    bool isSearchBook = true,
  }) async {
    try {
      ensureActive();
      // 校验详情（对应原项目 203-209行）
      await Future.delayed(Duration.zero);
      if (!CheckSource.checkInfo) {
        return;
      }

      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }
      ensureActive();

      // 校验目录
      // 校验目录（对应原项目 210-218行）
      await Future.delayed(Duration.zero);
      if (!CheckSource.checkCategory ||
          source.bookSourceType == BookSourceType.file) {
        return;
      }

      final toc = await WebBook.getChapterListAwait(source, book);
      ensureActive();

      // 过滤卷章节
      // 过滤卷章节并取前2个
      await Future.delayed(Duration.zero);
      final filteredToc = toc
          .where(
            (chapter) =>
                !(chapter.isVolume && chapter.url.startsWith(chapter.title)),
          )
          .take(2)
          .toList();

      // 上游 selectCheckSourceChapter 在无可读章节时抛 TocEmptyException，
      // 本端原来访问 filteredToc.first 会抛 StateError 并被误判为网站失效。
      if (filteredToc.isEmpty) {
        throw TocEmptyException(AppI18n.t('toc_empty'));
      }
      final nextChapterUrl = filteredToc.length > 1
          ? filteredToc[1].url
          : filteredToc.first.url;

      // 校验正文（对应原项目 219-229行）
      if (!CheckSource.checkContent) {
        return;
      }

      // 依赖 WebBook.getContentAwait 内部抛出 ContentEmptyException
      // 对应原项目 Line 223-229: WebBook.getContentAwait(...) 会自行抛 ContentEmptyException
      await WebBook.getContentAwait(
        source,
        book,
        filteredToc.first,
        nextChapterUrl: nextChapterUrl,
        needSave: false,
      );
    } catch (e) {
      // 上游 runCatching.onSuccess 才移除失效分组；这里 catch 后必须 return，
      // 否则刚加入的「目录/正文失效」会立刻被下面的成功逻辑清掉。
      final bookType = isSearchBook
          ? AppI18n.t('check_source_search_label')
          : AppI18n.t('check_source_explore_label');
      if (e is ContentEmptyException) {
        source.addGroup(I18nFmt.checkSourceContentInvalidArg(bookType));
        return;
      } else if (e is TocEmptyException) {
        source.addGroup(I18nFmt.checkSourceTocInvalidArg(bookType));
        return;
      } else {
        rethrow;
      }
    }

    final bookType = isSearchBook
        ? AppI18n.t('check_source_search_label')
        : AppI18n.t('check_source_explore_label');
    source.removeGroup(I18nFmt.checkSourceTocInvalidArg(bookType));
    source.removeGroup(I18nFmt.checkSourceContentInvalidArg(bookType));
  }
}

/// 全局书源校验服务实例
final checkSourceService = CheckSourceService();

class _CheckSourceListeners {
  _CheckSourceListeners({this.onProgress, this.onComplete, this.sessionId});

  final void Function(String message, int current, int total)? onProgress;
  final void Function()? onComplete;
  final int? sessionId;
}

class _CheckPausedException implements Exception {
  const _CheckPausedException();
}
