/// RSS 源调试 ViewModel - 对应原项目的 RssSourceDebugModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';

/// RSS 源调试状态
class RssSourceDebugState {
  final List<String> logs;
  final String? listSrc;
  final String? contentSrc;
  final bool isLoading;

  const RssSourceDebugState({
    this.logs = const [],
    this.listSrc,
    this.contentSrc,
    this.isLoading = false,
  });

  RssSourceDebugState copyWith({
    List<String>? logs,
    String? listSrc,
    String? contentSrc,
    bool? isLoading,
  }) {
    return RssSourceDebugState(
      logs: logs ?? this.logs,
      listSrc: listSrc ?? this.listSrc,
      contentSrc: contentSrc ?? this.contentSrc,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

/// RSS 源调试 ViewModel
class RssSourceDebugViewModel extends StateNotifier<RssSourceDebugState> {
  RssSource? rssSource;

  RssSourceDebugViewModel() : super(const RssSourceDebugState());

  /// 初始化数据
  Future<void> initData(String? sourceUrl) async {
    if (sourceUrl != null) {
      rssSource = await appDb.rssSourceDao.getByKey(sourceUrl);
    }
  }

  /// 开始调试
  Future<void> startDebug() async {
    final source = rssSource;
    if (source == null) return;

    state = state.copyWith(isLoading: true, logs: []);

    // TODO: 实现 Debug.startDebug
    // Debug.callback = this;
    // await Debug.startDebug(source);

    // 临时实现：添加模拟日志
    await Future.delayed(const Duration(seconds: 1));
    state = state.copyWith(
      isLoading: false,
      logs: [
        '开始调试 RSS 源...',
        '源名称: ${source.sourceName}',
        '源URL: ${source.sourceUrl}',
        '调试完成',
      ],
    );
  }

  /// 添加日志
  void addLog(String log) {
    state = state.copyWith(logs: [...state.logs, log]);
  }

  /// 取消调试
  void cancelDebug() {
    // TODO: 实现 Debug.cancelDebug
    state = state.copyWith(isLoading: false);
  }

  @override
  void dispose() {
    cancelDebug();
    super.dispose();
  }
}

final rssSourceDebugViewModelProvider =
    StateNotifierProvider<RssSourceDebugViewModel, RssSourceDebugState>((ref) {
      return RssSourceDebugViewModel();
    });
