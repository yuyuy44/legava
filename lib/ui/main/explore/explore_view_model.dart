/// 发现页 ViewModel - 对应原 Android 项目的 ExploreViewModel.kt
library;

import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';
import 'package:legado_flutter/helpers/source/source_help.dart';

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
class ExploreViewModel extends StateNotifier<ExploreState> {
  StreamSubscription<List<BookSourcePart>>? _exploreSubscription;
  StreamSubscription<List<String>>? _groupsSubscription;

  ExploreViewModel() : super(const ExploreState()) {
    _initGroups();
    _updateExploreData();
  }

  /// 初始化分组数据监听
  ///
  /// 对应原项目 ExploreFragment.initGroupData()
  void _initGroups() {
    _groupsSubscription?.cancel();
    _groupsSubscription = appDb.bookSourceDao.flowExploreGroups().listen((groups) {
      if (!mounted) return;
      state = state.copyWith(groups: groups);
    });
  }

  /// 更新探索数据
  ///
  /// 对应原项目 ExploreFragment.upExploreData()
  void _updateExploreData([String? searchKey]) {
    _exploreSubscription?.cancel();

    Stream<List<BookSourcePart>> stream;

    if (searchKey == null || searchKey.isEmpty) {
      // 无搜索关键字 - 获取所有发现书源
      stream = appDb.bookSourceDao.flowExplore();
    } else if (searchKey.startsWith('group:')) {
      // group: 前缀 - 按分组过滤
      final key = searchKey.substring(6);
      stream = appDb.bookSourceDao.flowGroupExplore(key);
    } else {
      // 特殊关键字过滤
      switch (searchKey) {
        case '启用':
          stream = appDb.bookSourceDao.flowEnabled();
          break;
        case '禁用':
          stream = appDb.bookSourceDao.flowDisabled();
          break;
        case '需要登录':
          stream = appDb.bookSourceDao.flowLogin();
          break;
        case '无分组':
          stream = appDb.bookSourceDao.flowNoGroup();
          break;
        case '启用发现':
          stream = appDb.bookSourceDao.flowEnabledExplore();
          break;
        case '禁用发现':
          stream = appDb.bookSourceDao.flowDisabledExplore();
          break;
        default:
          // 普通关键字搜索
          stream = appDb.bookSourceDao.flowExploreByKey(searchKey);
      }
    }

    _exploreSubscription = stream.listen((sources) {
      if (!mounted) return;
      state = state.copyWith(
        sources: sources,
        isLoading: false,
        expandedIndex: -1,
      );
    }, onError: (e) {
      if (!mounted) return;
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
  Future<void> topSource(BookSourcePart bookSourcePart) async {
    try {
      final minXh = await appDb.bookSourceDao.minOrder;
      await appDb.bookSourceDao.upOrder(
        bookSourceUrl: bookSourcePart.bookSourceUrl,
        customOrder: minXh - 1,
      );
    } catch (e) {
      AppLog().put('置顶书源失败', error: e);
    }
  }

  /// 删除书源
  ///
  /// 对应原项目 ExploreViewModel.deleteSource()
  Future<void> deleteSource(BookSourcePart source) async {
    try {
      await SourceHelp.deleteBookSource(source.bookSourceUrl);
    } catch (e) {
      AppLog().put('删除书源失败', error: e);
    }
  }

  @override
  void dispose() {
    _exploreSubscription?.cancel();
    _groupsSubscription?.cancel();
    super.dispose();
  }
}

/// ExploreViewModel Provider
final exploreViewModelProvider =
    StateNotifierProvider<ExploreViewModel, ExploreState>(
      (ref) => ExploreViewModel(),
    );
