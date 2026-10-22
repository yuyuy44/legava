import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/rss/article/rss_articles_view_model.dart';

/// 订阅源搜索的请求地址选择（对应上游 `Rss.getArticlesAwait(key)`）
void main() {
  group('resolveRequestUrl', () {
    test('非搜索模式用分类地址', () {
      expect(
        RssArticlesViewModel.resolveRequestUrl(
          sortUrl: 'https://example.com/sort/1',
          keyword: '',
          searchUrl: 'https://example.com/search?k={{key}}',
        ),
        'https://example.com/sort/1',
      );
    });

    test('搜索模式用 searchUrl', () {
      expect(
        RssArticlesViewModel.resolveRequestUrl(
          sortUrl: 'https://example.com/sort/1',
          keyword: '修仙',
          searchUrl: 'https://example.com/search?k={{key}}',
        ),
        'https://example.com/search?k={{key}}',
      );
    });

    test('搜索模式但源未配置 searchUrl 时回退分类地址', () {
      expect(
        RssArticlesViewModel.resolveRequestUrl(
          sortUrl: 'https://example.com/sort/1',
          keyword: '修仙',
          searchUrl: null,
        ),
        'https://example.com/sort/1',
      );
    });
  });
}
