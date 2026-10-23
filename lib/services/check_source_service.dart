/// 书源校验服务 - 对应原 Android 项目的 service/CheckSourceService.kt
///
/// 负责后台校验书源的可用性
library;

import 'dart:async';

import 'package:drift/drift.dart' show Value; // Value
import '../../data/entities/book_source_part.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book.dart';
import '../../exceptions/content_empty_exception.dart'; // ContentEmptyException
import '../../exceptions/toc_empty_exception.dart'; // TocEmptyException
import '../../helpers/source/book_source_extensions.dart'; // exploreKinds extension
import '../../view_models/web_book.dart';
import '../../models/check_source.dart';
import '../../models/debug.dart';
import '../../constants/book_source_type.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../data/app_database.dart'; // appDb
import '../../data/app_database_schema.dart' show CachesCompanion; // CachesCompanion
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

  /// 不可校验（非 HTTP 书源：本地文件 / JS 单文件 / 定时任务书源）
  ///
  /// 与 failed 区分：这类源根本没有可请求的搜索入口，
  /// 计入失败会让校验结果失真（对应上游 BookSourceCheckState 的不可校验态）。
  uncheckable,
}

/// 书源是否具备可校验的网络入口（对应上游"非 http 不可校验"）
///
/// 只有 http/https 书源才能走搜索校验；`file://`、`js:`、`auto_task:` 等
/// 一律不可校验。
bool isCheckableSource(String bookSourceUrl) {
  final url = bookSourceUrl.trim().toLowerCase();
  return url.startsWith('http://') || url.startsWith('https://');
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
  Timer? _checkTimer;
  bool _isRunning = false;
  int _currentIndex = 0;

  /// 当前校验会话 id（对应上游 CheckSourceService.checkSessionId）
  ///
  /// 一次「校验书源」= 一个 Debug 会话：进度消息、结果快照都按会话隔离，
  /// 这样 API 侧可以用 sessionToken 查询本次校验的进度与结果。
  int? _sessionId;

  /// 当前校验会话 id（供 API/界面读取）
  int? get sessionId => _sessionId;

  /// 并发数（对应原项目 threadCount，读取 AppConfig 配置）
  int get _concurrentCount => AppConfig.instance.threadCount;

  /// 当前正在进行的校验任务数
  int _runningCount = 0;

  /// 进度回调（对应原项目 postEvent(EventBus.CHECK_SOURCE, notificationMsg)）
  ///
  /// 这是 static 字段，生命周期与 App 等长。赋值方务必在页面 dispose 时置 null，
  /// 否则会长期持有已卸载页面的 BuildContext / State / WidgetRef。
  static Function(String message, int current, int total)? onProgress;

  /// 完成回调（对应原项目 postEvent(EventBus.CHECK_SOURCE_DONE, 0)）
  ///
  /// 同 [onProgress]，赋值方需在 dispose 时置 null。
  static Function()? onComplete;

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
  void start(List<BookSourcePart> sources, {int? sessionId}) {
    if (_isRunning) {
      AppLog().putDebug('已有书源在校验，等完成后再试');
      return;
    }

    if (sources.isEmpty) {
      AppLog().putDebug('没有要校验的书源');
      return;
    }

    // 开启校验会话（对应上游 CheckSource.start → Debug.tryStartCheckSession）
    final session = sessionId ?? Debug.tryStartCheckSession();
    if (session == null) {
      AppLog().putDebug('书源调试通道占用中，无法开始校验');
      return;
    }
    _sessionId = session;
    Debug.prepareCheckSession(
      session,
      sources.map((source) => source.bookSourceUrl),
    );
    // 对应上游 service 里的 markCheckServiceStarted
    Debug.markCheckServiceStarted(session);

    _tasks = sources.map((source) => CheckTask(source: source)).toList();
    _currentIndex = 0;
    _runningCount = 0;
    _isRunning = true;

    // 亮屏生命周期跟随校验任务本身，而不是发起校验的页面：
    // 页面销毁时校验仍在进行，若由页面负责关闭，回调被置空后亮屏将永远无法解除。
    unawaited(WakelockPlus.enable());

    // 输出开始信息
    AppLog().putDebug('开始校验 ${sources.length} 个书源');

    // 调用初始进度回调
    onProgress?.call(AppI18n.t('check_source_start'), 0, sources.length);

    // 开始处理
    unawaited(_processNextTask());
  }

  /// 结束当前校验会话（对应上游 finishCheckSession）
  ///
  /// 只结束自己持有的会话，避免把别人的调试/校验通道关掉。
  void _finishCheckSession() {
    final session = _sessionId;
    _sessionId = null;
    if (session == null) return;
    Debug.finishChecking(session);
  }

  /// 停止服务
  void stop() {
    _isRunning = false;
    _checkTimer?.cancel();
    _checkTimer = null;
    unawaited(WakelockPlus.disable());

    // 标记未完成的任务为已取消
    for (final task in _tasks) {
      if (task.status == CheckStatus.waiting ||
          task.status == CheckStatus.checking) {
        task.status = CheckStatus.skipped;
      }
    }

    // 等待所有正在运行的任务完成
    unawaited(_waitForRunningTasks());
  }

  /// 等待所有正在运行的任务完成
  Future<void> _waitForRunningTasks() async {
    while (_runningCount > 0) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    // 停止服务时同样要收尾校验态（对齐上游 finishChecking）
    _finishCheckSession();
  }

  /// 更新进度（对应原项目 upNotification）
  void _updateProgress(String sourceName, int current, int total) {
    final message = '$sourceName ($current/$total)';

    // 调用进度回调
    onProgress?.call(message, current, total);

    // 输出到控制台（调试用）
    AppLog().putDebug(message);
  }

  /// 恢复校验
  void resume() {
    if (!_isRunning && _tasks.isNotEmpty) {
      _isRunning = true;

      // 找到第一个未完成的任务
      final nextIndex = _tasks.indexWhere(
        (t) =>
            t.status == CheckStatus.waiting || t.status == CheckStatus.skipped,
      );

      if (nextIndex != -1) {
        _currentIndex = nextIndex;
        unawaited(_processNextTask());
      }
    }
  }

  /// 处理下一个任务（支持并发）
  Future<void> _processNextTask() async {
    // 如果已达到并发上限，等待
    if (_runningCount >= _concurrentCount) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (_isRunning) {
        await _processNextTask();
      }
      return;
    }

    // 查找下一个待处理的任务
    int nextIndex = -1;
    for (int i = _currentIndex; i < _tasks.length; i++) {
      if (_tasks[i].status == CheckStatus.waiting ||
          _tasks[i].status == CheckStatus.skipped) {
        nextIndex = i;
        break;
      }
    }

    // 如果没有待处理的任务，结束
    if (nextIndex == -1 || !_isRunning) {
      // 等待所有正在运行的任务完成
      while (_runningCount > 0 && _isRunning) {
        await Future.delayed(const Duration(milliseconds: 100));
      }
      _isRunning = false;
      unawaited(WakelockPlus.disable());

      // 对齐上游 finishCheckSession：必须收尾，否则 Debug.isChecking
      // 永久为 true（MCP 调试被拒、书源列表进度条失真、Debug.log 校验分支常开）
      _finishCheckSession();

      // 调用完成回调（对应原项目 postEvent(EventBus.CHECK_SOURCE_DONE, 0)）
      onComplete?.call();
      AppLog().putDebug('校验完成');
      return;
    }

    _currentIndex = nextIndex;
    final task = _tasks[_currentIndex];
    task.status = CheckStatus.checking;
    task.startTime = DateTime.now();
    _runningCount++;

    // 异步执行校验任务
    unawaited(
      _executeCheckTask(task)
          .then((_) {
            _runningCount--;

            // 继续处理下一个任务
            if (_isRunning) {
              unawaited(_processNextTask());
            }
          })
          .catchError((e) {
            _runningCount--;
            task.status = CheckStatus.failed;
            task.error = e.toString();
            task.duration = DateTime.now()
                .difference(task.startTime!)
                .inMilliseconds;

            // 继续处理下一个任务
            if (_isRunning) {
              unawaited(_processNextTask());
            }
          }),
    );
  }

  /// 执行单个校验任务
  Future<void> _executeCheckTask(CheckTask task) async {
    try {
      // 获取完整的 BookSource 实体
      final source = await appDb.bookSourceDao.getBookSource(
        task.source.bookSourceUrl,
      );
      if (source == null) {
        task.status = CheckStatus.skipped;
        task.error = AppI18n.t('source_not_exists');
        task.duration = DateTime.now()
            .difference(task.startTime!)
            .inMilliseconds;

        // 更新进度
        _updateProgressAfterTask();
        return;
      }

      // 非 HTTP 书源（本地文件/JS 单文件/定时任务书源）没有可请求的搜索入口，
      // 不能按"失败"处理：标记为不可校验并说明原因（对应上游 check 状态扩展）。
      if (!isCheckableSource(source.bookSourceUrl)) {
        task.status = CheckStatus.uncheckable;
        task.error = AppI18n.t('source_not_checkable');
        task.duration = DateTime.now()
            .difference(task.startTime!)
            .inMilliseconds;
        await saveCheckStatus(
          source.bookSourceUrl,
          state: CheckStatus.uncheckable.name,
          detail: task.error,
        );
        final session = _sessionId;
        if (session != null) {
          Debug.updateCheckMessage(
            session,
            source.bookSourceUrl,
            task.error ?? '',
          );
          Debug.recordCheckResult(
            session,
            source.bookSourceUrl,
            CheckSourceResult(
              CheckSourceStatus.uncheckable,
              task.error ?? '',
            ),
          );
        }
        _updateProgressAfterTask();
        return;
      }

      // 执行校验（含超时控制）
      await _checkSource(source, task);

      // 更新进度
      _updateProgressAfterTask();
    } catch (e) {
      task.status = CheckStatus.failed;
      task.error = e.toString();
      task.duration = DateTime.now().difference(task.startTime!).inMilliseconds;

      // 更新进度
      _updateProgressAfterTask();

      rethrow;
    }
  }

  /// 任务完成后更新进度
  void _updateProgressAfterTask() {
    final completedCount = _tasks
        .where(
          (t) =>
              t.status != CheckStatus.waiting &&
              t.status != CheckStatus.checking,
        )
        .length;
    _updateProgress(
      AppI18n.t('check_source_checking'),
      completedCount,
      _tasks.length,
    );
  }

  /// 校验单个书源（对应原项目 checkSource）
  ///
  /// [source] 书源对象
  /// [task] 校验任务
  Future<void> _checkSource(BookSource source, CheckTask task) async {
    try {
      // 超时控制（对应原项目 withTimeout）
      final timeoutDuration = Duration(milliseconds: CheckSource.timeout);
      await Future.delayed(
        Duration.zero,
      ).then((_) => _doCheckSource(source)).timeout(timeoutDuration);

      // 校验成功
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
      // 错误分类（对应原项目 onFailure）
      if (e is TimeoutException) {
        source.addGroup(AppI18n.t('check_source_timeout_invalid'));
      } else if (e.toString().contains('Script') ||
          e.toString().contains('js')) {
        source.addGroup(AppI18n.t('check_source_js_invalid'));
      } else if (e.toString().contains('网站') || e.toString().contains('网络')) {
        source.addGroup(AppI18n.t('check_source_website_invalid'));
      }

      source.addErrorComment(e.toString());
      final session = _sessionId;
      if (session != null) {
        Debug.updateFinalMessage(
          session,
          source.bookSourceUrl,
          AppI18n.tFormat('check_source_failed_arg', [e]),
        );
        Debug.recordCheckResult(
          session,
          source.bookSourceUrl,
          CheckSourceResult(CheckSourceStatus.failed, e.toString()),
        );
      }

      task.status = CheckStatus.failed;
      task.error = e.toString();
    } finally {
      // 更新响应时间（对应原项目 respondTime）
      final session = _sessionId;
      source.respondTime = session != null
          ? Debug.getRespondTimeInSession(
              session,
              source.bookSourceUrl,
              succeeded: task.status == CheckStatus.passed,
            )
          : Debug.getRespondTime(
              source.bookSourceUrl,
              succeeded: task.status == CheckStatus.passed,
            );
      task.duration = DateTime.now().difference(task.startTime!).inMilliseconds;

      // 保存书源（对应原项目 appDb.bookSourceDao.update）
      await appDb.bookSourceDao.updateBookSource(source);

      // 持久化检验状态（对应上游 BookSourceCheckState/checkDetail，
      // legava 无对应实体字段，改用 cache 表按书源 URL 存取）
      await saveCheckStatus(
        source.bookSourceUrl,
        passed: task.status == CheckStatus.passed,
        detail: task.error,
      );
    }
  }

  // ==================== 检验状态持久化（对应上游 showSourceCheckStatus）====================

  /// 最近一次检验状态（url -> 'passed' | 'failed'）
  static final Map<String, String> lastCheckStatus = {};

  static String _checkStatusCacheKey(String bookSourceUrl) =>
      'sourceCheckStatus_$bookSourceUrl';

  /// 读取单个书源的持久化检验状态（供书源管理页展示）
  ///
  /// 返回 'passed' / 'failed' / null（从未检验）；同时更新内存映射。
  static Future<String?> getCheckStatus(String bookSourceUrl) async {
    try {
      final cached = await appDb.cacheDao.get(
        _checkStatusCacheKey(bookSourceUrl),
      );
      final value = cached?.value.value;
      if (value == null || value.isEmpty) return null;
      final state = value.split('|').first;
      lastCheckStatus[bookSourceUrl] = state;
      return state;
    } catch (_) {
      return null;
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
  }) async {
    final resolvedState =
        state ?? (passed == true ? CheckStatus.passed.name : CheckStatus.failed.name);
    lastCheckStatus[bookSourceUrl] = resolvedState;
    try {
      await appDb.cacheDao.insert(
        cache: CachesCompanion.insert(
          key: _checkStatusCacheKey(bookSourceUrl),
          value: Value(
            detail == null || detail.isEmpty
                ? resolvedState
                : '$resolvedState|$detail',
          ),
          deadline: 0,
        ),
      );
    } catch (_) {
      // 状态持久化失败不影响校验流程
    }
  }

  /// 执行校验（对应原项目 doCheckSource）
  ///
  /// [source] 书源对象
  Future<void> _doCheckSource(BookSource source) async {
    // 开始校验
    final session = _sessionId;
    if (session != null) Debug.startChecking(session, source.bookSourceUrl);

    // 移除无效分组和错误注释
    source.removeInvalidGroups();
    source.removeErrorComment();

    // 校验搜索书籍（对应原项目 159-173行）
    if (CheckSource.checkSearch) {
      final searchWord = source.getCheckKeyword(CheckSource.keyword);
      if (source.searchUrl != null && source.searchUrl!.isNotEmpty) {
        source.removeGroup(AppI18n.t('check_source_search_rule_empty'));
        try {
          final searchBooks = await WebBook.searchBookAwait(source, searchWord);
          if (searchBooks.isEmpty) {
            source.addGroup(AppI18n.t('check_source_search_invalid'));
          } else {
            source.removeGroup(AppI18n.t('check_source_search_invalid'));
            await _checkBook(searchBooks.first.toBook(), source);
          }
        } catch (e) {
          source.addGroup(AppI18n.t('check_source_search_invalid'));
          rethrow;
        }
      } else {
        source.addGroup(AppI18n.t('check_source_search_rule_empty'));
      }
    }

    // 校验发现书籍（对应原项目 CheckSourceService.kt 175-191行）
    // 对应原项目: if (CheckSource.checkDiscovery && !source.exploreUrl.isNullOrBlank())
    if (CheckSource.checkDiscovery &&
        source.exploreUrl != null &&
        source.exploreUrl!.trim().isNotEmpty) {
      // 对应原项目: val url = source.exploreKinds().firstOrNull { !it.url.isNullOrBlank() }?.url
      final exploreKinds = await source.exploreKinds();

      // 查找第一个有 URL 的分类
      String? url;
      for (final kind in exploreKinds) {
        if (kind.url != null && kind.url!.trim().isNotEmpty) {
          url = kind.url;
          break;
        }
      }

      // 对应原项目: if (url.isNullOrBlank())
      if (url == null || url.trim().isEmpty) {
        source.addGroup(AppI18n.t('check_source_explore_rule_empty'));
      } else {
        source.removeGroup(AppI18n.t('check_source_explore_rule_empty'));
        try {
          final exploreBooks = await WebBook.exploreBookAwait(source, url);
          if (exploreBooks.isEmpty) {
            source.addGroup(AppI18n.t('check_source_explore_invalid'));
          } else {
            source.removeGroup(AppI18n.t('check_source_explore_invalid'));
            await _checkBook(
              exploreBooks.first.toBook(),
              source,
              isSearchBook: false,
            );
          }
        } catch (e) {
          source.addGroup(AppI18n.t('check_source_explore_invalid'));
          rethrow;
        }
      }
    }

    // 检查最终校验结果（对应原项目 192-196行）
    final finalCheckMessage = source.getInvalidGroupNames();
    if (finalCheckMessage.isNotEmpty) {
      throw Exception(finalCheckMessage);
    }
  }

  /// 校验书源的详情目录正文（对应原项目 checkBook）
  ///
  /// [book] 书籍对象
  /// [source] 书源对象
  /// [isSearchBook] 是否是搜索得到的书籍
  Future<void> _checkBook(
    Book book,
    BookSource source, {
    bool isSearchBook = true,
  }) async {
    try {
      // 校验详情（对应原项目 203-209行）
      if (!CheckSource.checkInfo) {
        return;
      }

      if (book.tocUrl.isEmpty) {
        await WebBook.getBookInfoAwait(source, book);
      }

      // 校验目录（对应原项目 210-218行）
      if (!CheckSource.checkCategory ||
          source.bookSourceType == BookSourceType.file) {
        return;
      }

      final toc = await WebBook.getChapterListAwait(source, book);

      // 过滤卷章节并取前2个
      final filteredToc = toc
          .where(
            (chapter) =>
                !(chapter.isVolume && chapter.url.startsWith(chapter.title)),
          )
          .take(2)
          .toList();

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
      // 错误分类（对应原项目 230-241行: when (it) { is ContentEmptyException -> ...; is TocEmptyException -> ...; else -> throw it }）
      final bookType = isSearchBook
          ? AppI18n.t('check_source_search_label')
          : AppI18n.t('check_source_explore_label');
      if (e is ContentEmptyException) {
        source.addGroup(
          AppI18n.tFormat('check_source_content_invalid_arg', [bookType]),
        );
      } else if (e is TocEmptyException) {
        source.addGroup(
          AppI18n.tFormat('check_source_toc_invalid_arg', [bookType]),
        );
      } else {
        rethrow;
      }
    }

    // 成功则移除错误分组
    final bookType = isSearchBook
        ? AppI18n.t('check_source_search_label')
        : AppI18n.t('check_source_explore_label');
    source.removeGroup(
      AppI18n.tFormat('check_source_toc_invalid_arg', [bookType]),
    );
    source.removeGroup(
      AppI18n.tFormat('check_source_content_invalid_arg', [bookType]),
    );
  }

  /// 清除结果
  void clearResults() {
    _tasks.clear();
    _currentIndex = 0;
  }

  /// 获取统计信息
  Map<String, int> getStatistics() {
    int passed = 0;
    int failed = 0;
    int waiting = 0;
    int checking = 0;
    int skipped = 0;
    int uncheckable = 0;

    for (final task in _tasks) {
      switch (task.status) {
        case CheckStatus.passed:
          passed++;
          break;
        case CheckStatus.failed:
          failed++;
          break;
        case CheckStatus.waiting:
          waiting++;
          break;
        case CheckStatus.checking:
          checking++;
          break;
        case CheckStatus.skipped:
          skipped++;
          break;
        case CheckStatus.uncheckable:
          uncheckable++;
          break;
      }
    }

    return {
      'passed': passed,
      'failed': failed,
      'waiting': waiting,
      'checking': checking,
      'skipped': skipped,
      'uncheckable': uncheckable,
    };
  }

  /// 获取校验结果摘要（对应原项目 notificationMsg）
  String getSummary() {
    final stats = getStatistics();
    final total = _tasks.length;
    final completed = stats['passed']! + stats['failed']! + stats['skipped']!;

    if (total == 0) {
      return AppI18n.t('check_source_not_started');
    }

    if (_isRunning) {
      return AppI18n.tFormat('check_source_checking_progress_arg', [
        completed,
        total,
        stats['passed'],
        stats['failed'],
      ]);
    }

    return AppI18n.tFormat('check_source_complete_summary_arg', [
      stats['passed'],
      stats['failed'],
      stats['skipped'],
    ]);
  }

  /// 获取失败的书源列表
  List<BookSourcePart> getFailedSources() {
    return _tasks
        .where((task) => task.status == CheckStatus.failed)
        .map((task) => task.source)
        .toList();
  }

  /// 获取通过的书源列表
  List<BookSourcePart> getPassedSources() {
    return _tasks
        .where((task) => task.status == CheckStatus.passed)
        .map((task) => task.source)
        .toList();
  }

  /// 释放资源
  void dispose() {
    stop();
    _tasks.clear();
  }
}

/// 全局书源校验服务实例
final checkSourceService = CheckSourceService();
