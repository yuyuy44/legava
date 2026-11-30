/// 换源结果的过滤 / 排序选项
///
/// 对应原项目: ui/book/changesource/ChangeSourceResultOptions.kt
///
/// 单独成库（而不是塞进 ViewModel）是为了可单测：字数区间（绝对/相对）、
/// 响应时间排序、当前书源固定首项三条规则互相纠缠，写错会让换源列表
/// 出现「该书源凭空消失」或「固定首项被过滤掉」这类难复现的问题。
library;

import 'package:legava/data/entities/search_book.dart';

/// 字数过滤模式（对应原项目 FILTER_* 常量）
enum ChangeSourceFilterMode {
  /// 关闭
  off,

  /// 绝对字数区间
  absolute,

  /// 相对当前书字数百分比区间
  relative;

  static ChangeSourceFilterMode fromValue(int value) => switch (value) {
    1 => ChangeSourceFilterMode.absolute,
    2 => ChangeSourceFilterMode.relative,
    _ => ChangeSourceFilterMode.off,
  };
}

/// 应用过滤 / 排序 / 固定首项，返回可见列表
///
/// 规则与上游 [apply] 一致：
/// - [pinnedBookUrl] 指定的书源固定为首项，且不参与过滤与排序比较
///   （否则「当前书源字数不达标」时它会被过滤掉，首项就没了）；
/// - [filterMode] 为 absolute 时按 `[lower, upper]` 绝对字数过滤；
/// - [filterMode] 为 relative 时按 `referenceWordCount * [lower, upper] / 100`
///   的相对区间过滤；参考字数为空或 <= 0 时不过滤；
/// - 未测字数（chapterWordCount / respondTime 任一 < 0）的书源不过滤；
/// - 排序由 [comparator] 决定，支持按响应时间或按字数等自定义比较器
///   （见 [responseTimeComparator] / [measuredFirstComparator]）。
List<SearchBook> applyChangeSourceResultOptions({
  required List<SearchBook> books,
  required ChangeSourceFilterMode filterMode,
  required int minimum,
  required int maximum,
  required int? referenceWordCount,
  required int Function(SearchBook a, SearchBook b) comparator,
  String? pinnedBookUrl,
}) {
  final lower = mathMin(minimum, maximum).clampLowerBound(0);
  final upper = mathMax(minimum, maximum).clampLowerBound(0);
  final pinned = pinnedBookUrl == null
      ? null
      : books.where((b) => b.bookUrl == pinnedBookUrl).firstOrNull;

  final results =
      books
          .where((book) => pinned == null || book.bookUrl != pinned.bookUrl)
          .where((book) {
            if (!book.hasMeasurement) return true;
            switch (filterMode) {
              case ChangeSourceFilterMode.absolute:
                return book.chapterWordCount >= lower &&
                    book.chapterWordCount <= upper;
              case ChangeSourceFilterMode.relative:
                final reference = referenceWordCount;
                if (reference == null || reference <= 0) return true;
                final count = book.chapterWordCount * 100;
                return count >= reference * lower && count <= reference * upper;
              case ChangeSourceFilterMode.off:
                return true;
            }
          })
          .toList()
        ..sort(comparator);

  return pinned == null ? results : <SearchBook>[pinned, ...results];
}

/// 按响应时间排序（对应原项目 responseTimeComparator）
///
/// - 已测响应的排在未测响应之前；
/// - 都已测响应则按耗时升序（快的在前），相同走 [fallback]。
int Function(SearchBook a, SearchBook b) responseTimeComparator(
  int Function(SearchBook a, SearchBook b) fallback,
) {
  int compare(SearchBook first, SearchBook second) {
    final firstMeasured = first.hasMeasurement;
    final secondMeasured = second.hasMeasurement;
    if (firstMeasured != secondMeasured) return firstMeasured ? -1 : 1;
    if (firstMeasured) {
      final byTime = first.respondTime.compareTo(second.respondTime);
      if (byTime != 0) return byTime;
    }
    return fallback(first, second);
  }

  return compare;
}

/// 已测字数的排在前，其余走 [fallback]（对应原项目 measuredFirstComparator）
int Function(SearchBook a, SearchBook b) measuredFirstComparator(
  int Function(SearchBook a, SearchBook b) fallback,
) {
  int compare(SearchBook first, SearchBook second) {
    final firstMeasured = first.hasMeasurement;
    final secondMeasured = second.hasMeasurement;
    if (firstMeasured == secondMeasured) return fallback(first, second);
    return firstMeasured ? -1 : 1;
  }

  return compare;
}

/// 是否已测**字数**（对应原项目 measuredFirstComparator 的判定）
extension ChangeSourceSearchBookX on SearchBook {
  bool get hasWordCount => chapterWordCount >= 0;

  /// 是否已测**响应时间**（对应原项目 responseTimeComparator 的判定）
  bool get hasRespondTime => respondTime >= 0;

  /// 是否完成「字数 + 响应时间」双测量（对应原项目 hasMeasurement，
  /// 字数过滤只对双测量完成的书生效）
  bool get hasMeasurement => hasWordCount && hasRespondTime;
}

int mathMin(int a, int b) => a < b ? a : b;
int mathMax(int a, int b) => a > b ? a : b;

extension on int {
  int clampLowerBound(int lowerBound) => this < lowerBound ? lowerBound : this;
}
