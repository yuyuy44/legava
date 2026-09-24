/// RSS 排序 ViewModel - 对应原项目的 RssSortViewModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_read_record.dart';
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
@Riverpod(keepAlive: true)
class RssSortViewModel extends _$RssSortViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  int order = DateTime.now().millisecondsSinceEpoch;

  @override

  RssSortState build() => const RssSortState();

  /// 初始化数据
  Future<void> initData(String url) async {
    try {
      state = state.copyWith(url: url);

      final rssSource = await _appDb.rssSourceDao.getByKey(url);
      if (rssSource != null) {
        state = state.copyWith(
          rssSource: rssSource,
          title: rssSource.sourceName,
          isGridLayout: rssSource.articleStyle == 2,
        );
      } else {
        // 创建临时源
        final tempSource = RssSource(sourceUrl: url);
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

      if (rssSource.articleStyle < 2) {
        rssSource.articleStyle += 1;
      } else {
        rssSource.articleStyle = 0;
      }

      await _appDb.rssSourceDao.updateRssSource(rssSource: rssSource);
      state = state.copyWith(
        rssSource: rssSource,
        isGridLayout: rssSource.articleStyle == 2,
      );
    } catch (e) {
      Debug.log(msg: '切换布局失败: $e', print: false);
    }
  }

  /// 阅读文章（记录阅读历史）
  Future<void> readArticle({
    required String link,
    required String title,
  }) async {
    try {
      final record = RssReadRecord(
        record: link,
        title: title,
        readTime: DateTime.now().millisecondsSinceEpoch,
      );
      await _appDb.rssReadRecordDao.insertRecord(record: record);
    } catch (e) {
      Debug.log(msg: '记录阅读历史失败: $e', print: false);
    }
  }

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

  /// 获取阅读记录
  Future<List<RssReadRecord>> getRecords() async {
    try {
      return await _appDb.rssReadRecordDao.getRecords();
    } catch (e) {
      Debug.log(msg: '获取阅读记录失败: $e', print: false);
      return [];
    }
  }

  /// 统计阅读记录数量
  Future<int> countRecords() async {
    try {
      return await _appDb.rssReadRecordDao.countRecords;
    } catch (e) {
      Debug.log(msg: '统计阅读记录失败: $e', print: false);
      return 0;
    }
  }

  /// 删除所有阅读记录
  Future<void> deleteAllRecords() async {
    try {
      await _appDb.rssReadRecordDao.deleteAllRecord();
    } catch (e) {
      Debug.log(msg: '删除所有阅读记录失败: $e', print: false);
    }
  }
}


