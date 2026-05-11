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
    );
  }

  @override
  String toString() {
    return 'SearchResult(chapterTitle: $chapterTitle, resultText: $resultText)';
  }
}
