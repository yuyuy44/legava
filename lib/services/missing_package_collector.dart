/// JS Packages 兼容缺口收集器
///
/// 从 CheckSourceService 拆出的本端增强：JS 兼容层遇到未实现的
/// `Packages.xxx` 时同步上报，按书源 URL 聚合；校验成功后把缺口写成
/// 固定分组，供书源管理页的“未兼容”筛选使用。
library;

import '../data/entities/book_source.dart';

class MissingPackageCollector {
  MissingPackageCollector._();

  /// 兼容缺口的分组名（持久化数据，不能跟随界面语言变化）。
  static const String compatGroup = '兼容缺口';

  /// 书源 URL -> 缺口报告（按调用次数降序）。
  static final Map<String, String> bySource = <String, String>{};

  static void clear() => bySource.clear();

  static void record(String path, {String? url}) {
    if (url == null || url.isEmpty) return;
    final report = bySource[url] ?? '';
    final counts = <String, int>{};
    final pattern = RegExp(r'^(\d+)×\s+(.+)$');
    for (final line in report.split('\n')) {
      final match = pattern.firstMatch(line.trim());
      if (match == null) continue;
      counts[match.group(2)!] = int.tryParse(match.group(1)!) ?? 0;
    }
    counts[path] = (counts[path] ?? 0) + 1;
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    bySource[url] = sorted.map((e) => '${e.value}×  ${e.key}').join('\n');
  }

  static void applyGroup(BookSource source) {
    final report = bySource[source.bookSourceUrl];
    if (report == null || report.isEmpty) return;
    source.addGroup(compatGroup);
  }

  static String report() {
    if (bySource.isEmpty) return '（无）';
    final aggregate = <String, int>{};
    final linePattern = RegExp(r'^(\d+)×\s+(.+)$');
    for (final text in bySource.values) {
      for (final line in text.split('\n')) {
        final match = linePattern.firstMatch(line.trim());
        if (match == null) continue;
        final count = int.tryParse(match.group(1) ?? '') ?? 0;
        final path = (match.group(2) ?? '').trim();
        if (path.isEmpty) continue;
        aggregate[path] = (aggregate[path] ?? 0) + count;
      }
    }
    if (aggregate.isEmpty) return '（无）';
    final entries = aggregate.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final buffer = StringBuffer();
    for (final entry in entries) {
      buffer.writeln('${entry.value}×  ${entry.key}');
    }
    return buffer.toString().trimRight();
  }
}
