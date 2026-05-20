/// RSS 源管理 ViewModel - 对应原项目的 RssSourceViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/models/debug.dart';

/// RSS 源管理 ViewModel
class RssSourceViewModel extends StateNotifier<void> {
  RssSourceViewModel() : super(null);

  /// 置顶源（对应原项目 Line 23-32）
  Future<void> topSource(List<RssSource> sources) async {
    if (sources.isEmpty) return;

    // 按 customOrder 排序（对应原项目 Line 25）
    sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

    // 获取 minCustomOrder - 1（对应原项目 Line 26）
    final minOrder = await appDb.rssSourceDao.minOrder;
    final newMinOrder = minOrder - 1;

    // 批量更新（对应原项目 Line 27-30）
    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      source.customOrder = newMinOrder - i;
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }

  /// 置底源（对应原项目 Line 34-43）
  Future<void> bottomSource(List<RssSource> sources) async {
    if (sources.isEmpty) return;

    // 按 customOrder 排序（对应原项目 Line 36）
    sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

    // 获取 maxCustomOrder + 1（对应原项目 Line 37）
    final maxOrder = await appDb.rssSourceDao.maxOrder;
    final newMaxOrder = maxOrder + 1;

    // 批量更新（对应原项目 Line 38-41）
    for (var i = 0; i < sources.length; i++) {
      final source = sources[i];
      source.customOrder = newMaxOrder + i;
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }

  /// 删除源（对应原项目 Line 45-49）
  Future<void> del(List<RssSource> sources) async {
    // 调用 SourceHelp.deleteRssSources（对应原项目 Line 47）
    // 包括：删除源、文章、缓存变量，并清除内存缓存
    await SourceHelp.deleteRssSources(sources);
  }

  /// 添加分组（对应原项目 Line 89）
  Future<void> addGroup(String groupName) async {
    if (groupName.trim().isEmpty) return;

    try {
      // 获取所有 RSS 源
      final allSources = await appDb.rssSourceDao.all;

      // 检查是否已有该分组
      final hasGroup = allSources.any((source) {
        final groups = source.sourceGroup?.split(',') ?? [];
        return groups.contains(groupName.trim());
      });

      if (!hasGroup) {
        // 如果没有源在该分组中，需要创建一个虚拟源或更新现有源
        // 这里我们简单地返回，因为分组是通过源的 sourceGroup 字段管理的
        Debug.log(msg: '分组已存在或没有源在该分组中', print: false);
      }
    } catch (e) {
      Debug.log(msg: '添加分组失败: $e', print: false);
    }
  }

  /// 更新分组（对应原项目 Line 106）
  Future<void> upGroup(String oldGroupName, String? newGroupName) async {
    if (newGroupName == null || newGroupName.trim().isEmpty) return;

    try {
      // 获取所有 RSS 源
      final allSources = await appDb.rssSourceDao.all;

      // 更新每个源的分组
      for (final source in allSources) {
        final groups = source.sourceGroup?.split(',') ?? [];
        if (groups.contains(oldGroupName)) {
          // 替换旧分组名为新分组名
          final newGroups = groups
              .map((g) => g == oldGroupName ? newGroupName.trim() : g)
              .toList();
          source.sourceGroup = newGroups.join(',');
          await appDb.rssSourceDao.updateRssSource(rssSource: source);
        }
      }
    } catch (e) {
      Debug.log(msg: '更新分组失败: $e', print: false);
    }
  }

  /// 删除分组（对应原项目 Line 141）
  Future<void> delGroup(String groupName) async {
    try {
      // 获取所有 RSS 源
      final allSources = await appDb.rssSourceDao.all;

      // 从每个源中移除该分组
      for (final source in allSources) {
        final groups = source.sourceGroup?.split(',') ?? [];
        if (groups.contains(groupName)) {
          // 移除该分组
          final newGroups = groups.where((g) => g != groupName).toList();
          source.sourceGroup = newGroups.isEmpty ? null : newGroups.join(',');
          await appDb.rssSourceDao.updateRssSource(rssSource: source);
        }
      }
    } catch (e) {
      Debug.log(msg: '删除分组失败: $e', print: false);
    }
  }

  /// 获取分组列表（对应原项目 Line 66-68）
  Future<List<String>> getGroups() async {
    return await appDb.rssSourceDao.flowGroups().first;
  }

  /// 更新源
  Future<void> update(List<RssSource> sources) async {
    for (final source in sources) {
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }

  /// 重新排序
  Future<void> upOrder() async {
    final sources = await appDb.rssSourceDao.all;
    for (var i = 0; i < sources.length; i++) {
      sources[i].customOrder = i + 1;
    }
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
  }

  /// 启用选中
  Future<void> enableSelection(List<RssSource> sources) async {
    for (final source in sources) {
      source.enabled = true;
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }

  /// 禁用选中
  Future<void> disableSelection(List<RssSource> sources) async {
    for (final source in sources) {
      source.enabled = false;
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }

  /// 添加到分组（对应原项目 RssSourceViewModel.selectionAddToGroups）
  Future<void> selectionAddToGroups(
    List<RssSource> sources,
    String group,
  ) async {
    for (final source in sources) {
      final groups = source.sourceGroup?.split(',') ?? [];
      if (!groups.contains(group)) {
        groups.add(group);
        source.sourceGroup = groups.join(',');
        await appDb.rssSourceDao.updateRssSource(rssSource: source);
      }
    }
  }

  /// 从分组移除（对应原项目 RssSourceViewModel.selectionRemoveFromGroups）
  Future<void> selectionRemoveFromGroups(
    List<RssSource> sources,
    String group,
  ) async {
    for (final source in sources) {
      final groups = source.sourceGroup?.split(',') ?? [];
      groups.remove(group);
      source.sourceGroup = groups.isEmpty ? null : groups.join(',');
      await appDb.rssSourceDao.updateRssSource(rssSource: source);
    }
  }
}

final rssSourceViewModelProvider =
    StateNotifierProvider<RssSourceViewModel, void>((ref) {
      return RssSourceViewModel();
    });
