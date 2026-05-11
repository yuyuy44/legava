/// 发现页 ViewModel - 对应原 Android 项目的 ExploreViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';

/// 发现页状态
class ExploreState {
  final bool isLoading;
  final String? error;

  const ExploreState({this.isLoading = false, this.error});

  ExploreState copyWith({bool? isLoading, String? error}) {
    return ExploreState(isLoading: isLoading ?? this.isLoading, error: error);
  }
}

/// 发现页 ViewModel
class ExploreViewModel extends StateNotifier<ExploreState> {
  ExploreViewModel() : super(const ExploreState());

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

      // 保存到数据库
      // TODO: 确认 upOrder 方法的正确签名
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

      // TODO: 实现 SourceHelp.deleteBookSource
      // 对应原项目: SourceHelp.deleteBookSource(source.bookSourceUrl)

      print('TODO: 删除书源: ${source.bookSourceUrl}');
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
