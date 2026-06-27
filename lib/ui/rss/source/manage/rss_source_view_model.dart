/// 订阅源管理 ViewModel - 对应原项目的 RssSourceViewModel.kt
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/helpers/default_data.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';
import 'package:legado_flutter/models/debug.dart';
import 'package:legado_flutter/utils/file_utils.dart';

/// 订阅源管理 ViewModel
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

  /// 添加分组（对应原项目 Line 115-121）
  /// 将所有"无分组"的源添加到指定分组
  Future<void> addGroup(String groupName) async {
    if (groupName.trim().isEmpty) return;

    try {
      // 获取所有无分组的订阅源（对应原项目 appDb.rssSourceDao.noGroup）
      final noGroupSources = await appDb.rssSourceDao.noGroup;

      // 将这些源的分组设置为指定分组
      for (final source in noGroupSources) {
        source.sourceGroup = groupName.trim();
      }

      // 批量更新
      if (noGroupSources.isNotEmpty) {
        await appDb.rssSourceDao.updateRssSource(
          rssSourcesList: noGroupSources,
        );
      }
    } catch (e) {
      Debug.log(msg: '添加分组失败: $e', print: false);
    }
  }

  /// 更新分组（对应原项目 Line 125-138）
  /// 使用 getByGroup 获取指定分组的源，而非获取所有源
  Future<void> upGroup(String oldGroupName, String? newGroupName) async {
    try {
      // 获取指定分组的源（对应原项目 appDb.rssSourceDao.getByGroup）
      final sources = await appDb.rssSourceDao.getByGroup(oldGroupName);

      for (final source in sources) {
        final groups = source.sourceGroup?.split(',') ?? [];
        final groupSet = groups.where((g) => g.isNotEmpty).toSet();
        groupSet.remove(oldGroupName);
        if (newGroupName != null && newGroupName.trim().isNotEmpty) {
          groupSet.add(newGroupName.trim());
        }
        source.sourceGroup = groupSet.isEmpty ? null : groupSet.join(',');
      }

      if (sources.isNotEmpty) {
        await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
      }
    } catch (e) {
      Debug.log(msg: '更新分组失败: $e', print: false);
    }
  }

  /// 删除分组（对应原项目 Line 140-153）
  /// 使用 getByGroup 获取指定分组的源，而非获取所有源
  Future<void> delGroup(String groupName) async {
    try {
      // 获取指定分组的源（对应原项目 appDb.rssSourceDao.getByGroup）
      final sources = await appDb.rssSourceDao.getByGroup(groupName);

      for (final source in sources) {
        final groups = source.sourceGroup?.split(',') ?? [];
        final groupSet = groups.where((g) => g.isNotEmpty).toSet();
        groupSet.remove(groupName);
        source.sourceGroup = groupSet.isEmpty ? null : groupSet.join(',');
      }

      if (sources.isNotEmpty) {
        await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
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
    // 批量更新（单事务，避免逐条 await 的 N 次事务开销）
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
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
    // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
    for (final source in sources) {
      source.enabled = true;
    }
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
  }

  /// 禁用选中
  Future<void> disableSelection(List<RssSource> sources) async {
    // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
    for (final source in sources) {
      source.enabled = false;
    }
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
  }

  /// 导出选中的 RSS 源到文件（对应原项目 Line 83-95）
  ///
  /// 将源列表序列化为 JSON 写入 filesDir/shareRssSource.json
  Future<void> saveToFile(
    List<RssSource> sources, {
    required void Function(File file) onSuccess,
    required void Function(String error) onError,
  }) async {
    try {
      // 对应原项目: val path = "${context.filesDir}/shareRssSource.json"
      final filesDir = await FileUtils.getAppDocumentsPath();
      final path = '$filesDir/shareRssSource.json';

      // 对应原项目: FileUtils.delete(path)
      await FileUtils.deleteFile(path);

      // 对应原项目: val file = FileUtils.createFileWithReplace(path)
      final file = File(path);

      // 对应原项目: file.writeText(GSON.toJson(sources))
      final jsonList = sources.map((s) => s.toJson()).toList();
      await file.writeAsString(jsonEncode(jsonList));

      onSuccess(file);
    } catch (e) {
      // 对应原项目: context.toastOnUi(it.stackTraceStr)
      onError(e.toString());
    }
  }

  /// 添加到分组（对应原项目 RssSourceViewModel.selectionAddToGroups）
  /// 使用 RssSource.addGroup 方法，对齐原项目 sources[it].copy().addGroup(groups)
  Future<void> selectionAddToGroups(
    List<RssSource> sources,
    String group,
  ) async {
    // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
    for (final source in sources) {
      source.addGroup(group);
    }
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
  }

  /// 从分组移除（对应原项目 RssSourceViewModel.selectionRemoveFromGroups）
  /// 使用 RssSource.removeGroup 方法，对齐原项目 sources[it].copy().removeGroup(groups)
  Future<void> selectionRemoveFromGroups(
    List<RssSource> sources,
    String group,
  ) async {
    // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
    for (final source in sources) {
      source.removeGroup(group);
    }
    await appDb.rssSourceDao.updateRssSource(rssSourcesList: sources);
  }

  /// 导入默认 RSS 源（对应原项目 Line 155-159）
  Future<void> importDefault() async {
    // 对应原项目: DefaultData.importDefaultRssSources()
    await DefaultData.importDefaultRssSources();
  }

  /// 禁用单个 RSS 源（对应原项目 Line 161-166）
  Future<void> disable(RssSource rssSource) async {
    // 对应原项目: rssSource.enabled = false; appDb.rssSourceDao.update(rssSource)
    rssSource.enabled = false;
    await appDb.rssSourceDao.updateRssSource(rssSource: rssSource);
  }
}

final rssSourceViewModelProvider =
    StateNotifierProvider<RssSourceViewModel, void>((ref) {
      return RssSourceViewModel();
    });
