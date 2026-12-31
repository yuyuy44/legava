/// 书源相似度过滤服务（对应上游 SourceSimilarityFilterService / ViewModel）
///
/// 以已知正版章节为基准批量校验文本书源，输出「通过 / 正文不符 /
/// 需复核（网络异常、无章节、无搜索规则）」分类，供批量仅禁用使用。
library;

import '../../data/app_database.dart';
import '../../data/entities/book_source.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../view_models/web_book.dart';
import 'chapter_title_matcher.dart';
import 'content_normalizer.dart';
import 'text_similarity.dart';

class SourceSimilarityResult {
  final String sourceUrl;
  final String sourceName;
  final SimilarityFilterStatus status;
  final SimilarityEvaluation? evaluation;
  final String? reason;

  const SourceSimilarityResult({
    required this.sourceUrl,
    required this.sourceName,
    required this.status,
    this.evaluation,
    this.reason,
  });

  bool get canDisable =>
      status == SimilarityFilterStatus.lowSimilarity ||
      status == SimilarityFilterStatus.lengthMismatch;
}

class SourceSimilarityFilterService {
  SourceSimilarityFilterService._();

  /// 默认正文抓取器：精确搜书 → 目录 → 标题匹配 → 取正文
  static Future<String> defaultFetchChapter(
    BookSource source,
    String bookName,
    String author,
    String chapterTitle,
  ) async {
    final book = await WebBook.preciseSearchAwait(source, bookName, author);
    final chapters = await WebBook.getChapterListAwait(source, book);
    final index = ChapterTitleMatcher.findChapterIndex(
      chapters.map((c) => c.title).toList(),
      chapterTitle,
    );
    if (index == null) throw const NoStackTraceException('CHAPTER_NOT_FOUND');
    return WebBook.getContentAwait(source, book, chapters[index]);
  }

  /// 批量评估；[fetchChapter] 可注入以便测试
  static Future<List<SourceSimilarityResult>> filter({
    required String benchmarkText,
    required List<BookSource> sources,
    String bookName = '',
    String author = '',
    String chapterTitle = '',
    Future<String> Function(
      BookSource source,
      String bookName,
      String author,
      String chapterTitle,
    )?
    fetchChapter,
  }) async {
    final benchmark = ContentNormalizer.normalize(benchmarkText);
    final fetcher = fetchChapter ?? defaultFetchChapter;
    final results = <SourceSimilarityResult>[];

    for (final source in sources) {
      if (source.searchUrl == null || source.searchUrl!.trim().isEmpty) {
        results.add(
          SourceSimilarityResult(
            sourceUrl: source.bookSourceUrl,
            sourceName: source.bookSourceName,
            status: SimilarityFilterStatus.unsupportedNoSearch,
            reason: '无搜索规则',
          ),
        );
        continue;
      }
      try {
        final raw = await fetcher(source, bookName, author, chapterTitle);
        if (raw.trim().isEmpty) {
          results.add(
            SourceSimilarityResult(
              sourceUrl: source.bookSourceUrl,
              sourceName: source.bookSourceName,
              status: SimilarityFilterStatus.chapterNotFound,
              reason: '找不到章节',
            ),
          );
          continue;
        }
        final candidate = ContentNormalizer.normalize(raw);
        final evaluation = TextSimilarity.evaluate(benchmark, candidate);
        results.add(
          SourceSimilarityResult(
            sourceUrl: source.bookSourceUrl,
            sourceName: source.bookSourceName,
            status: evaluation.status,
            evaluation: evaluation,
          ),
        );
      } catch (e) {
        final isChapterMissing = e.toString().contains('CHAPTER_NOT_FOUND');
        results.add(
          SourceSimilarityResult(
            sourceUrl: source.bookSourceUrl,
            sourceName: source.bookSourceName,
            status: isChapterMissing
                ? SimilarityFilterStatus.chapterNotFound
                : SimilarityFilterStatus.networkOrError,
            reason: isChapterMissing ? '找不到章节' : '网络或解析异常',
          ),
        );
      }
    }
    return results;
  }

  /// 按 revision 校验批量仅禁用（避免覆盖并发编辑）
  static Future<int> disableLowSimilarity(
    List<SourceSimilarityResult> results, {
    required List<BookSource> currentSources,
  }) async {
    final byUrl = {for (final s in currentSources) s.bookSourceUrl: s};
    var count = 0;
    for (final result in results) {
      if (!result.canDisable) continue;
      final source = byUrl[result.sourceUrl];
      if (source == null || !source.enabled) continue;
      source.enabled = false;
      await appDb.bookSourceDao.updateBookSource(source);
      count++;
    }
    return count;
  }
}
