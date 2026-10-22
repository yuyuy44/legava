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

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  RssSourceDebugState build(String sourceUrl) {
    _sourceUrl = sourceUrl;
    // Notifier 没有可覆写的 dispose，清理逻辑改为注册到 ref 生命周期
    ref.onDispose(() {
      // 取消调试（对应原项目 Line 45-48）
      Debug.cancelDebug(destroy: true);
    });
    return const RssSourceDebugState();
  }

  /// 初始化数据（对应原项目 Line 16-24）
  Future<void> initData() async {
    final sourceUrl = _sourceUrl;
    if (sourceUrl.isEmpty) return;

    // 本 ViewModel 带 keepAlive，切换到另一个源调试时会残留上一次的源与结果，
    // 表现为「调试 B 源却显示 A 源的调试结果」。故先整体重置。
    // 注意 copyWith 用 ?? 合并、无法置 null，这里必须重建 state。
    state = const RssSourceDebugState(isLoading: true);

    try {
      // 从数据库获取 订阅源
      final rssSource = await _appDb.rssSourceDao.getByKey(sourceUrl);

      if (rssSource != null) {
        // 一并读出所有分类，供调试页选择要调试哪一个
        final sorts = await RssSourceExtensions.sortUrls(
          rssSource,
          jsExecutor: (js) async => (await rssSource.evalJSAsync(js))?.toString(),
        );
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
      state = state.copyWith(isLoading: false);
    }
  }

  /// 开始调试（对应原项目 Line 30-35）
  ///
  /// [key] 对应上游 `Debug.startDebug(rssSource, key)`：
  /// `分类::url` / 绝对地址 / 关键词，三者分别走分类、正文、搜索调试。
  Future<void> startDebug({String? key}) async {
    final source = state.rssSource;
    if (source == null) return;

    // 清空日志
    state = state.copyWith(logs: [], isLoading: true);

    // 设置 Debug 回调
    Debug.callback = _DebugCallbackImpl(this);

    try {
      // 开始调试 订阅源（可指定分类 / key）
      await Debug.startDebugRss(
        source,
        sortIndex: state.selectedSortIndex,
        key: key,
      );
    } finally {
      // 兜底：调试流程返回即无任务在跑，进度条必须收起，
      // 不能只依赖 state -1/1000（漏一个分支就会一直转圈）。
      if (state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// 选择要调试的分类并立即重新调试
  Future<void> selectSort(int index) async {
    state = state.copyWith(selectedSortIndex: index);
    await startDebug();
  }

  /// 添加日志项
  void addLog(int stateCode, String msg) {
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
    }
  }

  /// 清除所有日志
  void clearLogs() {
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


