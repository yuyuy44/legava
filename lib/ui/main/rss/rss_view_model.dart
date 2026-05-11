/// RSS ViewModel - 对应原 Android 项目的 RssViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';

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

      // 按 customOrder 排序
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最小 order
      final minOrder = await appDb.rssSourceDao.minOrder;

      if (minOrder == null) {
        state = state.copyWith(error: '无法获取最小 order');
        return;
      }

      final baseOrder = minOrder - 1;

      // 更新每个源的 order
      for (int i = 0; i < sources.length; i++) {
        sources[i].customOrder = baseOrder - i;
        // TODO: 逐个更新（因为没有 updateAll 方法）
        await appDb.rssSourceDao.update(sources[i]);
      }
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

      // 按 customOrder 排序
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最大 order
      final maxOrder = await appDb.rssSourceDao.maxOrder;

      if (maxOrder == null) {
        state = state.copyWith(error: '无法获取最大 order');
        return;
      }

      final baseOrder = maxOrder + 1;

      // 更新每个源的 order
      for (int i = 0; i < sources.length; i++) {
        sources[i].customOrder = baseOrder + i;
        // TODO: 逐个更新（因为没有 updateAll 方法）
        await appDb.rssSourceDao.update(sources[i]);
      }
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

      // TODO: 实现 SourceHelp.deleteRssSources
      // 对应原项目: SourceHelp.deleteRssSources(rssSource.toList())

      print('TODO: 删除 RSS 源，数量: ${rssSources.length}');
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
      await appDb.rssSourceDao.update(rssSource);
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
        // 检查是否为 JavaScript 代码
        if (sortUrl.startsWith('<js>', false) ||
            sortUrl.startsWith('@js:', false)) {
          final jsStr = sortUrl.startsWith('@')
              ? sortUrl.substring(4)
              : sortUrl.substring(4, sortUrl.lastIndexOf('<'));

          // TODO: 执行 JavaScript 代码
          // 对应原项目: runScriptWithContext { rssSource.evalJS(jsStr)?.toString() }
          print('TODO: 执行 JS 代码: $jsStr');

          // final result = ...;
          // if (result != null && result.isNotEmpty) {
          //   sortUrl = result;
          // }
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
