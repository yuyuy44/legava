/// 定时任务辅助 - 对应原项目 model/AutoTask.kt
///
/// 职责：任务书源构建、书籍更新任务生成/查找、增删改查（含调度刷新）、
/// 导出 JSON（剥离运行态字段）。
library;

import 'dart:convert';

import '../../data/app_database.dart';
import '../../data/entities/auto_task_rule.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_source.dart';
import '../../services/auto_task_scheduler.dart';
import '../../utils/md5_utils.dart';

/// 定时任务辅助
class AutoTask {
  const AutoTask._();

  /// 任务书源 URL 前缀（对应上游 SOURCE_KEY）
  static const String sourceKey = 'auto_task';

  /// 默认 Cron（对应上游 DEFAULT_CRON）
  static const String defaultCron = '*/30 * * * *';

  /// 书籍更新任务生成标记（对应上游 BOOK_UPDATE_GENERATOR）
  static const String bookUpdateGenerator = 'bookUpdate';

  /// 规范化脚本（对应上游 normalizeScript）
  static String normalizeScript(String script) {
    final trimmed = script.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('@js:')) return trimmed.substring(4).trim();
    if (lower.startsWith('<js>') && lower.endsWith('</js>')) {
      return trimmed.substring(4, trimmed.length - 5).trim();
    }
    return trimmed;
  }

  /// 书籍更新任务 ID（对应上游 bookUpdateTaskId）
  static String bookUpdateTaskId(String bookUrl) =>
      'book_update:${MD5Utils.md5Encode16(bookUrl)}';

  /// 生成单书目录更新任务（对应上游 buildBookUpdateTask）
  static AutoTaskRule buildBookUpdateTask(Book book, String name) {
    final action = <String, Object?>{
      'type': 'refreshToc',
      'bookUrl': book.bookUrl,
      'bookName': book.name,
      'bookAuthor': book.author,
      'generatedBy': bookUpdateGenerator,
      'respectCanUpdate': true,
      'notify': {'enable': true, 'minCount': 1},
      'cache': {'enable': false},
    };
    return AutoTaskRule(
      id: bookUpdateTaskId(book.bookUrl),
      name: name,
      cron: defaultCron,
      script: '(${jsonEncode(action)})',
    );
  }

  /// 查找书籍对应的更新任务（对应上游 findBookUpdateTask）
  ///
  /// 先按 ID 精确匹配；未命中时按 generatedBy + 书名作者找唯一匹配
  /// （覆盖书源更换导致 bookUrl 变化的场景）。
  static AutoTaskRule? findBookUpdateTask(
    List<AutoTaskRule> tasks,
    Book book,
  ) {
    final id = bookUpdateTaskId(book.bookUrl);
    for (final task in tasks) {
      if (task.id == id) return task;
    }
    final identity = '${book.name}|${book.author}';
    final same = tasks.where((t) => _generatedBookIdentity(t) == identity);
    return same.length == 1 ? same.first : null;
  }

  static String? _generatedBookIdentity(AutoTaskRule task) {
    if (!task.id.startsWith('book_update:')) return null;
    final script = normalizeScript(task.script);
    if (!script.startsWith('(') || !script.endsWith(')')) return null;
    try {
      final decoded = jsonDecode(script.substring(1, script.length - 1));
      if (decoded is! Map) return null;
      if (decoded['generatedBy'] != bookUpdateGenerator) return null;
      final name = decoded['bookName'];
      if (name is! String) return null;
      final author = decoded['bookAuthor'];
      return '$name|${author is String ? author : ''}';
    } catch (_) {
      return null;
    }
  }

  /// 批量生成书籍更新任务（对应上游 buildBookUpdateTasks）
  ///
  /// 已存在任务保留 ID/启用态与排序，仅刷新 Cron；生成任务与既有任务
  /// 按 identity 去重（书源迁移场景复用旧任务）。
  static List<AutoTaskRule> buildBookUpdateTasks(
    List<Book> books,
    List<AutoTaskRule> existingTasks,
    String cron, {
    String Function(Book)? nameOf,
  }) {
    final generated = books
        .map((b) => (book: b, task: buildBookUpdateTask(b, nameOf?.call(b) ?? b.name)))
        .toList();
    final existingById = {for (final t in existingTasks) t.id: t};
    final generatedIds = generated.map((g) => g.task.id).toSet();
    final moved = existingTasks.where((t) => !generatedIds.contains(t.id)).toList();
    return generated.map((g) {
      final existing = existingById[g.task.id] ??
          _takeMoved(moved, g.book)?.also((t) => moved.remove(t));
      return g.task.copyWith(
        id: existing?.id ?? g.task.id,
        enable: existing?.enable ?? g.task.enable,
        cron: cron,
        customOrder: existing?.customOrder ?? 0,
      );
    }).toList();
  }

  static AutoTaskRule? _takeMoved(List<AutoTaskRule> moved, Book book) {
    final identity = '${book.name}|${book.author}';
    final match = moved.where((t) => _generatedBookIdentity(t) == identity);
    return match.length == 1 ? match.first : null;
  }

  /// 构建任务书源（对应上游 buildSource）
  static BookSource buildSource(AutoTaskRule task) {
    return BookSource(
      bookSourceUrl: '$sourceKey:${task.id}',
      bookSourceName: task.name,
      loginUrl: task.loginUrl,
      loginUi: task.loginUi,
      loginCheckJs: task.loginCheckJs,
      header: task.header,
      jsLib: task.jsLib,
      concurrentRate: task.concurrentRate,
      enabledCookieJar: task.enabledCookieJar,
      bookSourceComment: task.comment,
    );
  }

  // ==================== 增删改查（均含调度刷新）====================

  /// 全部任务（对应上游 all）
  static Future<List<AutoTaskRule>> all() => appDb.autoTaskDao.all;

  /// 已启用任务（对应上游 enabled）
  static Future<List<AutoTaskRule>> enabled() =>
      appDb.autoTaskDao.getEnabled();

  /// 按 ID 获取（对应上游 get）
  static Future<AutoTaskRule?> get(String id) =>
      appDb.autoTaskDao.getById(id);

  /// 插入或更新（对应上游 upsert）
  ///
  /// 新任务追加到末尾（maxOrder + 1）；既有任务保留原 customOrder。
  static Future<AutoTaskRule> upsert(AutoTaskRule rule) async {
    final existing = await appDb.autoTaskDao.getById(rule.id);
    final value = existing == null
        ? rule.copyWith(customOrder: (await appDb.autoTaskDao.maxOrder()) + 1)
        : rule.copyWith(customOrder: existing.customOrder);
    await appDb.autoTaskDao.save(value);
    AutoTaskScheduler.instance.notifyDataChanged();
    return value;
  }

  /// 删除（对应上游 delete）
  static Future<void> delete(List<String> ids) async {
    if (ids.isEmpty) return;
    await appDb.autoTaskDao.deleteByIds(ids);
    AutoTaskScheduler.instance.notifyDataChanged();
  }

  /// 导入任务（对应上游 importRules）
  ///
  /// 与本地同 ID 的任务：保留其排序与运行态；新任务按 maxOrder 递增追加。
  static Future<List<AutoTaskRule>> importRules(
    List<AutoTaskRule> rules,
  ) async {
    if (rules.isEmpty) return const [];
    final localTasks = await appDb.autoTaskDao.all;
    final imported = prepareImportedAutoTasks(localTasks, rules);
    await appDb.autoTaskDao.insertAll(imported);
    AutoTaskScheduler.instance.notifyDataChanged();
    return imported;
  }

  /// 导入前合并（对应上游 prepareImportedAutoTasks）
  static List<AutoTaskRule> prepareImportedAutoTasks(
    List<AutoTaskRule> localTasks,
    List<AutoTaskRule> importedTasks,
  ) {
    final localById = {for (final t in localTasks) t.id: t};
    final importedById = <String, AutoTaskRule>{};
    var nextOrder = (localTasks.isEmpty
        ? -1
        : localTasks.map((t) => t.customOrder).reduce((a, b) => a > b ? a : b)) +
        1;
    for (final imported in importedTasks) {
      final local = localById[imported.id];
      final state = local ?? imported;
      final order = local?.customOrder ?? importedById[imported.id]?.customOrder;
      importedById[imported.id] = imported.copyWith(
        customOrder: order ?? nextOrder++,
        lastRunAt: state.lastRunAt,
        lastResult: state.lastResult,
        lastError: state.lastError,
        lastLog: state.lastLog,
      );
    }
    return importedById.values.toList();
  }

  /// 批量启用/禁用（对应上游 updateEnabled）
  static Future<int> updateEnabled(List<String> ids, bool enabled) async {
    if (ids.isEmpty) return 0;
    final changed = await appDb.autoTaskDao.updateEnabled(ids, enabled);
    if (changed > 0) AutoTaskScheduler.instance.notifyDataChanged();
    return changed;
  }

  /// 批量更新 Cron（对应上游 updateCron）
  static Future<int> updateCron(List<String> ids, String cron) async {
    if (ids.isEmpty) return 0;
    final changed = await appDb.autoTaskDao.updateCron(ids, cron);
    if (changed > 0) AutoTaskScheduler.instance.notifyDataChanged();
    return changed;
  }

  /// 清除运行日志（对应上游 clearRunLog）
  static Future<void> clearRunLog(String id) async {
    await appDb.autoTaskDao.clearRunLog(id);
  }

  /// 重排（对应上游 reorder）
  static Future<void> reorder(List<String> orderedIds) async {
    final rules = await appDb.autoTaskDao.all;
    final byId = {for (final r in rules) r.id: r};
    final reordered = <AutoTaskRule>[];
    for (final id in orderedIds) {
      final rule = byId.remove(id);
      if (rule != null) reordered.add(rule);
    }
    reordered.addAll(byId.values); // 未列出的保持原相对顺序在后
    var changed = false;
    for (var i = 0; i < reordered.length; i++) {
      if (reordered[i].customOrder != i) changed = true;
      reordered[i] = reordered[i].copyWith(customOrder: i);
    }
    if (!changed) return;
    await appDb.autoTaskDao.updateOrders(reordered);
    AutoTaskScheduler.instance.notifyDataChanged();
  }

  /// 导出 JSON（对应上游 exportJson，剥离运行态与排序字段）
  static String exportJson(List<AutoTaskRule> rules) {
    final list = rules.map((rule) {
      final json = rule.toJson();
      json
        ..remove('custom_order')
        ..remove('last_run_at')
        ..remove('last_result')
        ..remove('last_error')
        ..remove('last_log');
      return json;
    }).toList();
    return jsonEncode(list);
  }
}

/// also 扩展（对应 Kotlin 的 also：执行副作用并返回自身）
extension _Also<T> on T {
  T also(void Function(T) block) {
    block(this);
    return this;
  }
}
