/// 发现页 ViewModel - 对应原 Android 项目的 ExploreViewModel.kt
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/helpers/source/source_help.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'explore_view_model.g.dart';

/// 发现页状态
class ExploreState {
  final bool isLoading;
  final String? error;
  final List<BookSourcePart> sources;
  final List<String> groups;
  final String? searchKey;
  final int expandedIndex;

  const ExploreState({
    this.isLoading = false,
    this.error,
    this.sources = const [],
    this.groups = const [],
    this.searchKey,
    this.expandedIndex = -1,
  });

  ExploreState copyWith({
    bool? isLoading,
    String? error,
    List<BookSourcePart>? sources,
    List<String>? groups,
    String? searchKey,
    bool clearSearchKey = false,
    int? expandedIndex,
  }) {
    return ExploreState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      sources: sources ?? this.sources,
      groups: groups ?? this.groups,
      searchKey: clearSearchKey ? null : (searchKey ?? this.searchKey),
      expandedIndex: expandedIndex ?? this.expandedIndex,
    );
  }
}

/// 发现页 ViewModel
///
/// 对应原项目 ExploreViewModel + ExploreFragment 中的数据逻辑
@Riverpod(keepAlive: true)
class ExploreViewModel extends _$ExploreViewModel {

  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  StreamSubscription<List<BookSourcePart>>? _exploreSubscription;
  StreamSubscription<List<String>>? _groupsSubscription;

  @override
  ExploreState build() {
    // 初始化逻辑原本在构造函数里；Notifier 在 build() 期间不允许读写 state，
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）
    unawaited(Future.microtask(() {
      _initGroups();
      _updateExploreData();
    }));

    ref.onDispose(() {
      unawaited(_exploreSubscription?.cancel());
      unawaited(_groupsSubscription?.cancel());
    });
    return const ExploreState();

  }

  /// 初始化分组数据监听
  ///
  /// 对应原项目 ExploreFragment.initGroupData()
  void _initGroups() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = _appDb.bookSourceDao.flowExploreGroups().listen((groups) {
      if (!ref.mounted) return;
      state = state.copyWith(groups: groups);
    });
  }

  /// 更新探索数据
  ///
  /// 对应原项目 ExploreFragment.upExploreData()
  void _updateExploreData([String? searchKey]) {
    unawaited(_exploreSubscription?.cancel());

    Stream<List<BookSourcePart>> stream;

    if (searchKey == null || searchKey.isEmpty) {
      // 无搜索关键字 - 获取所有发现书源
      stream = _appDb.bookSourceDao.flowExplore();
    } else if (searchKey.startsWith('group:')) {
      // group: 前缀 - 按分组过滤
      final key = searchKey.substring(6);
      stream = _appDb.bookSourceDao.flowGroupExplore(key);
    } else {
      // 普通关键字搜索
      stream = _appDb.bookSourceDao.flowExploreByKey(searchKey);
    }

    _exploreSubscription = stream.listen((sources) {
      if (!ref.mounted) return;
      state = state.copyWith(
        sources: sources,
        isLoading: false,
        expandedIndex: -1,
      );
    }, onError: (e) {
      if (!ref.mounted) return;
      state = state.copyWith(error: e.toString(), isLoading: false);
    });
  }

  /// 搜索/过滤书源
  ///
  /// 对应原项目 ExploreFragment.upExploreData(searchKey)
  void search(String? searchKey) {
    state = state.copyWith(
      searchKey: searchKey,
      clearSearchKey: searchKey == null,
      isLoading: true,
    );
    _updateExploreData(searchKey);
  }

  /// 展开/折叠书源
  ///
  /// 对应原项目 ExploreAdapter.registerListener 中 llTitle.onClick
  void toggleExpand(int index) {
    final oldIndex = state.expandedIndex;
    if (oldIndex == index) {
      // 折叠当前项
      state = state.copyWith(expandedIndex: -1);
    } else {
      // 展开新项
      state = state.copyWith(expandedIndex: index);
    }
  }

  /// 折叠所有
  ///
  /// 对应原项目 ExploreAdapter.compressExplore()
  bool compressExplore() {
    if (state.expandedIndex < 0) return false;
    state = state.copyWith(expandedIndex: -1);
    return true;
  }

  /// 置顶书源
  ///
  /// 对应原项目 ExploreViewModel.topSource()
  ///
  /// 原项目使用 `execute {}` 自动捕获异常并调用 `printOnDebug()`，
  /// **不**调用 `AppLog.put`。Flutter 端通过 try/catch 静默处理，仅 DEBUG
  /// 模式下输出调试信息，对齐原项目行为。
  Future<void> topSource(BookSourcePart bookSourcePart) async {
    try {
      final minXh = await _appDb.bookSourceDao.minOrder;
      await _appDb.bookSourceDao.upOrder(
        bookSourceUrl: bookSourcePart.bookSourceUrl,
        customOrder: minXh - 1,
      );
    } catch (e, stackTrace) {
      // 对应原项目 Coroutine.executeInternal catch { e.printOnDebug() }
      if (kDebugMode) {
        debugPrint('置顶书源失败: $e\n$stackTrace');
      }
    }
  }

  /// 删除书源
  ///
  /// 对应原项目 ExploreViewModel.deleteSource()
  ///
  /// 原项目使用 `execute {}` 自动捕获异常并调用 `printOnDebug()`，
  /// **不**调用 `AppLog.put`。Flutter 端通过 try/catch 静默处理，仅 DEBUG
  /// 模式下输出调试信息，对齐原项目行为。
  Future<void> deleteSource(BookSourcePart source) async {
    try {
      await SourceHelp.deleteBookSource(source.bookSourceUrl);
    } catch (e, stackTrace) {
      // 对应原项目 Coroutine.executeInternal catch { e.printOnDebug() }
      if (kDebugMode) {
        debugPrint('删除书源失败: $e\n$stackTrace');
      }
    }
  }

}


