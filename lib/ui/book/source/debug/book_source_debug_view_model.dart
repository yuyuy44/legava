/// 书源调试 ViewModel - 对应原 Android 项目的 BookSourceDebugModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/rule/explore_kind.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'book_source_debug_view_model.g.dart';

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
///
/// 没有 `error` 字段：对齐原项目，调试页的错误要么作为日志条目进入
/// 列表（adapter.addItem），要么由 startDebug 的失败回调弹 Toast，
/// 页面上不存在整页错误提示。
class BookSourceDebugState {
  final List<DebugLogItem> logs;
  final bool isLoading;

  /// 当前书源
  final BookSource? bookSource;

  /// 搜索源码（对应原项目 searchSrc，state=10 时存储）
  final String searchSrc;

  /// 详情源码（对应原项目 bookSrc，state=20 时存储）
  final String bookSrc;

  /// 目录源码（对应原项目 tocSrc，state=30 时存储）
  final String tocSrc;

  /// 正文源码（对应原项目 contentSrc，state=40 时存储）
  final String contentSrc;

  /// 发现分类列表
  final List<ExploreKind> exploreKinds;

  /// 当前选中的发现分类索引
  final int selectedExploreIndex;

  const BookSourceDebugState({
    this.logs = const [],
    this.isLoading = false,
    this.bookSource,
    this.searchSrc = '',
    this.bookSrc = '',
    this.tocSrc = '',
    this.contentSrc = '',
    this.exploreKinds = const [],
    this.selectedExploreIndex = 0,
  });

  BookSourceDebugState copyWith({
    List<DebugLogItem>? logs,
    bool? isLoading,
    BookSource? bookSource,
    String? searchSrc,
    String? bookSrc,
    String? tocSrc,
    String? contentSrc,
    List<ExploreKind>? exploreKinds,
    int? selectedExploreIndex,
  }) {
    return BookSourceDebugState(
      logs: logs ?? this.logs,
      isLoading: isLoading ?? this.isLoading,
      bookSource: bookSource ?? this.bookSource,
      searchSrc: searchSrc ?? this.searchSrc,
      bookSrc: bookSrc ?? this.bookSrc,
      tocSrc: tocSrc ?? this.tocSrc,
      contentSrc: contentSrc ?? this.contentSrc,
      exploreKinds: exploreKinds ?? this.exploreKinds,
      selectedExploreIndex: selectedExploreIndex ?? this.selectedExploreIndex,
    );
  }
}

/// 书源调试 Notifier
///
/// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
/// 调试 B 源不会再串出 A 源的日志与源码。
/// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。
@Riverpod()
class BookSourceDebugNotifier extends _$BookSourceDebugNotifier {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);

  /// family 参数：被调试的书源地址
  late final String? _bookSourceUrl;

  /// 本页的调试回调（用于按 owner 占用/释放全局调试通道）
  late final _DebugCallback _debugCallback;

  @override
  BookSourceDebugState build(String? bookSourceUrl) {
    _bookSourceUrl = bookSourceUrl;
    _debugCallback = _DebugCallback(this);
    // Notifier 没有可覆写的 dispose，清理逻辑改为注册到 ref 生命周期
    ref.onDispose(() {
      // 对应原项目 onCleared 中 Debug.cancelDebug(this)
      Debug.cancelDebug(destroy: true, owner: _debugCallback);
    });
    return const BookSourceDebugState();
  }

  /// 初始化调试（对应原项目 viewModel.init Line 50-52）
  Future<BookSource?> init() async {
    // 页面可能在 init 被调用前就已退出（provider autoDispose）
    if (!ref.mounted) return null;
    final bookSourceUrl = _bookSourceUrl;
    if (bookSourceUrl == null || bookSourceUrl.isEmpty) {
      // 对齐上游：init 失败不占整页提示，错误进日志列表
      //（上游 init 失败仅 printOnDebug，真正的报错在 startDebug 的 Toast）
      addLog(-1, AppI18n.t('book_source_url_empty'));
      return null;
    }

    // 先整体重置，再进入加载态。
    //
    // 本 Notifier 使用 autoDispose，切换/返回时会整体释放；这里仍先重置，
    // 避免复用同一 provider 实例时残留上一次的源与结果。
    state = const BookSourceDebugState(isLoading: true);

    try {
      // 获取书源
      final bookSource = await _appDb.bookSourceDao.getBookSource(
        bookSourceUrl,
      );
      // 页面可能在 await 期间被关闭，provider 已 dispose，
      // 此时再读写 state 会抛 Ref disposed 异常。
      if (!ref.mounted) return null;
      if (bookSource == null) {
        // 错误进日志列表，不整页提示（addLog 同时会收起加载态）
        addLog(
          -1,
          AppI18n.tFormat('book_source_not_exist_arg', [bookSourceUrl]),
        );
        return null;
      }

      // 调试回调在 startDebug 时按 owner 获取（对齐上游
      // BookSourceDebugModel.startDebug 中的 tryAcquireCallback），
      // 不在 init 阶段占用全局调试通道。
      state = state.copyWith(isLoading: false, bookSource: bookSource);
      return bookSource;
    } catch (e) {
      if (!ref.mounted) return null;
      addLog(-1, AppI18n.tFormat('init_failed_arg', [e]));
      return null;
    }
  }

  /// 加载发现分类（对应原项目 initExploreKinds Line 125-156）
  ///
  /// 返回 true 表示发生错误（对应原项目 ERROR 分支或 catch 分支），
  /// 调用方可据此关闭帮助视图并清除搜索框焦点。
  Future<bool> loadExploreKinds() async {
    if (!ref.mounted) return false;
    final bookSource = state.bookSource;
    if (bookSource == null) return false;

    try {
      final kinds = await bookSource.exploreKinds();
      if (!ref.mounted) return false;
      // 过滤掉 url 为空的分类
      final filteredKinds = kinds
          .where((k) => k.url != null && k.url!.isNotEmpty)
          .toList();

      if (filteredKinds.isNotEmpty) {
        final first = filteredKinds.first;
        if (first.title.startsWith('ERROR:')) {
          // 获取发现出错，添加日志（对应原项目 adapter.addItem("获取发现出错\n${it.url}")）
          addLog(-1, AppI18n.tFormat('get_explore_error_arg', [first.url]));
          if (!ref.mounted) return false;
          state = state.copyWith(exploreKinds: filteredKinds);
          return true; // 发生错误
        }
      }

      state = state.copyWith(exploreKinds: filteredKinds);
      return false;
    } catch (e) {
      // 对应原项目 catch (e: NullPointerException) 分支
      addLog(-1, AppI18n.tFormat('get_explore_json_error_arg', [e]));
      return true; // 发生错误
    }
  }

  /// 刷新发现分类缓存（对应原项目 menu_refresh_explore）
  ///
  /// 返回 true 表示加载发现分类时发生错误。
  Future<bool> refreshExploreKinds() async {
    if (!ref.mounted) return false;
    final bookSource = state.bookSource;
    if (bookSource == null) return false;

    try {
      await bookSource.clearExploreKindsCache();
      if (!ref.mounted) return false;
      // 对应原项目 adapter.clearItems()
      clearLogs();
      state = state.copyWith(exploreKinds: [], selectedExploreIndex: 0);
      return await loadExploreKinds();
    } catch (e) {
      addLog(-1, AppI18n.tFormat('refresh_explore_category_failed_arg', [e]));
      return true;
    }
  }

  /// 选择发现分类
  void selectExploreKind(int index) {
    if (!ref.mounted) return;
    state = state.copyWith(selectedExploreIndex: index);
  }

  /// 获取当前选中的发现分类文本（格式: title::url）
  String? getExploreKindText() {
    if (!ref.mounted) return null;
    final kinds = state.exploreKinds;
    final index = state.selectedExploreIndex;
    if (kinds.isEmpty || index >= kinds.length) return null;
    final kind = kinds[index];
    return '${kind.title}::${kind.url}';
  }

  /// 获取发现分类标题列表（用于长按选择）
  List<String> getExploreKindTitles() {
    if (!ref.mounted) return const [];
    return state.exploreKinds.map((k) => k.title).toList();
  }

  /// 开始调试（对应原项目 BookSourceDebugModel.startDebug Line 34-43）
  ///
  /// [start] 回调在调试开始时调用（对应原项目 onStart，用于显示加载状态）。
  /// [error] 回调在书源获取失败或调试异常时调用（对应原项目 onError），
  /// 参数为要提示的文案——原项目 Activity 取 `error.localizedMessage`
  /// 弹 Toast（兜底「调试失败」）。
  Future<void> startDebug(
    String keyword, {
    void Function()? start,
    void Function(String message)? error,
  }) async {
    // provider 可能已 autoDispose（页面已退出但旧回调仍在跑）
    if (!ref.mounted) return;
    final bookSourceUrl = _bookSourceUrl;
    if (bookSourceUrl == null || bookSourceUrl.isEmpty) {
      // 对应原项目 onError
      error?.call(AppI18n.t('no_book_source_loaded'));
      return;
    }

    // 占用调试通道（对应上游 Debug.tryAcquireCallback）。
    // 不能再直接赋值 Debug.callback，否则会顶掉正在运行的
    // WebSocket / 其它调试页会话。
    if (!Debug.tryAcquireCallback(_debugCallback)) {
      // 对应上游 check() 抛异常 → onError → Toast，错误只弹提示不进日志
      error?.call('调试通道占用中，请稍后重试');
      if (ref.mounted && state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
      return;
    }
    Debug.debugSource = bookSourceUrl;

    try {
      final bookSource = await _appDb.bookSourceDao.getBookSource(
        bookSourceUrl,
      );
      // 页面可能在 await 期间被关闭，provider 已 dispose
      if (!ref.mounted) return;
      if (bookSource == null) {
        // 对应原项目 bookSource!! 抛出 NPE 触发 onError（Toast 提示）
        error?.call(AppI18n.t('no_book_source_loaded'));
        return;
      }

      // 清空之前的源码
      state = state.copyWith(
        searchSrc: '',
        bookSrc: '',
        tocSrc: '',
        contentSrc: '',
      );

      // 调用 start 回调（对应原项目 onStart，显示加载状态）
      start?.call();

      // 调用 Debug.startDebugBook（对应原项目 Line 78）
      await Debug.startDebugBook(bookSource, keyword);

      // 兜底：调试流程已返回就说明没有任务在跑，进度条必须收起。
      // 正常路径由 state -1/1000 收起；万一某个分支漏了结束态，
      // 这里保证不会出现「日志已打完但一直转圈」。
      if (ref.mounted && state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      // 对应原项目 catch -> Debug.cancelDebug(this)
      Debug.cancelDebug(destroy: true, owner: _debugCallback);
      if (!ref.mounted) return;
      // 对应原项目 onError：错误经 Toast 提示，不占整页
      error?.call(AppI18n.tFormat('debug_failed_arg', [e]));
      state = state.copyWith(isLoading: false);
    } finally {
      // 调试流程返回即无任务在跑（Dart 版 startDebugBook 会 await 全部步骤），
      // 释放通道；正常结束态在 _DebugCallback.printLog 中已释放，这里是兜底。
      Debug.cancelDebug(destroy: true, owner: _debugCallback);
    }
  }

  /// 添加日志项
  ///
  /// 对应原项目 BookSourceDebugActivity Line 53-60:
  /// 当 state == -1（错误）或 state == 1000（完成）时，隐藏加载状态。
  void addLog(int logState, String message) {
    // 调试任务可能在页面退出后才回调，此时 provider 已 dispose，
    // 继续访问 state 会崩溃。
    if (!ref.mounted) return;
    final newLog = DebugLogItem(
      state: logState,
      message: message,
      timestamp: DateTime.now(),
    );
    // 对应原项目: if (state == -1 || state == 1000) { binding.rotateLoading.gone() }
    final isLoading = !(logState == -1 || logState == 1000) && state.isLoading;
    state = state.copyWith(logs: [...state.logs, newLog], isLoading: isLoading);
  }

  /// 设置加载状态（对应原项目 binding.rotateLoading.visible()/gone()）
  void setLoading(bool loading) {
    if (!ref.mounted) return;
    state = state.copyWith(isLoading: loading);
  }

  /// 存储源码（对应原项目 printLog 中 state 10/20/30/40 的处理）
  void _storeSource(int logState, String msg) {
    if (!ref.mounted) return;
    switch (logState) {
      case 10:
        state = state.copyWith(searchSrc: msg);
        break;
      case 20:
        state = state.copyWith(bookSrc: msg);
        break;
      case 30:
        state = state.copyWith(tocSrc: msg);
        break;
      case 40:
        state = state.copyWith(contentSrc: msg);
        break;
    }
  }

  /// 清空日志
  void clearLogs() {
    if (!ref.mounted) return;
    state = state.copyWith(logs: []);
  }
}

/// Debug 回调实现
class _DebugCallback implements Callback {
  final BookSourceDebugNotifier notifier;

  _DebugCallback(this.notifier);

  @override
  void printLog(int state, String msg) {
    // 对应原项目 BookSourceDebugModel.printLog
    // state 10/20/30/40 时存储源码，不添加到日志
    if (state == 10 || state == 20 || state == 30 || state == 40) {
      notifier._storeSource(state, msg);
    } else {
      notifier.addLog(state, msg);
      // 对齐上游：结束态（-1/1000）立即释放调试通道，而不是等页面销毁
      if (state == -1 || state == 1000) {
        Debug.cancelDebug(destroy: true, owner: this);
      }
    }
  }
}
