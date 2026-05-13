/// 书源调试 ViewModel - 对应原 Android 项目的 BookSourceDebugModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/models/debug.dart';

/// 调试日志项
class DebugLogItem {
  final int state; // 1=正常, -1=错误, 1000=完成
  final String message;
  final DateTime timestamp;

  const DebugLogItem({
    required this.state,
    required this.message,
    required this.timestamp,
  });
}

/// 书源调试状态
class BookSourceDebugState {
  final List<DebugLogItem> logs;
  final bool isLoading;
  final String? error;

  const BookSourceDebugState({
    this.logs = const [],
    this.isLoading = false,
    this.error,
  });

  BookSourceDebugState copyWith({
    List<DebugLogItem>? logs,
    bool? isLoading,
    String? error,
  }) {
    return BookSourceDebugState(
      logs: logs ?? this.logs,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

/// 书源调试 Notifier
class BookSourceDebugNotifier extends StateNotifier<BookSourceDebugState> {
  BookSourceDebugNotifier() : super(const BookSourceDebugState());

  /// 初始化调试（对应原项目 viewModel.init Line 50-52）
  Future<void> init(String? bookSourceUrl) async {
    if (bookSourceUrl == null || bookSourceUrl.isEmpty) {
      state = state.copyWith(error: '书源 URL 为空');
      return;
    }

    state = state.copyWith(isLoading: true);

    try {
      // 获取书源
      final bookSource = await appDb.bookSourceDao.getBookSource(bookSourceUrl);
      if (bookSource == null) {
        state = state.copyWith(
          isLoading: false,
          error: '书源不存在: $bookSourceUrl',
        );
        return;
      }

      // 设置 Debug 回调
      Debug.callback = _DebugCallback(this);
      Debug.debugSource = bookSourceUrl;

      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '初始化失败: $e');
    }
  }

  /// 开始调试（对应原项目 startSearch Line 78）
  Future<void> startDebug(String keyword) async {
    final bookSourceUrl = Debug.debugSource;
    if (bookSourceUrl == null) {
      state = state.copyWith(error: '未初始化书源');
      return;
    }

    try {
      final bookSource = await appDb.bookSourceDao.getBookSource(bookSourceUrl);
      if (bookSource == null) {
        state = state.copyWith(error: '书源不存在');
        return;
      }

      // 调用 Debug.startDebugBook（对应原项目 Line 78）
      await Debug.startDebugBook(bookSource, keyword);
    } catch (e) {
      state = state.copyWith(error: '调试失败: $e');
    }
  }

  /// 添加日志项
  void addLog(int logState, String message) {
    final newLog = DebugLogItem(
      state: logState,
      message: message,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(logs: [...state.logs, newLog]);
  }

  /// 清空日志
  void clearLogs() {
    state = state.copyWith(logs: []);
  }
}

/// Debug 回调实现
class _DebugCallback implements Callback {
  final BookSourceDebugNotifier notifier;

  _DebugCallback(this.notifier);

  @override
  void printLog(int state, String msg) {
    notifier.addLog(state, msg);
  }
}

/// Provider
final bookSourceDebugProvider =
    StateNotifierProvider<BookSourceDebugNotifier, BookSourceDebugState>(
      (ref) => BookSourceDebugNotifier(),
    );
