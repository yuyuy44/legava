import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/utils/string_extensions.dart';

/// 订阅源视图排序（本端增强；上游 RssSourceActivity 无排序菜单）。
///
/// 只影响列表展示，**不写回 customOrder** —— 置顶/置底与拖拽排序仍走它。
/// 因此非 custom 排序时必须关闭拖拽，避免视图顺序覆盖手动顺序。
enum RssSourceSort { custom, name, url, update, enable }

/// 比较器对齐书源页 BookSourceSort 的语义：
/// 更新时间在「升序」时最新在前；启用状态排序内同状态按名称排。
List<RssSource> sortRssSources(
  List<RssSource> data,
  RssSourceSort sort,
  bool ascending,
) {
  final sorted = List<RssSource>.from(data);
  switch (sort) {
    case RssSourceSort.custom:
      sorted.sort((a, b) => a.customOrder.compareTo(b.customOrder));
    case RssSourceSort.name:
      sorted.sort(
        (a, b) => ascending
            ? a.sourceName.cnCompare(b.sourceName)
            : b.sourceName.cnCompare(a.sourceName),
      );
    case RssSourceSort.url:
      sorted.sort(
        (a, b) => ascending
            ? a.sourceUrl.compareTo(b.sourceUrl)
            : b.sourceUrl.compareTo(a.sourceUrl),
      );
    case RssSourceSort.update:
      sorted.sort(
        (a, b) => ascending
            ? b.lastUpdateTime.compareTo(a.lastUpdateTime)
            : a.lastUpdateTime.compareTo(b.lastUpdateTime),
      );
    case RssSourceSort.enable:
      sorted.sort((a, b) {
        var result = ascending
            ? -(a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0)
            : (a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0);
        if (result == 0) result = a.sourceName.cnCompare(b.sourceName);
        return result;
      });
  }
  return sorted;
}
