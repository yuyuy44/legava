/// JS 单文件书源保存链路 - 对应原项目 model/jsSource/JsSourceUpsert.kt
///
/// 职责：
/// - 载荷校验（空/超 1MB）
/// - 提取配置（[JsSourceConfig.extract]）并处理打开中的书源
/// - 目标冲突检测（改名场景）
/// - 保留用户状态（启用/发现/排序/权重/响应时间/分组）
/// - 变更时打 lastUpdateTime 时间戳并写库
library;

import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../shared_js_scope.dart';
import 'js_source_config.dart';

/// JS 单文件书源保存
class JsSourceUpsert {
  /// 源码大小上限（对应原项目 MAX_SOURCE_BYTES）
  static const int maxSourceBytes = JsSourceConfig.maxSourceBytes;

  /// 串行化保存（对应原项目 saveMutex）：避免并发保存互相覆盖
  static bool _saving = false;

  /// 校验源码载荷（对应原项目 validatePayload）
  static PayloadIssue? validatePayload(String? text) =>
      JsSourceConfig.validatePayload(text);

  /// 保存 JS 书源（对应原项目 save）
  ///
  /// [text] 整段 JS 源码；[openedSourceUrl] 打开中的书源 URL（编辑场景）。
  /// 返回保存后的书源（无变更时返回已存在的旧书源）。
  static Future<BookSource> save(
    String text, {
    String? openedSourceUrl,
  }) async {
    while (_saving) {
      // 等待上一次保存完成（对应原项目 Mutex）
      await Future.delayed(const Duration(milliseconds: 16));
    }
    _saving = true;
    try {
      return await _saveInternal(text, openedSourceUrl);
    } finally {
      _saving = false;
    }
  }

  static Future<BookSource> _saveInternal(
    String text,
    String? openedSourceUrl,
  ) async {
    final issue = validatePayload(text);
    if (issue == PayloadIssue.empty) {
      throw ArgumentError('源码不能为空');
    }
    if (issue == PayloadIssue.tooLarge) {
      throw ArgumentError('源码超过大小上限（1MB）');
    }

    // 1. 提取配置（JS 执行 + 校验）
    final source = JsSourceConfig.extract(text);

    // 2. 打开中的书源必须仍存在
    final oldUrl = openedSourceUrl?.trim();
    final openedSource = (oldUrl == null || oldUrl.isEmpty)
        ? null
        : await appDb.bookSourceDao.getBookSource(oldUrl);
    if (oldUrl != null && oldUrl.isNotEmpty && openedSource == null) {
      throw ArgumentError('原书源已不存在，请重新打开后保存');
    }

    // 3. 目标冲突：改名且目标已存在
    final targetSource = await appDb.bookSourceDao.getBookSource(
      source.bookSourceUrl,
    );
    if (hasTargetConflict(openedSource, targetSource, source.bookSourceUrl)) {
      throw ArgumentError('目标书源URL已存在，请先删除目标书源');
    }

    // 4. 保留用户状态 + 变更检测
    final old = openedSource ?? targetSource;
    final changed = prepareForSave(source, old);
    if (!changed && old != null) {
      return old;
    }

    // 5. 旧书源处理：URL 变更先删旧行，再 upsert 新行
    if (old != null && old.bookSourceUrl != source.bookSourceUrl) {
      await appDb.bookSourceDao.deleteByUrl(key: old.bookSourceUrl);
    }

    // 对齐上游 JsSourceUpsert.kt:71-73：jsLib 改动后必须清掉共享作用域，
    // 否则旧 jsLib 的编译结果/全局状态继续生效，调试时极难定位。
    if (old != null && (old.jsLib ?? '') != (source.jsLib ?? '')) {
      await SharedJsScope.remove(old.jsLib);
    }
    await appDb.bookSourceDao.insertBookSource(bookSource: source);
    return source;
  }

  /// 目标冲突检测（对应原项目 hasTargetConflict）
  static bool hasTargetConflict(
    BookSource? openedSource,
    BookSource? targetSource,
    String targetUrl,
  ) {
    return openedSource != null &&
        openedSource.bookSourceUrl != targetUrl &&
        targetSource != null;
  }

  /// 保存前处理：保留用户状态、打时间戳（对应原项目 prepareForSave）
  ///
  /// 返回是否有实质变更（无变更时调用方应跳过写库）。
  static bool prepareForSave(
    BookSource source,
    BookSource? old, {
    int? stamp,
  }) {
    preserveUserState(source, old);
    final changed = old == null || !old.equal(source);
    if (changed) {
      source.lastUpdateTime = stamp ?? DateTime.now().millisecondsSinceEpoch;
    } else {
      source.lastUpdateTime = old.lastUpdateTime;
      source.mainJs = old.mainJs;
    }
    return changed;
  }

  /// 保留用户状态（对应原项目 preserveUserState）
  static void preserveUserState(BookSource source, BookSource? old) {
    if (old == null) return;
    source.enabled = old.enabled;
    source.enabledExplore = old.enabledExplore;
    source.customOrder = old.customOrder;
    source.weight = old.weight;
    source.respondTime = old.respondTime;
    if ((source.bookSourceGroup ?? '').trim().isEmpty) {
      source.bookSourceGroup = old.bookSourceGroup;
    }
  }
}
