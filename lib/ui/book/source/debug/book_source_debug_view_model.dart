import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/models/debug.dart';

/// 书源调试状态
class BookSourceDebugState {
  final BookSource? bookSource;
  final List<String> logs;
  final bool isLoading;
  final String? searchSrc;
  final String? bookSrc;
  final String? tocSrc;
  final String? contentSrc;

  const BookSourceDebugState({
    this.bookSource,
    this.logs = const [],
    this.isLoading = false,
    this.searchSrc,
    this.bookSrc,
    this.tocSrc,
    this.contentSrc,
  });

  BookSourceDebugState copyWith({
    BookSource? bookSource,
    List<String>? logs,
    bool? isLoading,
    String? searchSrc,
    String? bookSrc,
    String? tocSrc,
    String? contentSrc,
  }) {
    return BookSourceDebugState(
      bookSource: bookSource ?? this.bookSource,
      logs: logs ?? this.logs,
      isLoading: isLoading ?? this.isLoading,
      searchSrc: searchSrc ?? this.searchSrc,
      bookSrc: bookSrc ?? this.bookSrc,
      tocSrc: tocSrc ?? this.tocSrc,
      contentSrc: contentSrc ?? this.contentSrc,
    );
  }
}

/// 书源调试 Notifier - 对应原 Android 项目的 BookSourceDebugModel.kt
///
/// TODO: 需要实现完整的书源调试逻辑
class BookSourceDebugViewModel extends StateNotifier<BookSourceDebugState>
    implements Callback {
  BookSourceDebugViewModel() : super(const BookSourceDebugState());

  /// 初始化（对应原项目 init 方法）
  Future<void> init(String? sourceUrl) async {
    if (sourceUrl == null) return;

    state = state.copyWith(isLoading: true);

    try {
      // 从数据库获取书源（对应原项目 Line 23）
      final source = await appDb.bookSourceDao.getBookSource(sourceUrl);

      if (!mounted) return;

      state = state.copyWith(bookSource: source, isLoading: false);
    } catch (e) {
      if (!mounted) return;

      state = state.copyWith(isLoading: false);
      // TODO: 错误处理
    }
  }

  /// 开始调试（对应原项目 startDebug 方法）
  Future<void> startDebug(String key) async {
    final source = state.bookSource;
    if (source == null) return;

    state = state.copyWith(isLoading: true);

    try {
      // 设置回调（对应原项目 Line 36）
      Debug.callback = this;

      // TODO: 调用 Debug.startDebug
      // Debug.startDebug(this, source, key);

      print('开始调试书源: ${source.bookSourceName}, key: $key');
    } catch (e) {
      // TODO: 错误处理
    }
  }

  /// 打印日志（对应原项目 printLog 方法，Line 45-53）
  @override
  void printLog(int state, String msg) {
    // 根据状态码处理不同的调试阶段
    switch (state) {
      case 10:
        // 搜索阶段
        this.state = this.state.copyWith(searchSrc: msg);
        break;
      case 20:
        // 书籍列表阶段
        this.state = this.state.copyWith(bookSrc: msg);
        break;
      case 30:
        // 目录阶段
        this.state = this.state.copyWith(tocSrc: msg);
        break;
      case 40:
        // 正文阶段
        this.state = this.state.copyWith(contentSrc: msg);
        break;
      default:
        // 其他日志添加到列表
        final logs = List<String>.from(this.state.logs);
        logs.add(msg);
        this.state = this.state.copyWith(logs: logs);
    }
  }

  /// 取消调试（对应原项目 onCleared 方法，Line 55-58）
  void cancelDebug() {
    // TODO: 调用 Debug.cancelDebug(true)
    // Debug.cancelDebug(true);
  }

  @override
  void dispose() {
    cancelDebug();
    super.dispose();
  }
}

final bookSourceDebugViewModelProvider =
    StateNotifierProvider<BookSourceDebugViewModel, BookSourceDebugState>(
      (ref) => BookSourceDebugViewModel(),
    );
