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
    final checkedAt = await CheckSourceService.getCheckStatusAt(bookSourceUrl);
    final detail = await CheckSourceService.getCheckDetail(bookSourceUrl);
    final revision = await CheckSourceService.getCheckRevision(bookSourceUrl);
    final sourceRevision = await CheckSourceService.getCheckSourceRevision(
      bookSourceUrl,
    );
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
    final states = <Map<String, dynamic>>[];
    for (final source in sources) {
      final status = await CheckSourceService.getCheckStatus(
        source.bookSourceUrl,
      );
      if (status == null || status.isEmpty) continue;
      states.add(
        await _buildStateMap(source.bookSourceUrl, status, source.respondTime),
      );
    }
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
    // 两者来自不同快照。
    final snapshot = await appDb.runInTransaction(() async {
      final sourceList = urls == null
          ? await appDb.bookSourceDao.all
          : await appDb.bookSourceDao.getBookSources(urls.toSet().toList());
      final statusMap = await CheckSourceService.getCheckStatuses(
        sourceList.map((s) => s.bookSourceUrl).toList(),
      );
      return (sources: sourceList, statuses: statusMap);
    });
    final sourceList = snapshot.sources;
    final statusMap = snapshot.statuses;
    final states = <Map<String, dynamic>>[];
    for (final source in sourceList) {
      final status = statusMap[source.bookSourceUrl];
      if (status == null || status.isEmpty) continue;
      states.add(
        await _buildStateMap(source.bookSourceUrl, status, source.respondTime),
      );
    }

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

    // 去重后取库里最新的书源实体（上游同样按 url 去重并比对是否已保存）
    final submitted = <String, BookSource>{};
    for (final item in rawSources) {
      if (item is! Map) continue;
      final source = BookSource.fromJson(Map<String, dynamic>.from(item));
      submitted[source.bookSourceUrl] = source;
    }
    if (submitted.isEmpty) return returnData.setErrorMsg('请选择需要检验的书源');

    // 两次批量查询代替逐个 2N 次（书源多时这一步本身就要几秒）
    final urls = submitted.keys.toList();
    final currentSources = {
      for (final source in await appDb.bookSourceDao.getBookSources(urls))
        source.bookSourceUrl: source,
    };
    final partMap = {
      for (final p in await appDb.bookSourceDao.getBookSourceParts(urls))
        p.bookSourceUrl: p,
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
