/// RSS 排序 ViewModel - 对应原项目的 RssSortViewModel.kt
library;

import 'package:legava/data/app_database.dart';

import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/models/debug.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss_sort_view_model.g.dart';

/// RSS 排序状态
class RssSortState {
  final String? url;
  final RssSource? rssSource;
  final String title;
  final bool isGridLayout;

  const RssSortState({
    this.url,
    this.rssSource,
    this.title = '',
    this.isGridLayout = false,
  });

  RssSortState copyWith({
    String? url,
    RssSource? rssSource,
    String? title,
    bool? isGridLayout,
  }) {
    return RssSortState(
      url: url ?? this.url,
      rssSource: rssSource ?? this.rssSource,
      title: title ?? this.title,
      isGridLayout: isGridLayout ?? this.isGridLayout,
    );
  }
}

/// RSS 排序 ViewModel
/// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
/// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。
@Riverpod()
class RssSortViewModel extends _$RssSortViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  int order = DateTime.now().millisecondsSinceEpoch;

  /// family 参数：订阅源地址
  late final String _url;

  @override
  RssSortState build(String url) {
    _url = url;
    return const RssSortState();
  }

  /// 初始化数据
  Future<void> initData() async {
    final url = _url;
    try {
      if (!ref.mounted) return;
      state = state.copyWith(url: url);

      final rssSource = await _appDb.rssSourceDao.getByKey(url);
      if (rssSource != null) {
        if (!ref.mounted) return;
        state = state.copyWith(
          rssSource: rssSource,
          title: rssSource.sourceName,
          isGridLayout: rssSource.articleStyle == 2,
        );
      } else {
        // 创建临时源
        final tempSource = RssSource(sourceUrl: url);
        if (!ref.mounted) return;
        state = state.copyWith(rssSource: tempSource);
      }
    } catch (e) {
      Debug.log(msg: 'RSS排序初始化失败: $e', print: false);
    }
  }

  /// 切换布局
  Future<void> switchLayout() async {
    try {
      final rssSource = state.rssSource;
      if (rssSource == null) return;

      // 对应上游 RssSortViewModel.switchLayout：0→1→2→3→4→0
      // 3 = 瀑布流，4 = 三列网格（此前本端只循环到 2）。
      if (rssSource.articleStyle < 4) {
        rssSource.articleStyle += 1;
      } else {
        rssSource.articleStyle = 0;
      }

      await _appDb.rssSourceDao.updateRssSource(rssSource: rssSource);
      if (!ref.mounted) return;
      state = state.copyWith(
        rssSource: rssSource,
        isGridLayout: rssSource.articleStyle == 2,
      );
    } catch (e) {
      Debug.log(msg: '切换布局失败: $e', print: false);
    }
  }

  /// 阅读文章（记录阅读历史）
  /// 记录阅读历史已移至 [RssReadRecordNotifier.readArticle]
  ///
  /// 阅读记录是全局数据（只存 link/title/readTime），与当前订阅源无关；
  /// 本 Notifier 改为 family 后全局功能拿不到 key，故拆出。

  /// 清除文章
  Future<void> clearArticles() async {
    try {
      final url = state.url;
      if (url == null) return;

      await _appDb.rssArticleDao.deleteByOrigin(url);
      order = DateTime.now().millisecondsSinceEpoch;
    } catch (e) {
      Debug.log(msg: '清除文章失败: $e', print: false);
    }
  }

  /// 清除排序缓存（对应原项目 Line 72-78）
  Future<void> clearSortCache() async {
    try {
      final rssSource = state.rssSource;
      if (rssSource == null) return;

      // 调用 RssSourceExtensions.removeSortCache（对应原项目 Line 74）
      await RssSourceExtensions.removeSortCache(rssSource);
      Debug.log(msg: '清除排序缓存', print: false);
    } catch (e) {
      Debug.log(msg: '清除排序缓存失败: $e', print: false);
    }
  }

  /// 获取/统计/删除阅读记录均已移至 [RssReadRecordNotifier]

  /// 统计阅读记录数量
  /// 统计阅读记录数、删除所有阅读记录
  /// 均已移至 [RssReadRecordNotifier]（全局功能，与订阅源无关）
}
