/// 订阅源调试 ViewModel - 对应原项目的 RssSourceDebugModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/models/debug.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss_source_debug_view_model.g.dart';

/// 调试日志项
class DebugLogItem {
  final int state; // 状态码（1=正常，-1=错误，1000=完成）
  final String msg; // 日志消息

  const DebugLogItem({required this.state, required this.msg});
}

/// 订阅源调试状态
class RssSourceDebugState {
  final RssSource? rssSource;
  final List<DebugLogItem> logs;
  final bool isLoading;
  final String? listSrc; // 列表页源码
  final String? contentSrc; // 内容页源码

  /// 该源的全部分类名（来自 sortUrls()，对应原项目只有一个分类时的 ""）
  final List<String> sortNames;

  /// 当前调试第几个分类
  ///
  /// 原项目固定调试 `sortUrls().first`，多分类的源无法调试其它分类，
  /// 只能手动改源才能定位问题。
  final int selectedSortIndex;

  const RssSourceDebugState({
    this.rssSource,
    this.logs = const [],
    this.isLoading = false,
    this.listSrc,
    this.contentSrc,
    this.sortNames = const [],
    this.selectedSortIndex = 0,
  });

  RssSourceDebugState copyWith({
    RssSource? rssSource,
    List<DebugLogItem>? logs,
    bool? isLoading,
    String? listSrc,
    String? contentSrc,
    List<String>? sortNames,
    int? selectedSortIndex,
  }) {
    return RssSourceDebugState(
      rssSource: rssSource ?? this.rssSource,
      logs: logs ?? this.logs,
      isLoading: isLoading ?? this.isLoading,
      listSrc: listSrc ?? this.listSrc,
      contentSrc: contentSrc ?? this.contentSrc,
      sortNames: sortNames ?? this.sortNames,
      selectedSortIndex: selectedSortIndex ?? this.selectedSortIndex,
    );
  }
}

/// 订阅源调试 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。
@Riverpod()
class RssSourceDebugViewModel extends _$RssSourceDebugViewModel {
  /// family 参数：订阅源地址
  late final String _sourceUrl;

  /// 本页的调试回调（用于按 owner 占用/释放全局调试通道）
  late final _DebugCallbackImpl _debugCallback;

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  RssSourceDebugState build(String sourceUrl) {
    _sourceUrl = sourceUrl;
    _debugCallback = _DebugCallbackImpl(this);
    // Notifier 没有可覆写的 dispose，清理逻辑改为注册到 ref 生命周期
    ref.onDispose(() {
      // 取消调试（对应原项目 onCleared -> Debug.cancelDebug(this)）。
      // 必须按 owner 释放：autoDispose 下本页销毁时，可能正有
      // WebSocket / 另一个调试页占用通道，不能把别人的会话一起取消。
      Debug.cancelDebug(destroy: true, owner: _debugCallback);
    });
    return const RssSourceDebugState();
  }

  /// 初始化数据（对应原项目 Line 16-24）
  Future<void> initData() async {
    // 页面可能在 initData 被调用前就已退出（provider autoDispose）
    if (!ref.mounted) return;
    final sourceUrl = _sourceUrl;
    if (sourceUrl.isEmpty) return;

    // 本 ViewModel 使用 autoDispose，切换/返回时会整体释放；
    // 这里仍先重置，避免复用同一 provider 实例时残留上一次的源与结果。
    // 注意 copyWith 用 ?? 合并、无法置 null，这里必须重建 state。
    state = const RssSourceDebugState(isLoading: true);

    try {
      // 从数据库获取 订阅源
      final rssSource = await _appDb.rssSourceDao.getByKey(sourceUrl);
      // 页面可能在 await 期间被关闭（provider autoDispose），
      // 此时再读写 state 会抛 “Cannot use the Ref ... after it has been disposed”
      if (!ref.mounted) return;

      if (rssSource != null) {
        // 一并读出所有分类，供调试页选择要调试哪一个
        final sorts = await RssSourceExtensions.sortUrls(
          rssSource,
          jsExecutor: (js) async =>
              (await rssSource.evalJSAsync(js))?.toString(),
        );
        if (!ref.mounted) return;
        state = state.copyWith(
          rssSource: rssSource,
          sortNames: sorts.map((e) => e.key).toList(),
          selectedSortIndex: 0,
        );
      } else {
        // 源不存在时不能沿用上一次的源，否则会调试到错误的源
        state = const RssSourceDebugState(
          logs: [DebugLogItem(state: -1, msg: '订阅源不存在')],
        );
      }
    } finally {
      // 已 dispose 时 state 不可再访问
      if (ref.mounted) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// 开始调试（对应原项目 Line 30-35）
  ///
  /// [key] 对应上游 `Debug.startDebug(rssSource, key)`：
  /// `分类::url` / 绝对地址 / 关键词，三者分别走分类、正文、搜索调试。
  Future<void> startDebug({String? key}) async {
    // provider 可能已 autoDispose（例如页面已退出但旧回调仍在跑）
    if (!ref.mounted) return;
    final source = state.rssSource;
    if (source == null) return;

    // 占用调试通道（对应上游 Debug.tryAcquireCallback）。
    // 不能再直接赋值 Debug.callback，否则会顶掉正在运行的
    // WebSocket / 其它调试页会话。
    if (!Debug.tryAcquireCallback(_debugCallback)) {
      addLog(-1, '调试通道占用中，请稍后重试');
      if (ref.mounted && state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
      return;
    }

    // 清空日志
    state = state.copyWith(logs: [], isLoading: true);

    try {
      // 开始调试 订阅源（可指定分类 / key）
      await Debug.startDebugRss(
        source,
        sortIndex: state.selectedSortIndex,
        key: key,
      );
    } finally {
      // 调试流程返回即无任务在跑，释放通道（结束态已在 addLog 中释放，
      // 这里兜底，避免某个分支漏了 -1/1000 导致回调长期残留）。
      Debug.cancelDebug(destroy: true, owner: _debugCallback);

      // 兜底：进度条必须收起，不能只依赖 state -1/1000。
      //
      // await 期间页面可能已退出，provider 被 autoDispose；
      // 此时读写 state 会抛 Ref disposed 异常，必须先检查。
      if (ref.mounted && state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// 选择要调试的分类并立即重新调试
  Future<void> selectSort(int index) async {
    if (!ref.mounted) return;
    state = state.copyWith(selectedSortIndex: index);
    await startDebug();
  }

  /// 添加日志项
  void addLog(int stateCode, String msg) {
    // 调试任务可能在页面退出后才回调，此时 provider 已 dispose，
    // 继续访问 state 会崩溃。
    if (!ref.mounted) return;

    // 源码类状态（10=列表源码 / 20=内容源码）：对齐上游
    // RssSourceDebugModel.printLog —— 只存源码，不当成日志项，
    // 否则几十 KB 的 HTML 会插满日志列表、面板无法阅读。
    if (stateCode == 10) {
      state = state.copyWith(listSrc: msg);
      return;
    } else if (stateCode == 20) {
      state = state.copyWith(contentSrc: msg);
      return;
    }

    final newLogs = [...state.logs, DebugLogItem(state: stateCode, msg: msg)];
    state = state.copyWith(logs: newLogs);

    // 如果状态是 -1 或 1000，隐藏加载动画
    if (stateCode == -1 || stateCode == 1000) {
      state = state.copyWith(isLoading: false);
      // 对齐上游 RssSourceDebugModel.printLog：结束态即释放调试通道，
      // 不再等页面销毁。按 owner 释放，避免误取消其它调试会话。
      Debug.cancelDebug(destroy: true, owner: _debugCallback);
    }
  }

  /// 清除所有日志
  void clearLogs() {
    if (!ref.mounted) return;
    state = state.copyWith(logs: []);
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
