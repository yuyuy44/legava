/// 书源登录 ViewModel - 对应原 Android 项目的 SourceLoginViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';

/// 书源登录状态
class SourceLoginState {
  final dynamic source; // TODO: 使用 BaseSource 类型（需要创建该实体）
  final Map<String, String> headerMap;
  final bool isLoading;
  final String? error;

  const SourceLoginState({
    this.source,
    this.headerMap = const {},
    this.isLoading = false,
    this.error,
  });

  SourceLoginState copyWith({
    dynamic source, // TODO: 使用 BaseSource 类型
    Map<String, String>? headerMap,
    bool? isLoading,
    String? error,
  }) {
    return SourceLoginState(
      source: source ?? this.source,
      headerMap: headerMap ?? this.headerMap,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 书源登录 ViewModel
class SourceLoginViewModel extends StateNotifier<SourceLoginState> {
  SourceLoginViewModel() : super(const SourceLoginState());

  /// 初始化数据
  ///
  /// 对应原项目: initData(intent, success, error)
  Future<void> initData({required String key, required String type}) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      dynamic source; // TODO: 使用 BaseSource 类型

      // 根据类型获取对应的书源
      switch (type) {
        case 'bookSource':
          source = await appDb.bookSourceDao.getBookSource(key);
          break;
        case 'rssSource':
          source = await appDb.rssSourceDao.getByKey(key);
          break;
        case 'httpTts':
          final id = int.tryParse(key);
          if (id != null) {
            source = await appDb.httpTTSDao.get(id);
          }
          break;
        default:
          throw Exception('未知的书源类型: $type');
      }

      if (source == null) {
        state = state.copyWith(isLoading: false, error: '未找到书源');
        return;
      }

      // TODO: 实现 runScriptWithContext 获取 headerMap
      // 原项目使用 Rhino JS 引擎执行书源的 getHeaderMap(true)
      final headerMap = <String, String>{};

      state = state.copyWith(
        source: source,
        headerMap: headerMap,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      print('登录 UI 初始化失败: $e');
    }
  }
}

/// SourceLoginViewModel Provider
final sourceLoginViewModelProvider =
    StateNotifierProvider<SourceLoginViewModel, SourceLoginState>(
      (ref) => SourceLoginViewModel(),
    );
