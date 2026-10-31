/// RSS 阅读记录 ViewModel
///
/// 从原 [RssSortViewModel] 中拆出：阅读记录的读写是**全局**操作，
/// 与「当前是哪个订阅源」无关（`RssReadRecord` 只存 link/title/readTime）。
///
/// 原先挂在 RssSortViewModel 上会带来两个问题：
/// 1. 阅读记录对话框（全局功能，无订阅源上下文）被迫依赖一个按源持有的
///    Notifier，语义不对；
/// 2. 该 Notifier 改为 family（按源隔离）后，全局功能拿不到 key，
///    无法访问。
///
/// 拆出后本类保持 keepAlive 且非 family——它本来就是全局单例。
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_read_record.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/debug.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rss_read_record_view_model.g.dart';

@Riverpod(keepAlive: true)
class RssReadRecordNotifier extends _$RssReadRecordNotifier {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);

  @override
  int build() => 0;

  /// 记录阅读历史（对应原项目 RssSortViewModel.read Line 50-59）
  Future<void> readArticle({
    required String link,
    required String title,
  }) async {
    // 全局开关关闭时不写历史（对应上游 RssJsExtensions / ReadRss 的判断）
    if (!AppConfig.instance.enableRssReadRecord) return;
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

  /// 获取阅读记录列表
  Future<List<RssReadRecord>> getRecords() async {
    try {
      return await _appDb.rssReadRecordDao.getRecords();
    } catch (e) {
      Debug.log(msg: '获取阅读记录失败: $e', print: false);
      return [];
    }
  }

  /// 统计阅读记录数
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
      Debug.log(msg: '删除阅读记录失败: $e', print: false);
    }
  }
}
