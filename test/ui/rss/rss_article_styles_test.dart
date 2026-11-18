import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// RSS 文章样式 3（瀑布流）/ 4（三列网格）对齐上游
/// 上游 RssArticlesFragment: articleStyle 3 = StaggeredGridLayoutManager、
/// 4 = GridLayoutManager(_, 3)；RssSortViewModel.switchLayout 循环到 4。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('布局切换循环 0→1→2→3→4→0（对齐上游）', () {
    final source = read('lib/ui/rss/article/rss_sort_view_model.dart');
    final start = source.indexOf('Future<void> switchLayout()');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 700);
    expect(body.contains('articleStyle < 4'), isTrue);
    expect(body.contains('articleStyle += 1'), isTrue);
    expect(body.contains('articleStyle = 0'), isTrue);
    // 旧上限 2 不能再出现
    expect(body.contains('articleStyle < 2'), isFalse);
  });

  test('文章页按样式 3/4 分派到瀑布流与三列网格适配器', () {
    final screen = read('lib/ui/rss/article/rss_articles_screen.dart');
    expect(
      screen.contains("import 'package:legava/ui/rss/article/rss_articles_adapter3.dart';"),
      isTrue,
    );
    expect(
      screen.contains("import 'package:legava/ui/rss/article/rss_articles_adapter4.dart';"),
      isTrue,
    );
    final start = screen.indexOf('Widget _buildArticlesAdapter()');
    final body = screen.substring(start, start + 1900);
    expect(body.contains('case 3:'), isTrue);
    expect(body.contains('RssArticlesAdapter3('), isTrue);
    expect(body.contains('case 4:'), isTrue);
    expect(body.contains('RssArticlesAdapter4('), isTrue);
  });

  test('瀑布流适配器竖屏 2 列 / 横屏 3 列，间距对齐上游', () {
    final source = read('lib/ui/rss/article/rss_articles_adapter3.dart');
    expect(
      source.contains('flutter_staggered_grid_view'),
      isTrue,
    );
    expect(source.contains('MasonryGridView.count'), isTrue);
    expect(source.contains('Orientation.landscape'), isTrue);
    final landscape = source.indexOf('Orientation.landscape');
    final body = source.substring(landscape, landscape + 160);
    expect(body.contains('? 3'), isTrue);
    expect(body.contains(': 2'), isTrue);
    expect(source.contains('crossAxisSpacing: 20'), isTrue);
    expect(source.contains('mainAxisSpacing: 30'), isTrue);
  });

  test('三列网格适配器使用 GridView 且 crossAxisCount 为 3', () {
    final source = read('lib/ui/rss/article/rss_articles_adapter4.dart');
    expect(source.contains('GridView.builder'), isTrue);
    expect(source.contains('crossAxisCount: 3'), isTrue);
    expect(source.contains('padding: const EdgeInsets.all(4)'), isTrue);
  });
}
