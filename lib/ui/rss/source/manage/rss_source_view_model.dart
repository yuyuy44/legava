/// RSS 源管理 ViewModel - 对应原项目的 RssSourceViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';

/// RSS 源管理 ViewModel
class RssSourceViewModel extends StateNotifier<void> {
  RssSourceViewModel() : super(null);

  /// 置顶源
  Future<void> topSource(List<RssSource> sources) async {
    // TODO: 实现置顶逻辑
    if (sources.isEmpty) return;

    // TODO: 获取 minCustomOrder
    final minOrder = -1000;
    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      source.customOrder = minOrder - i;
      await appDb.rssSourceDao.update(source);
    }
  }

  /// 置底源
  Future<void> bottomSource(List<RssSource> sources) async {
    // TODO: 实现置底逻辑
    if (sources.isEmpty) return;

    // TODO: 获取 maxCustomOrder
    final maxOrder = 1000;
    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      source.customOrder = maxOrder + i;
      await appDb.rssSourceDao.update(source);
    }
  }

  /// 删除源
  Future<void> del(List<RssSource> sources) async {
    // TODO: 实现删除逻辑（包括关联数据清理）
    for (final source in sources) {
      await appDb.rssSourceDao.deleteByUrl(source.sourceUrl);
    }
  }

  /// 更新源
  Future<void> update(List<RssSource> sources) async {
    for (final source in sources) {
      await appDb.rssSourceDao.update(source);
    }
  }

  /// 重新排序
  Future<void> upOrder() async {
    final sources = await appDb.rssSourceDao.all;
    for (var i = 0; i < sources.length; i++) {
      sources[i].customOrder = i + 1;
    }
    await appDb.rssSourceDao.updateBatch(sources);
  }

  /// 启用选中
  Future<void> enableSelection(List<RssSource> sources) async {
    for (final source in sources) {
      source.enabled = true;
      await appDb.rssSourceDao.update(source);
    }
  }

  /// 禁用选中
  Future<void> disableSelection(List<RssSource> sources) async {
    for (final source in sources) {
      source.enabled = false;
      await appDb.rssSourceDao.update(source);
    }
  }
}

final rssSourceViewModelProvider =
    StateNotifierProvider<RssSourceViewModel, void>((ref) {
      return RssSourceViewModel();
    });
