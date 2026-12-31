import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/services/similarity/chapter_title_matcher.dart';
import 'package:legava/services/similarity/content_normalizer.dart';
import 'package:legava/services/similarity/source_similarity_filter_service.dart';
import 'package:legava/services/similarity/text_similarity.dart';

void main() {
  const benchmark = '第一章 清晨的阳光照进窗棂，他拿起书慢慢读了起来。';

  test('正文归一化去除广告、分页提示与 HTML', () {
    final normalized = ContentNormalizer.normalize(
      '<p>第一章，清晨的阳光照进窗棂！</p>'
      '（本章未完，点击下一页继续阅读）'
      '请记住本站域名 www.example.com\n'
      '作者有话说：求月票',
    );
    expect(normalized.contains('www.example.com'), isFalse);
    expect(normalized.contains('本章未完'), isFalse);
    expect(normalized.contains('求月票'), isFalse);
    expect(normalized.contains('清晨的阳光照进窗棂'), isTrue);
  });

  test('SimHash 与汉明距离', () {
    final a = TextSimilarity.computeSimHash64(benchmark);
    final b = TextSimilarity.computeSimHash64(benchmark);
    expect(TextSimilarity.hammingDistance(a, b), 0);
    expect(TextSimilarity.hammingDistance(a, ~a & 0xFFFFFFFFFFFFFFFF), 64);
  });

  test('相似度评分：一致正文通过，不同正文低分，长度超界', () {
    final same = TextSimilarity.evaluate(
      ContentNormalizer.normalize(benchmark),
      ContentNormalizer.normalize(benchmark),
    );
    expect(same.status, SimilarityFilterStatus.passed);
    expect(same.similarity, closeTo(1.0, 0.0001));

    final different = TextSimilarity.evaluate(
      ContentNormalizer.normalize(benchmark),
      ContentNormalizer.normalize('完全无关的另外一种故事情节与人物设定。'),
    );
    expect(different.status, SimilarityFilterStatus.lowSimilarity);

    final short = TextSimilarity.evaluate(
      ContentNormalizer.normalize(benchmark),
      '太短',
    );
    expect(short.status, SimilarityFilterStatus.lengthMismatch);
  });

  test('章节标题匹配支持标点与全半角差异', () {
    expect(
      ChapterTitleMatcher.findChapterIndex([
        '第一章：清晨的阳光',
        '第二章 午后',
      ], '第一章 清晨的阳光'),
      0,
    );
    expect(ChapterTitleMatcher.findChapterIndex(['第三章 结尾'], '不存在的章节'), isNull);
  });

  test('服务按注入抓取器分类并可仅禁用不符项', () async {
    final sources = [
      BookSource(
        bookSourceUrl: 'https://ok.test',
        bookSourceName: '正常源',
        searchUrl: 'https://ok.test/s',
      ),
      BookSource(
        bookSourceUrl: 'https://bad.test',
        bookSourceName: '错版源',
        searchUrl: 'https://bad.test/s',
      ),
      BookSource(
        bookSourceUrl: 'https://err.test',
        bookSourceName: '异常源',
        searchUrl: 'https://err.test/s',
      ),
    ];
    final results = await SourceSimilarityFilterService.filter(
      benchmarkText: benchmark,
      sources: sources,
      chapterTitle: '第一章',
      fetchChapter: (source, _, _, _) async {
        if (source.bookSourceUrl.contains('ok')) return benchmark;
        if (source.bookSourceUrl.contains('bad')) {
          return '完全不同的故事内容，人物和地点都不相同，章节内容毫无关联。';
        }
        throw Exception('timeout');
      },
    );
    expect(results[0].status, SimilarityFilterStatus.passed);
    expect(results[1].canDisable, isTrue);
    expect(results[2].status, SimilarityFilterStatus.networkOrError);
  });
}
