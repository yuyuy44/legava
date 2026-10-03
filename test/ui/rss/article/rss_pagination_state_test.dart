import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/rss/article/rss_pagination_state.dart';

void main() {
  group('并发保护', () {
    test('进行中再刷新返回 InProgress', () {
      final s = RssPaginationState();
      expect(s.startRefresh(), isA<RssRefreshRequest>());
      expect(s.startRefresh(), isA<RssRefreshInProgress>());
    });

    test('进行中再翻页返回 InProgress', () {
      final s = RssPaginationState();
      final r = s.startRefresh() as RssRefreshRequest;
      s.completeRefresh(r, 'http://next');
      expect(s.startNextPage(), isA<RssNextPageRequest>());
      expect(s.startNextPage(), isA<RssNextPageInProgress>());
    });
  });

  group('没有下一页', () {
    test('未设置 nextPageUrl 时翻页返回 NoMore', () {
      final s = RssPaginationState();
      expect(s.startNextPage(), isA<RssNextPageNoMore>());
    });

    test('nextPageUrl 为空串时同样视为没有下一页', () {
      final s = RssPaginationState();
      final r = s.startRefresh() as RssRefreshRequest;
      s.completeRefresh(r, '');
      expect(s.hasNextPage, isFalse);
      expect(s.startNextPage(), isA<RssNextPageNoMore>());
    });
  });

  group('过期响应被丢弃', () {
    test('旧请求的 complete 返回 false 且不改状态', () {
      final s = RssPaginationState();
      final first = s.startRefresh() as RssRefreshRequest;
      s.failRefresh(first); // 第一次失败，请求结束

      final second = s.startRefresh() as RssRefreshRequest;
      // 第一次的慢响应姗姗来迟
      expect(s.completeRefresh(first, 'http://stale'), isFalse);
      expect(s.isActive(first.requestId), isFalse);
      expect(s.isActive(second.requestId), isTrue);
      expect(s.nextPageUrl, isNull);
    });

    test('旧请求的 fail 返回 false，不影响当前请求', () {
      final s = RssPaginationState();
      final first = s.startRefresh() as RssRefreshRequest;
      s.failRefresh(first);

      final second = s.startRefresh() as RssRefreshRequest;
      expect(s.failRefresh(first), isFalse);
      expect(s.isLoading, isTrue); // 第二次仍在进行中

      expect(s.failRefresh(second), isTrue);
      expect(s.isLoading, isFalse);
      expect(s.retryTarget, RssRetryTarget.refresh);
    });
  });

  group('正常流程', () {
    test('刷新后翻页，页码与 nextPageUrl 正确推进', () {
      final s = RssPaginationState();

      final r1 = s.startRefresh() as RssRefreshRequest;
      expect(r1.page, 1);
      expect(s.completeRefresh(r1, 'http://p2'), isTrue);
      expect(s.page, 1);
      expect(s.hasNextPage, isTrue);
      expect(s.isLoading, isFalse);

      final r2 = s.startNextPage() as RssNextPageRequest;
      expect(r2.page, 2);
      expect(r2.url, 'http://p2');
      expect(s.completeNextPage(r2, 'http://p3'), isTrue);
      expect(s.page, 2);
      expect(s.nextPageUrl, 'http://p3');

      final r3 = s.startNextPage() as RssNextPageRequest;
      expect(r3.page, 3);
      expect(r3.url, 'http://p3');
      // 最后一页不再返回 URL
      expect(s.completeNextPage(r3, null), isTrue);
      expect(s.hasNextPage, isFalse);
    });

    test('翻页失败后 nextPageUrl 保留，可重试', () {
      final s = RssPaginationState();
      final r1 = s.startRefresh() as RssRefreshRequest;
      s.completeRefresh(r1, 'http://p2');

      final r2 = s.startNextPage() as RssNextPageRequest;
      expect(s.failNextPage(r2), isTrue);
      expect(s.retryTarget, RssRetryTarget.nextPage);
      // URL 没被清掉，下次还能从这里重试
      expect(s.nextPageUrl, 'http://p2');
      expect(s.startNextPage(), isA<RssNextPageRequest>());
    });
  });
}
