/// RSS ViewModel - 对应原 Android 项目的 RssViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart'; // RssSource
import 'package:legado_flutter/helpers/source/source_help.dart'; // SourceHelp

/// RSS 状态
class RssState {
  final bool isLoading;
  final String? error;

  const RssState({this.isLoading = false, this.error});

  RssState copyWith({bool? isLoading, String? error}) {
    return RssState(isLoading: isLoading ?? this.isLoading, error: error);
  }
}

/// RSS ViewModel
class RssViewModel extends StateNotifier<RssState> {
  RssViewModel() : super(const RssState());

  /// 置顶 RSS 源
  ///
  /// 对应原项目: topSource(vararg sources: RssSource)
  Future<void> topSource(List<dynamic> sources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 按 customOrder 排序（对应原项目 Line 15）
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最小 order（对应原项目 Line 16）
      final minOrder = await appDb.rssSourceDao.minOrder;

      if (minOrder == null) {
        state = state.copyWith(error: '无法获取最小 order');
        return;
      }

      final baseOrder = minOrder - 1;

      // 创建更新列表（对应原项目 Line 17-19）
      final updatedSources = <RssSource>[];
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i] as RssSource;
        updatedSources.add(source.copyWith(customOrder: baseOrder - i));
      }

      // 批量更新（对应原项目 Line 20: appDb.rssSourceDao.update(*array)）
      await appDb.rssSourceDao.updateRssSource(rssSourcesList: updatedSources);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('置顶 RSS 源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 置底 RSS 源
  ///
  /// 对应原项目: bottomSource(vararg sources: RssSource)
  Future<void> bottomSource(List<dynamic> sources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 按 customOrder 排序（对应原项目 Line 26）
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最大 order（对应原项目 Line 27）
      final maxOrder = await appDb.rssSourceDao.maxOrder;

      if (maxOrder == null) {
        state = state.copyWith(error: '无法获取最大 order');
        return;
      }

      final baseOrder = maxOrder + 1;

      // 创建更新列表（对应原项目 Line 28-30）
      final updatedSources = <RssSource>[];
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i] as RssSource;
        updatedSources.add(source.copyWith(customOrder: baseOrder + i));
      }

      // 批量更新（对应原项目 Line 31: appDb.rssSourceDao.update(*array)）
      await appDb.rssSourceDao.updateRssSource(rssSourcesList: updatedSources);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('置底 RSS 源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 删除 RSS 源
  ///
  /// 对应原项目: del(vararg rssSource: RssSource)
  Future<void> del(List<dynamic> rssSources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 使用 SourceHelp.deleteRssSources 统一删除（对应原项目 Line 37）
      await SourceHelp.deleteRssSources(rssSources.cast());
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('删除 RSS 源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 禁用 RSS 源
  ///
  /// 对应原项目: disable(rssSource: RssSource)
  Future<void> disable(dynamic rssSource) async {
    try {
      state = state.copyWith(isLoading: true);

      // 设置为禁用
      rssSource.enabled = false;

      // 更新数据库
      appDb.rssSourceDao.update(rssSource);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('禁用 RSS 源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 获取单个 URL
  ///
  /// 对应原项目: getSingleUrl(rssSource: RssSource, onSuccess: (url: String) -> Unit)
  Future<String?> getSingleUrl(dynamic rssSource) async {
    try {
      var sortUrl = rssSource.sortUrl;

      if (sortUrl != null && sortUrl.isNotEmpty) {
        // 检查是否为 JavaScript 代码（对应原项目 Line 52-54）
        if (sortUrl.startsWith('<js>', false) ||
            sortUrl.startsWith('@js:', false)) {
          final jsStr = sortUrl.startsWith('@')
              ? sortUrl.substring(4)
              : sortUrl.substring(4, sortUrl.lastIndexOf('<'));

          // 执行 JavaScript 代码（对应原项目 Line 60-62）
          try {
            final result = rssSource.evalJS(jsStr)?.toString();
            if (result != null && result.isNotEmpty) {
              sortUrl = result;
            }
          } catch (e) {
            print('执行 JS 代码失败: $e');
          }
        }

        // 解析 URL（处理 :: 分隔符）
        if (sortUrl.contains('::')) {
          return sortUrl.split('::')[1];
        } else {
          return sortUrl;
        }
      }

      // 返回源 URL
      return rssSource.sourceUrl;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('获取单个 URL 失败: $e');
      return null;
    }
  }
}

/// RssViewModel Provider
final rssViewModelProvider = StateNotifierProvider<RssViewModel, RssState>(
  (ref) => RssViewModel(),
);
