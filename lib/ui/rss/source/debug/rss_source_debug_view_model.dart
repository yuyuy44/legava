/// RSS 源调试 ViewModel - 对应原项目的 RssSourceDebugModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/models/debug.dart';

/// 调试日志项
class DebugLogItem {
  final int state; // 状态码（1=正常，-1=错误，1000=完成）
  final String msg; // 日志消息

  const DebugLogItem({required this.state, required this.msg});
}

/// RSS 源调试状态
class RssSourceDebugState {
  final RssSource? rssSource;
  final List<DebugLogItem> logs;
  final bool isLoading;
  final String? listSrc; // 列表页源码
  final String? contentSrc; // 内容页源码

  const RssSourceDebugState({
    this.rssSource,
    this.logs = const [],
    this.isLoading = false,
    this.listSrc,
    this.contentSrc,
  });

  RssSourceDebugState copyWith({
    RssSource? rssSource,
    List<DebugLogItem>? logs,
    bool? isLoading,
    String? listSrc,
    String? contentSrc,
  }) {
    return RssSourceDebugState(
      rssSource: rssSource ?? this.rssSource,
      logs: logs ?? this.logs,
      isLoading: isLoading ?? this.isLoading,
      listSrc: listSrc ?? this.listSrc,
      contentSrc: contentSrc ?? this.contentSrc,
    );
  }
}

/// RSS 源调试 ViewModel
class RssSourceDebugViewModel extends StateNotifier<RssSourceDebugState> {
  RssSourceDebugViewModel() : super(const RssSourceDebugState());

  /// 初始化数据（对应原项目 Line 16-24）
  Future<void> initData(String? sourceUrl) async {
    if (sourceUrl == null || sourceUrl.isEmpty) return;

    state = state.copyWith(isLoading: true);

    try {
      // 从数据库获取 RSS 源
      final rssSource = await appDb.rssSourceDao.getByKey(sourceUrl);

      if (rssSource != null) {
        state = state.copyWith(rssSource: rssSource);
      }
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 开始调试（对应原项目 Line 30-35）
  Future<void> startDebug() async {
    final source = state.rssSource;
    if (source == null) return;

    // 清空日志
    state = state.copyWith(logs: [], isLoading: true);

    // 设置 Debug 回调
    Debug.callback = _DebugCallbackImpl(this);

    // 开始调试 RSS 源
    await Debug.startDebugRss(source);
  }

  /// 添加日志项
  void addLog(int stateCode, String msg) {
    final newLogs = [...state.logs, DebugLogItem(state: stateCode, msg: msg)];
    state = state.copyWith(logs: newLogs);

    // 更新源码（对应原项目 Line 38-42）
    if (stateCode == 10) {
      state = state.copyWith(listSrc: msg);
    } else if (stateCode == 20) {
      state = state.copyWith(contentSrc: msg);
    }

    // 如果状态是 -1 或 1000，隐藏加载动画
    if (stateCode == -1 || stateCode == 1000) {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 清除所有日志
  void clearLogs() {
    state = state.copyWith(logs: []);
  }

  @override
  void dispose() {
    // 取消调试（对应原项目 Line 45-48）
    Debug.cancelDebug(destroy: true);
    super.dispose();
  }
}

/// Debug 回调实现
class _DebugCallbackImpl implements Callback {
  final RssSourceDebugViewModel viewModel;

  _DebugCallbackImpl(this.viewModel);

  @override
  void printLog(int state, String msg) {
    viewModel.addLog(state, msg);
  }
}

/// RSS 源调试 ViewModel Provider
final rssSourceDebugViewModelProvider =
    StateNotifierProvider<RssSourceDebugViewModel, RssSourceDebugState>(
      (ref) => RssSourceDebugViewModel(),
    );
