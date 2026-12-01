/// 书源校验控制器（对应上游 `api/controller/BookSourceCheckController.kt`）
///
/// 提供书源校验相关的 API：
/// - `states`：各书源最近一次校验状态 + 当前会话 token
/// - `sources`：取书源（可指定 urls）与其校验状态
/// - `start`：开始校验（可选 keyword），返回 sessionToken
/// - `stop`：按 sessionToken 停止校验
///
/// 与上游的差异（已在各方法注释中标明）：
/// - 上游 `BookSourcePart.sourceRevision` 用 `lastUpdateTime` 代替
///   （本端 BookSourcePart 没有 revision 字段）；
/// - 上游把校验状态存在 `book_source_check_states` 表，本端沿用
///   `CheckSourceService` 的 cache 存储（`getCheckStatus`）；
/// - 上游通过 Android Intent 拉起前台 Service，本端直接调用
///   `CheckSourceService().start()`。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../../data/entities/book_source_part.dart';
import '../../models/check_source.dart';
import '../../models/debug.dart';
import '../../services/check_source_service.dart';
import '../return_data.dart';

class BookSourceCheckController {
  BookSourceCheckController._();

  /// 进程级 token 前缀（对应上游 `processToken = UUID.randomUUID()`）
  ///
  /// 作用：区分「本进程的会话」与「重启前旧会话」，避免外部工具拿旧 token
  /// 去停掉新会话。
  static final String _processToken = _randomToken();

  static String _randomToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  /// 单次 `IN (...)` 查询的书源数量（对应上游
  /// `BOOK_SOURCE_QUERY_CHUNK_SIZE = 900`）。
  ///
  /// 留出 SQLite 变量上限（通常 999）的余量；超大批次按 chunk 拼接结果。
  static const int bookSourceQueryChunkSize = 900;

  /// Zone key：把事务内批量读到的状态快照传给 [_buildStateMap]。
  ///
  /// [states]/[sources] 都是 static 方法，用 Zone 传值可避免并发请求互相覆盖。
  static const Object _stateSnapshotZoneKey = #bookSourceCheckStateSnapshots;

  /// 把列表按固定大小切片（上游 `chunked`）。
  static List<List<T>> _chunks<T>(List<T> values, int size) {
    if (size < 1) throw ArgumentError.value(size, 'size');
    final chunks = <List<T>>[];
    for (var i = 0; i < values.length; i += size) {
      chunks.add(
        values.sublist(i, i + size > values.length ? values.length : i + size),
      );
    }
    return chunks;
  }

  /// 分片读取完整书源（对齐上游 `urls.distinct().chunked(900).flatMap`）。
  static Future<List<BookSource>> _getBookSourcesChunked(
    Iterable<String> urls,
  ) async {
    final unique = urls.toSet().toList(growable: false);
    final result = <BookSource>[];
    for (final chunk in _chunks(unique, bookSourceQueryChunkSize)) {
      result.addAll(await appDb.bookSourceDao.getBookSources(chunk));
    }
    return result;
  }

  /// 分片读取书源摘要，避免 start 提交超 900 个 URL 时触发 SQLite 变量上限。
  static Future<List<BookSourcePart>> _getBookSourcePartsChunked(
    Iterable<String> urls,
  ) async {
    final unique = urls.toSet().toList(growable: false);
    final result = <BookSourcePart>[];
    for (final chunk in _chunks(unique, bookSourceQueryChunkSize)) {
      result.addAll(await appDb.bookSourceDao.getBookSourceParts(chunk));
    }
    return result;
  }

  /// 本端 cache 的校验状态键（与 CheckSourceService 的私有键同名同值）。
  static String _statusCacheKey(String url) => 'sourceCheckStatus_$url';
  static String _statusAtCacheKey(String url) => 'sourceCheckStatusAt_$url';
  static String _revisionCacheKey(String url) => 'sourceCheckRev_$url';

  /// 在同一个事务里批量读取状态详情。
  ///
  /// 上游 states/sources 直接读 `book_source_check_states` 表；本端读取主存储
  /// 仍是 cache 表（CheckSourceService 同时镜像写状态表），这里把状态、时间、
  /// 内容指纹一次批量取出，避免 `_buildStateMap` 逐源再发 4 次查询。
  ///
  /// cache 的 status 值是 `STATE` 或 `STATE|detail`，revision 单独存 key；
  /// revision 与当前规则指纹不一致时视为过期状态，与
  /// `CheckSourceService.getCheckStatuses` 的判定保持一致。
  static Future<Map<String, _CheckStateSnapshot>> _loadStateSnapshots(
    List<BookSource> sources,
  ) async {
    final result = <String, _CheckStateSnapshot>{};
    // 每个 URL 读 3 个 key，900/3=300，保证 `getValues` 的 IN 变量不超限。
    const urlsPerQuery = bookSourceQueryChunkSize ~/ 3;
    for (final chunk in _chunks(sources, urlsPerQuery)) {
      final keys = <String>[
        for (final source in chunk) ...[
          _statusCacheKey(source.bookSourceUrl),
          _statusAtCacheKey(source.bookSourceUrl),
          _revisionCacheKey(source.bookSourceUrl),
        ],
      ];
      final values = await appDb.cacheDao.getValues(keys);
      for (final source in chunk) {
        final url = source.bookSourceUrl;
        final raw = values[_statusCacheKey(url)];
        if (raw == null || raw.isEmpty) continue;
        final revision = values[_revisionCacheKey(url)];
        final currentRevision = CheckSourceService.checkContentOf(source);
        if (revision != null &&
            revision.isNotEmpty &&
            revision != currentRevision) {
          CheckSourceService.lastCheckStatus.remove(url);
          continue;
        }
        final idx = raw.indexOf('|');
        final detail = idx < 0 || idx == raw.length - 1
            ? null
            : raw.substring(idx + 1).trim();
        result[url] = _CheckStateSnapshot(
          status: raw.substring(0, idx < 0 ? raw.length : idx),
          checkedAt: int.tryParse(values[_statusAtCacheKey(url)] ?? ''),
          detail: detail,
          revision: revision,
          sourceRevision: revision,
        );
      }
    }
    return result;
  }

  /// 当前会话 token（无进行中的校验时返回 null）
  static String? sessionToken() {
    final session = Debug.currentCheckSession();
    return session == null ? null : '$_processToken:$session';
  }

  /// 构造单条校验状态（对应上游 `BookSourceCheckState` 的完整字段）
  ///
  /// 上游 states()/sources() 返回整个状态对象（含 revision / sourceRevision /
  /// checkedAt / detail）。本端用 CheckSourceService 的 cache 模拟，
  /// 这里把等价字段补齐，避免 Web 管理端拿不到失败详情与时间。
  static Future<Map<String, dynamic>> _buildStateMap(
    String bookSourceUrl,
    String status,
    int respondTime,
  ) async {
    // 由 states()/sources() 在事务内预取；直接调用时回退到逐条读取。
    final snapshots = Zone.current[_stateSnapshotZoneKey]
        as Map<String, _CheckStateSnapshot>?;
    final cached = snapshots?[bookSourceUrl];
    final checkedAt = cached != null
        ? cached.checkedAt
        : await CheckSourceService.getCheckStatusAt(bookSourceUrl);
    final detail = cached != null
        ? cached.detail
        : await CheckSourceService.getCheckDetail(bookSourceUrl);
    final revision = cached != null
        ? cached.revision
        : await CheckSourceService.getCheckRevision(bookSourceUrl);
    final sourceRevision = cached != null
        ? cached.sourceRevision
        : await CheckSourceService.getCheckSourceRevision(bookSourceUrl);
    return {
      'bookSourceUrl': bookSourceUrl,
      'status': status.toUpperCase(),
      'respondTime': respondTime,
      'checkedAt': checkedAt ?? 0,
      'detail': detail ?? '',
      // 上游 BookSourceCheckState 的完整字段；本端 revision 与 sourceRevision
      // 分别对应校验批次快照与规则内容指纹。
      'revision': revision ?? '',
      'sourceRevision': sourceRevision ?? '',
    };
  }

  /// 校验状态 + 会话 token（对应上游 `states()`）
  static Future<ReturnData> states() async {
    final sources = await appDb.bookSourceDao.all;
    // 上游 states() 直接 `allCheckStates()`；本端在同一事务内批量取快照。
    final snapshots = await appDb.runInTransaction(
      () => _loadStateSnapshots(sources),
    );
    final states = await runZoned(
      () async {
        final result = <Map<String, dynamic>>[];
        for (final source in sources) {
          final cached = snapshots[source.bookSourceUrl];
          final status = cached?.status ??
              await CheckSourceService.getCheckStatus(source.bookSourceUrl);
          if (status == null || status.isEmpty) continue;
          result.add(
            await _buildStateMap(source.bookSourceUrl, status, source.respondTime),
          );
        }
        return result;
      },
      zoneValues: {_stateSnapshotZoneKey: snapshots},
    );
    return ReturnData().setData({
      'states': states,
      'sessionToken': sessionToken(),
    });
  }

  /// 取书源与其校验状态（对应上游 `sources(parameters)`）
  ///
  /// [parameters] 里的 `urls` 是 JSON 字符串数组；不传则返回全部书源。
  static Future<ReturnData> sources(
    Map<String, List<String>> parameters,
  ) async {
    final returnData = ReturnData();
    final rawUrls = parameters['urls']?.firstOrNull;
    List<String>? urls;
    if (rawUrls != null) {
      try {
        final decoded = jsonDecode(rawUrls);
        if (decoded is List) {
          urls = decoded.map((e) => e.toString()).toList();
        } else {
          return returnData.setErrorMsg('书源地址参数无效');
        }
      } catch (_) {
        return returnData.setErrorMsg('书源地址参数无效');
      }
    }

    // 上游 sources() 在同一事务中读取 sources 与 states，避免并发编辑时
    // 两者来自不同快照；urls 去重后按 900 分片，避免 SQLite 变量上限。
    final snapshot = await appDb.runInTransaction(() async {
      final sourceList = urls == null
          ? await appDb.bookSourceDao.all
          : await _getBookSourcesChunked(urls);
      final stateSnapshots = await _loadStateSnapshots(sourceList);
      return (sources: sourceList, states: stateSnapshots);
    });
    final sourceList = snapshot.sources;
    final stateSnapshots = snapshot.states;
    final states = await runZoned(
      () async {
        final result = <Map<String, dynamic>>[];
        for (final source in sourceList) {
          final cached = stateSnapshots[source.bookSourceUrl];
          final status = cached?.status ??
              await CheckSourceService.getCheckStatus(source.bookSourceUrl);
          if (status == null || status.isEmpty) continue;
          result.add(
            await _buildStateMap(source.bookSourceUrl, status, source.respondTime),
          );
        }
        return result;
      },
      zoneValues: {_stateSnapshotZoneKey: stateSnapshots},
    );

    return returnData.setData({'sources': sourceList, 'states': states});
  }

  /// 开始校验（对应上游 `start(postData)`）
  ///
  /// postData: `{"sources": [BookSource...], "keyword": "我的"}`
  static Future<ReturnData> start(String? postData) async {
    final returnData = ReturnData();
    if (postData == null || postData.trim().isEmpty) {
      return returnData.setErrorMsg('检验参数无效');
    }

    final Map<String, dynamic> request;
    try {
      final decoded = jsonDecode(postData);
      if (decoded is! Map<String, dynamic>) {
        return returnData.setErrorMsg('检验参数无效');
      }
      request = decoded;
    } catch (_) {
      return returnData.setErrorMsg('检验参数无效');
    }

    final rawSources = request['sources'];
    if (rawSources is! List || rawSources.isEmpty) {
      return returnData.setErrorMsg('请选择需要检验的书源');
    }

    // 对齐上游 `distinctBy { it.bookSourceUrl }`：重复 URL 保留**第一个**
    //（此前用 map 覆盖会保留最后一个，导致用户先选中的改动被静默丢弃）。
    final submitted = <String, BookSource>{};
    for (final item in rawSources) {
      if (item is! Map) continue;
      final source = BookSource.fromJson(Map<String, dynamic>.from(item));
      submitted.putIfAbsent(source.bookSourceUrl, () => source);
    }
    if (submitted.isEmpty) return returnData.setErrorMsg('请选择需要检验的书源');

    // 两次批量查询代替逐个 2N 次（书源多时这一步本身就要几秒）；
    // 同样按 900 分片，避免书源数量超过 SQLite 变量上限。
    final urls = submitted.keys.toList();
    final currentSources = {
      for (final source in await _getBookSourcesChunked(urls))
        source.bookSourceUrl: source,
    };
    final partMap = {
      for (final p in await _getBookSourcePartsChunked(urls)) p.bookSourceUrl: p,
    };

    final parts = <BookSourcePart>[];
    var changed = false;
    for (final url in urls) {
      final part = partMap[url];
      final current = currentSources[url];
      final submittedSource = submitted[url];
      if (current == null ||
          part == null ||
          submittedSource == null ||
          CheckSourceService.checkContentOf(current) !=
              CheckSourceService.checkContentOf(submittedSource)) {
        changed = true;
      } else {
        parts.add(part);
      }
    }
    if (changed) {
      return returnData.setErrorMsg('书源尚未保存或设备版本已变更，请先保存或重新拉取');
    }

    final session = Debug.tryStartCheckSession();
    if (session == null) {
      return returnData.setErrorMsg('书源调试通道占用中，请稍后重试');
    }

    final keyword = request['keyword']?.toString().trim();
    if (keyword != null && keyword.isNotEmpty) {
      CheckSource.keyword = keyword;
    }

    final started = CheckSourceService().start(parts, sessionId: session);
    if (!started) {
      // start 失败不能泄漏会话，否则后续所有校验/调试都报通道占用。
      Debug.finishChecking(session);
      return returnData.setErrorMsg('书源调试通道占用中，请稍后重试');
    }

    return returnData.setData({
      'sessionToken': '$_processToken:$session',
      // 上游 start() 返回本次待校验书源的内容指纹（sourceRevision），
      // 用于识别校验结果对应哪一版规则；此前错用 lastUpdateTime 时间戳。
      'sourceRevisions': {
        for (final part in parts)
          part.bookSourceUrl: CheckSourceService.checkContentOf(
            currentSources[part.bookSourceUrl]!,
          ),
      },
    });
  }

  /// 停止校验（对应上游 `stop(postData)`）
  ///
  /// postData: `{"sessionToken": "<token>"}`
  static Future<ReturnData> stop(String? postData) async {
    final returnData = ReturnData();
    String? token;
    if (postData != null && postData.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(postData);
        if (decoded is Map) token = decoded['sessionToken']?.toString();
      } catch (_) {
        // 参数解析失败按 token 不匹配处理
      }
    }

    final current = sessionToken();
    if (current == null || token != current) {
      return returnData.setErrorMsg('检验会话已结束或已更换');
    }

    CheckSourceService().stop();
    return returnData.setData('');
  }
}

/// 事务内批量读取到的一条校验状态（对应上游 `BookSourceCheckState`）。
class _CheckStateSnapshot {
  const _CheckStateSnapshot({
    required this.status,
    this.checkedAt,
    this.detail,
    this.revision,
    this.sourceRevision,
  });

  final String status;
  final int? checkedAt;
  final String? detail;
  final String? revision;
  final String? sourceRevision;
}
