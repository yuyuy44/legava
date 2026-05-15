/// 发现页 ViewModel - 对应原 Android 项目的 ExploreViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legado_flutter/helpers/source/source_help.dart'; // SourceHelp

/// 发现页状态
class ExploreState {
  final bool isLoading;
  final String? error;
  final List<BookSourcePart> sources; // 书源列表

  const ExploreState({
    this.isLoading = false,
    this.error,
    this.sources = const [],
  });

  ExploreState copyWith({
    bool? isLoading,
    String? error,
    List<BookSourcePart>? sources,
  }) {
    return ExploreState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      sources: sources ?? this.sources,
    );
  }
}

/// 发现页 ViewModel
class ExploreViewModel extends StateNotifier<ExploreState> {
  ExploreViewModel() : super(const ExploreState()) {
    // 初始化时加载书源列表
    loadSources();
  }

  /// 加载书源列表
  ///
  /// 对应原项目: upExploreData()
  Future<void> loadSources() async {
    try {
      state = state.copyWith(isLoading: true);

      // 获取有发现功能的书源（对应原项目 Line 149: appDb.bookSourceDao.flowExplore()）
      final sources = await appDb.bookSourceDao.flowExplore();

      state = state.copyWith(sources: sources, isLoading: false);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
      print('加载书源列表失败: $e');
    }
  }

  /// 置顶书源
  ///
  /// 对应原项目: topSource(bookSource: BookSourcePart)
  Future<void> topSource(dynamic bookSource) async {
    try {
      state = state.copyWith(isLoading: true);

      // 获取最小 order
      final minXh = await appDb.bookSourceDao.minOrder;

      if (minXh == null) {
        state = state.copyWith(error: '无法获取最小 order');
        return;
      }

      // 更新自定义 order
      bookSource.customOrder = minXh - 1;

      // 保存到数据库（对应原项目 Line 76-80: appDb.bookSourceDao.upOrder）
      await appDb.bookSourceDao.upOrder(
        bookSource.bookSourceUrl,
        bookSource.customOrder,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('置顶书源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 删除书源
  ///
  /// 对应原项目: deleteSource(source: BookSourcePart)
  Future<void> deleteSource(dynamic source) async {
    try {
      state = state.copyWith(isLoading: true);

      final key = source.bookSourceUrl;

      // 删除书源（对应原项目 SourceHelp.deleteBookSource Line 87-90）
      await SourceHelp.deleteBookSource(key);
    } catch (e) {
      state = state.copyWith(error: e.toString());
      print('删除书源失败: $e');
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }
}

/// ExploreViewModel Provider
final exploreViewModelProvider =
    StateNotifierProvider<ExploreViewModel, ExploreState>(
      (ref) => ExploreViewModel(),
    );
