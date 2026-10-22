import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/services/review_service.dart';

import '../../helpers/test_setup.dart';

/// 段评全链路（统计 → 详情分页 → 回复）
///
/// 用本地 HTTP 服务模拟段评接口，重点验证：
/// - `reviewSummaryUrl` 请求与统计解析、LRU 缓存（第二次不再请求）；
/// - 详情/回复地址模板里的 `{{paraIndex}}` / `{{paraData}}` / `{{reviewId}}`
///   / `{{page}}` 能被替换（对应上游 `AnalyzeUrl.extraParams`）；
/// - 详情下一页 `reviewDetailNextPageUrl` 的绝对化；
/// - 三段规则缺一项时不发请求（对齐上游）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setupDllPath);

  late HttpServer server;
  late String base;
  late List<String> requested;

  setUp(() async {
    HttpOverrides.global = null;
    requested = <String>[];
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    ReviewService().clearSummaryCache();

    server.listen((request) async {
      final uri = request.uri;
      requested.add('${uri.path}?${uri.query}');
      request.response.headers.contentType = ContentType.html;
      switch (uri.path) {
        case '/review/summary':
          request.response.write('''
<html><body>
<div class="s"><span class="idx">1</span><span class="cnt">3</span>
  <span class="data">k1</span></div>
<div class="s"><span class="idx">2</span><span class="cnt">1</span>
  <span class="data">k2</span></div>
</body></html>''');
        case '/review/detail':
          // 用 query 里的 paraIndex/page 区分页码，验证模板替换生效
          final page = uri.queryParameters['page'] ?? '?';
          final next = page == '1'
              ? '<a class="next" href="/review/detail2?page=2">下一页</a>'
              : '';
          final extra = page == '2'
              ? '<div class="item"><span class="name">李四</span>'
                    '<span class="content">第二页评论</span></div>'
              : '';
          request.response.write('''
<html><body>
<div class="item"><span class="name">张三</span>
  <span class="content">第一页评论</span></div>
$extra
$next
</body></html>''');
        case '/review/detail2':
          request.response.write('''
<html><body>
<div class="item"><span class="name">李四</span>
  <span class="content">第二页评论</span></div>
</body></html>''');
        case '/review/reply':
          request.response.write('''
<html><body>
<div class="reply"><span class="rname">王五</span>
  <span class="rcontent">回复内容</span></div>
</body></html>''');
        default:
          request.response.statusCode = 404;
          request.response.write('<html><body>404</body></html>');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  BookSource buildSource({bool withSummaryCount = true}) {
    final source = BookSource(bookSourceUrl: base, bookSourceName: '段评测试源');
    source.ruleReview = ReviewRule(
      enabled: true,
      reviewSummaryUrl: '$base/review/summary',
      summaryListRule: '.s',
      summaryParagraphIndexRule: '.idx@text',
      summaryCountRule: withSummaryCount ? '.cnt@text' : null,
      summaryParagraphDataRule: '.data@text',
      reviewDetailUrl: '$base/review/detail?para={{paraIndex}}&page={{page}}',
      detailListRule: '.item',
      detailNameRule: '.name@text',
      detailContentRule: '.content@text',
      reviewDetailNextPageUrl: '.next@href',
      reviewQuoteUrl: '$base/review/reply?id={{reviewId}}&page={{page}}',
      replyListRule: '.reply',
      replyNameRule: '.rname@text',
      replyContentRule: '.rcontent@text',
    );
    return source;
  }

  Book buildBook() => Book(name: '书名一', bookUrl: '$base/book/1');

  BookChapter buildChapter() =>
      BookChapter(title: '第1章', url: '$base/book/1/1.html');

  test('统计解析 + LRU 缓存（第二次不再请求）', () async {
    final source = buildSource();
    final book = buildBook();
    final chapter = buildChapter();

    final first = await ReviewService().getSummary(
      book: book,
      source: source,
      chapter: chapter,
    );
    expect(first, isNotNull);
    expect(first!.counts, {1: 3, 2: 1});
    expect(first.keys, {1: 'k1', 2: 'k2'});
    expect(requested, ['/review/summary?']);

    final second = await ReviewService().getSummary(
      book: book,
      source: source,
      chapter: chapter,
    );
    expect(second!.counts, {1: 3, 2: 1});
    expect(requested, hasLength(1), reason: '第二次应命中缓存');
  });

  test('统计规则缺 countRule 时不发请求', () async {
    final result = await ReviewService().getSummary(
      book: buildBook(),
      source: buildSource(withSummaryCount: false),
      chapter: buildChapter(),
    );
    expect(result, isNull);
    expect(requested, isEmpty);
  });

  test('详情页模板替换 paraIndex/page 并解析下一页', () async {
    final page = await ReviewService().getDetail(
      book: buildBook(),
      source: buildSource(),
      chapter: buildChapter(),
      paragraphIndex: 7,
      paragraphData: 'k7',
      page: 1,
    );

    expect(requested.single, contains('para=7'));
    expect(requested.single, contains('page=1'));
    expect(page.items, hasLength(1));
    expect(page.items.first.name, '张三');
    expect(page.items.first.content, '第一页评论');
    expect(page.nextPageUrl, '$base/review/detail2?page=2');
  });

  test('第二页用 nextUrl 继续取', () async {
    final page = await ReviewService().getDetail(
      book: buildBook(),
      source: buildSource(),
      chapter: buildChapter(),
      paragraphIndex: 7,
      paragraphData: 'k7',
      page: 2,
      nextUrl: '$base/review/detail2?page=2',
    );

    expect(page.items, hasLength(1));
    expect(page.items.first.name, '李四');
    expect(page.nextPageUrl, isNull);
  });

  test('回复模板替换 reviewId 并解析', () async {
    final replies = await ReviewService().getReplies(
      book: buildBook(),
      source: buildSource(),
      chapter: buildChapter(),
      paragraphIndex: 7,
      paragraphData: 'k7',
      reviewId: 'r-123',
      page: 1,
    );

    expect(requested.single, contains('id=r-123'));
    expect(replies, hasLength(1));
    expect(replies.first.name, '王五');
    expect(replies.first.content, '回复内容');
  });
}
