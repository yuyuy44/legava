import 'content_search_anchor.dart';

/// 搜索结果数据类 - 对应原项目 SearchResult.kt
class SearchResult {
  final int resultCount;
  final int resultCountWithinChapter;
  final String resultText;
  final String chapterTitle;
  final String query;
  final int pageSize;
  final int chapterIndex;
  final int pageIndex;
  final int queryIndexInResult;
  final int queryIndexInChapter;

  /// 命中文本长度。正则模式下命中长度与输入关键词不同
  /// （如 `第\d+章` 命中 `第12章`），高亮必须用它而不是 query.length。
  final int matchLength;

  /// 是否正则搜索（对应上游 SearchResult.isRegex，跳转定位要用）
  final bool isRegex;

  /// 方向性搜索的位置锚点；全书搜索为 null（对应上游 contentAnchor）
  final ContentSearchAnchor? contentAnchor;

  const SearchResult({
    this.resultCount = 0,
    this.resultCountWithinChapter = 0,
    this.resultText = '',
    this.chapterTitle = '',
    this.query = '',
    this.pageSize = 0,
    this.chapterIndex = 0,
    this.pageIndex = 0,
    this.queryIndexInResult = 0,
    this.queryIndexInChapter = 0,
    this.matchLength = 0,
    this.isRegex = false,
    this.contentAnchor,
  });

  SearchResult copyWith({
    int? resultCount,
    int? resultCountWithinChapter,
    String? resultText,
    String? chapterTitle,
    String? query,
    int? pageSize,
    int? chapterIndex,
    int? pageIndex,
    int? queryIndexInResult,
    int? queryIndexInChapter,
    int? matchLength,
    bool? isRegex,
    ContentSearchAnchor? contentAnchor,
  }) {
    return SearchResult(
      resultCount: resultCount ?? this.resultCount,
      resultCountWithinChapter:
          resultCountWithinChapter ?? this.resultCountWithinChapter,
      resultText: resultText ?? this.resultText,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      query: query ?? this.query,
      pageSize: pageSize ?? this.pageSize,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      pageIndex: pageIndex ?? this.pageIndex,
      queryIndexInResult: queryIndexInResult ?? this.queryIndexInResult,
      queryIndexInChapter: queryIndexInChapter ?? this.queryIndexInChapter,
      matchLength: matchLength ?? this.matchLength,
      isRegex: isRegex ?? this.isRegex,
      contentAnchor: contentAnchor ?? this.contentAnchor,
    );
  }

  @override
  String toString() {
    return 'SearchResult(chapterTitle: $chapterTitle, resultText: $resultText)';
  }
}

/// 把结果文本切成「高亮前 / 命中 / 高亮后」三段。
///
/// 返回 null 表示命中位置不可用（旧数据没有 matchLength 时按 query 长度
/// 回退；越界或空命中则不高亮）。抽成纯函数便于回归测试：
/// 正则模式下 query 是模式串，绝不能用 `indexOf(query)` 找位置。
({String left, String matched, String right})? highlightParts(
  SearchResult result,
) {
  final start = result.queryIndexInResult;
  final hitLength =
      result.matchLength > 0 ? result.matchLength : result.query.length;
  if (start < 0 || hitLength <= 0 || start + hitLength > result.resultText.length) {
    return null;
  }
  return (
    left: result.resultText.substring(0, start),
    matched: result.resultText.substring(start, start + hitLength),
    right: result.resultText.substring(start + hitLength),
  );
}
