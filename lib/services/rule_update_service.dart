/// 规则订阅自动更新（对应上游 `RuleUpdate.kt` + `MainViewModel.ruleSubsUp()`）
///
/// 上游在 MainActivity 启动 1000ms 后遍历 ruleSubDao.all，
/// 对 autoUpdate 的订阅调用 RuleUpdate.cacheSource()：
/// - 未到 updateInterval 则跳过；
/// - 下载订阅 URL 的 JSON 数组（书源/订阅源/替换规则）；
/// - 对比 lastUpdateTime，有更新时：silentUpdate 直接入库，否则打开导入界面。
library;

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../constants/app_log.dart';
import '../constants/event_bus.dart';
import '../data/app_database.dart' show AppDb;
import '../data/entities/book_source.dart';
import '../data/entities/replace_rule.dart';
import '../data/entities/rss_source.dart';
import '../data/entities/rule_sub.dart';
import '../helpers/http/http_helper.dart' show HttpHelper;
import '../helpers/config/replace_preview_config.dart';

/// 订阅更新结果
enum RuleUpdateResult {
  /// 未到检查间隔
  skipped,

  /// 已是最新
  upToDate,

  /// 有更新（非静默，等待 UI 打开导入）
  hasUpdate,

  /// 有更新且已静默入库
  silentUpdated,

  /// 检查失败
  failed,
}

/// 规则订阅自动更新服务
class RuleUpdateService {
  RuleUpdateService._();

  /// 供测试注入的 HTTP 正文获取器；为空时用真实 HTTP
  static Future<String> Function(String url)? fetchBodyForTest;

  /// 供测试注入的导入界面打开回调；为空时发 EventBus
  static void Function(int type, String url)? openImportForTest;

  /// 启动时批量检查（对应 MainViewModel.ruleSubsUp）
  static Future<void> ruleSubsUp(AppDb db) async {
    final subs = await db.ruleSubDao.all;
    for (final sub in subs) {
      if (!sub.autoUpdate) continue;
      await cacheSource(db, sub);
    }
  }

  /// 检查并缓存单个订阅（对应 RuleUpdate.cacheSource）
  static Future<RuleUpdateResult> cacheSource(AppDb db, RuleSub ruleSub) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    // 对应上游 `update + updateInterval * 3600 * 1000 > now`
    if (ruleSub.update + ruleSub.updateInterval * 3600 * 1000 > now) {
      return RuleUpdateResult.skipped;
    }

    // 先更新时间，避免检查失败时反复请求（对应上游 Line 35-36）
    await db.ruleSubDao.updateRuleSub(
      ruleSubList: [ruleSub.copyWith(update: now)],
    );

    try {
      var url = ruleSub.url;
      final requestWithoutUA = url.endsWith('#requestWithoutUA');
      if (requestWithoutUA) {
        url = url.substring(0, url.length - '#requestWithoutUA'.length);
      }

      final body = fetchBodyForTest != null
          ? await fetchBodyForTest!(url)
          : await _fetchBody(url, requestWithoutUA);
      final decoded = jsonDecode(body);
      if (decoded is! List) return RuleUpdateResult.failed;

      switch (ruleSub.type) {
        case 0: // 书源
          return await _handleBookSources(db, ruleSub, decoded);
        case 1: // 订阅源
          return await _handleRssSources(db, ruleSub, decoded);
        case 2: // 替换规则
          return await _handleReplaceRules(db, ruleSub, decoded);
        default:
          return RuleUpdateResult.failed;
      }
    } catch (e) {
      AppLog().put('规则订阅更新失败: ${ruleSub.name}\n$e', error: e);
      return RuleUpdateResult.failed;
    }
  }

  static Future<String> _fetchBody(String url, bool withoutUA) async {
    final dio = HttpHelper().dio;
    final response = await dio.get<String>(
      url,
      options: Options(
        headers: withoutUA ? {'User-Agent': 'null'} : null,
        responseType: ResponseType.plain,
      ),
    );
    return response.data ?? '';
  }

  static Future<RuleUpdateResult> _handleBookSources(
    AppDb db,
    RuleSub sub,
    List<dynamic> decoded,
  ) async {
    final sources = decoded
        .whereType<Map<String, dynamic>>()
        .map(BookSource.fromJson)
        .toList();
    if (sources.isEmpty) return RuleUpdateResult.failed;

    final valid = sources
        .where((source) => source.bookSourceUrl.isNotEmpty)
        .toList();
    final locals = {
      for (final local in await db.bookSourceDao.getBookSources(
        valid.map((source) => source.bookSourceUrl).toList(),
      ))
        local.bookSourceUrl: local,
    };
    final updated = <BookSource>[];
    for (final source in valid) {
      final local = locals[source.bookSourceUrl];
      if (local != null && local.lastUpdateTime >= source.lastUpdateTime) {
        continue;
      }
      if (local != null) source.bookSourceGroup = local.bookSourceGroup;
      updated.add(source);
    }
    final found = updated.isNotEmpty;
    if (sub.silentUpdate && found) {
      await db.bookSourceDao.insertBookSource(bookSourcesList: updated);
    }
    if (!found) return RuleUpdateResult.upToDate;
    if (sub.silentUpdate) return RuleUpdateResult.silentUpdated;
    _openImport(sub);
    return RuleUpdateResult.hasUpdate;
  }

  static Future<RuleUpdateResult> _handleRssSources(
    AppDb db,
    RuleSub sub,
    List<dynamic> decoded,
  ) async {
    final sources = decoded
        .whereType<Map<String, dynamic>>()
        .map(RssSource.fromJson)
        .toList();
    final valid = sources
        .where((source) => source.sourceUrl.isNotEmpty)
        .toList();
    final locals = {
      for (final local in await db.rssSourceDao.getRssSources(
        valid.map((source) => source.sourceUrl).toList(),
      ))
        local.sourceUrl: local,
    };
    final updated = <RssSource>[];
    for (final source in valid) {
      final local = locals[source.sourceUrl];
      if (local != null && local.lastUpdateTime >= source.lastUpdateTime) {
        continue;
      }
      if (local != null) source.sourceGroup = local.sourceGroup;
      updated.add(source);
    }
    final found = updated.isNotEmpty;
    if (sub.silentUpdate && found) {
      await db.rssSourceDao.insertRssSource(rssSourcesList: updated);
    }
    if (!found) return RuleUpdateResult.upToDate;
    if (sub.silentUpdate) return RuleUpdateResult.silentUpdated;
    _openImport(sub);
    return RuleUpdateResult.hasUpdate;
  }

  static Future<RuleUpdateResult> _handleReplaceRules(
    AppDb db,
    RuleSub sub,
    List<dynamic> decoded,
  ) async {
    final rules = decoded
        .whereType<Map<String, dynamic>>()
        .map(ReplaceRule.fromJson)
        .toList();
    final locals = {
      for (final local in await db.replaceRuleDao.findByIds(
        rules.map((rule) => rule.id).toList(),
      ))
        local.id: local,
    };
    final updated = <ReplaceRule>[];
    for (final rule in rules) {
      final local = locals[rule.id];
      final contentChanged =
          local == null ||
          local.pattern != rule.pattern ||
          local.replacement != rule.replacement;
      final previewChanged =
          rule.previewText != null &&
          rule.previewText != await ReplacePreviewConfig.sample(rule.id);
      if (!contentChanged && !previewChanged) continue;
      updated.add(rule);
    }
    final found = updated.isNotEmpty;
    if (sub.silentUpdate && found) {
      await db.replaceRuleDao.insertReplaceRule(replaceRulesList: updated);
      await ReplacePreviewConfig.saveImportedSamples(
        updated,
        updated.map((rule) => rule.id).toList(),
      );
    }
    if (!found) return RuleUpdateResult.upToDate;
    if (sub.silentUpdate) return RuleUpdateResult.silentUpdated;
    _openImport(sub);
    return RuleUpdateResult.hasUpdate;
  }

  static void _openImport(RuleSub sub) {
    final handler = openImportForTest;
    if (handler != null) {
      handler(sub.type, sub.url);
      return;
    }
    postEvent(EventBus.ruleSubImport, {'type': sub.type, 'url': sub.url});
  }
}
