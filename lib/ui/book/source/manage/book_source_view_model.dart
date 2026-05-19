import 'dart:convert'; // JsonEncoder
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';
import 'package:legado_flutter/constants/app_log.dart';

/// 书源排序方式（对应原项目 BookSourceSort）
enum BookSourceSort {
  defaultSort, // 手动排序（customOrder）
  name, // 名称
  url, // URL
  weight, // 权重（自动排序）
  update, // 更新时间
  enable, // 启用状态
  respond, // 响应时间
}

/// 书源管理状态
class BookSourceManageState {
  final List<BookSourcePart> sources;
  final List<BookSourcePart> selectedSources;
  final bool isLoading;
  final String? error;
  final String searchKey; // 搜索关键字（对应原项目 searchView.query）
  final BookSourceSort sortType; // 排序方式（对应原项目 sort）
  final bool sortAscending; // 排序方向（对应原项目 sortAscending）
  final bool showSourceHost; // 是否显示主机名（对应原项目 showSourceHost）
  final bool isMultiSelectMode; // 是否处于多选模式

  const BookSourceManageState({
    this.sources = const [],
    this.selectedSources = const [],
    this.isLoading = false,
    this.error,
    this.searchKey = '',
    this.sortType = BookSourceSort.defaultSort,
    this.sortAscending = true,
    this.showSourceHost = false,
    this.isMultiSelectMode = false,
  });

  BookSourceManageState copyWith({
    List<BookSourcePart>? sources,
    List<BookSourcePart>? selectedSources,
    bool? isLoading,
    String? error,
    String? searchKey,
    BookSourceSort? sortType,
    bool? sortAscending,
    bool? showSourceHost,
    bool? isMultiSelectMode,
  }) {
    return BookSourceManageState(
      sources: sources ?? this.sources,
      selectedSources: selectedSources ?? this.selectedSources,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      searchKey: searchKey ?? this.searchKey,
      sortType: sortType ?? this.sortType,
      sortAscending: sortAscending ?? this.sortAscending,
      showSourceHost: showSourceHost ?? this.showSourceHost,
      isMultiSelectMode: isMultiSelectMode ?? this.isMultiSelectMode,
    );
  }
}

/// 书源管理 Notifier（对应原项目 BookSourceViewModel）
class BookSourceManageNotifier extends StateNotifier<BookSourceManageState> {
  final _bookSourceDao = appDb.bookSourceDao;

  BookSourceManageNotifier() : super(const BookSourceManageState()) {
    _loadSources();
  }

  /// 加载书源列表
  Future<void> _loadSources() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // 根据搜索关键字查询（对应原项目 upBookSource Line 293-318）
      final sources = state.searchKey.isEmpty
          ? await _bookSourceDao.getAllPart()
          : await _bookSourceDao.flowSearch(state.searchKey).first;

      if (!mounted) return;

      state = state.copyWith(sources: sources, isLoading: false);
    } catch (e) {
      if (!mounted) return;

      state = state.copyWith(isLoading: false, error: '加载书源失败: $e');
      print('BookSourceManage: 加载书源失败');
    }
  }

  /// 设置搜索关键字并重新加载（对应原项目 onQueryTextChange Line 698-703）
  Future<void> setSearchKey(String key) async {
    state = state.copyWith(searchKey: key);
    await _loadSources();
  }

  /// 重新加载书源列表（公共方法，用于外部调用）
  Future<void> reloadSources() async {
    await _loadSources();
  }

  /// 置顶书源（对应原项目 topSource）
  Future<void> topSource(List<BookSourcePart> sources) async {
    try {
      // 获取当前最小排序号
      final minOrder = await _bookSourceDao.getMinOrder();

      // 为每个书源分配新的排序号（递减）
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i];
        final newOrder = minOrder - i - 1;
        await _bookSourceDao.upOrderBookSource(
          bookSourceUrl: source.bookSourceUrl,
          customOrder: newOrder,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 置顶书源失败');
    }
  }

  /// 置底书源（对应原项目 bottomSource）
  Future<void> bottomSource(List<BookSourcePart> sources) async {
    try {
      // 获取当前最大排序号
      final maxOrder = await _bookSourceDao.getMaxOrder();

      // 为每个书源分配新的排序号（递增）
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i];
        final newOrder = maxOrder + i + 1;
        await _bookSourceDao.upOrderBookSource(
          bookSourceUrl: source.bookSourceUrl,
          customOrder: newOrder,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 置底书源失败');
    }
  }

  /// 删除书源（对应原项目 del）
  Future<void> deleteSources(List<BookSourcePart> sources) async {
    try {
      // 使用 DAO 的批量删除方法（循环删除）
      for (final source in sources) {
        await _bookSourceDao.deleteBookSource(url: source.bookSourceUrl);
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 删除书源失败');
    }
  }

  /// 更新书源（对应原项目 update）
  Future<void> updateSource(BookSource source) async {
    try {
      await _bookSourceDao.updateBookSource(source);
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 更新书源失败');
    }
  }

  /// 启用/禁用书源（对应原项目 enable）
  Future<void> enableSources(bool enable, List<BookSourcePart> sources) async {
    try {
      // 使用 DAO 的批量启用方法（循环启用）
      for (final source in sources) {
        await _bookSourceDao.enableBookSource(
          bookSourceUrl: source.bookSourceUrl,
          enable: enable,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 启用/禁用书源失败');
    }
  }

  /// 启用选中的书源
  Future<void> enableSelection(List<BookSourcePart> sources) async {
    await enableSources(true, sources);
  }

  /// 禁用选中的书源
  Future<void> disableSelection(List<BookSourcePart> sources) async {
    await enableSources(false, sources);
  }

  /// 启用/禁用发现（对应原项目 enableExplore）
  Future<void> enableExploreSources(
    bool enable,
    List<BookSourcePart> sources,
  ) async {
    try {
      // 使用 DAO 的批量启用发现方法（循环调用）
      for (final source in sources) {
        await _bookSourceDao.enableExploreBookSource(
          bookSourceUrl: source.bookSourceUrl,
          enable: enable,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 启用/禁用发现失败');
    }
  }

  /// 添加到分组（对应原项目 selectionAddToGroups）
  Future<void> addToGroups(List<BookSourcePart> sources, String groups) async {
    try {
      // 合并现有分组和新分组
      for (final source in sources) {
        final existingGroup = source.bookSourceGroup ?? '';
        String newGroup;

        if (existingGroup.isEmpty) {
          newGroup = groups;
        } else if (existingGroup.contains(groups)) {
          // 已存在，跳过
          continue;
        } else {
          newGroup = '$existingGroup,$groups';
        }

        await _bookSourceDao.upGroupBookSource(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: newGroup,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 添加到分组失败');
    }
  }

  /// 从分组移除（对应原项目 selectionRemoveFromGroups）
  Future<void> removeFromGroups(
    List<BookSourcePart> sources,
    String groups,
  ) async {
    try {
      // 从分组字符串中移除指定分组
      for (final source in sources) {
        final existingGroup = source.bookSourceGroup ?? '';
        if (existingGroup.isEmpty) continue;

        // 分割分组并移除指定分组
        final groupList = existingGroup
            .split(',')
            .where((g) => g.trim() != groups)
            .toList();
        final newGroup = groupList.join(',');

        await _bookSourceDao.upGroupBookSource(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: newGroup.isEmpty ? null : newGroup,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 从分组移除失败');
    }
  }

  /// 导出书源到文件（对应原项目 saveToFile）
  Future<String?> exportToFile(List<BookSource> sources) async {
    try {
      // 将书源转换为 JSON 字符串
      final jsonList = sources.map((source) => source.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);

      return jsonString;
    } catch (e) {
      print('BookSourceManage: 导出书源失败');
      return null;
    }
  }

  /// 选择/取消选择书源
  void toggleSourceSelection(BookSourcePart source) {
    final selectedSources = List<BookSourcePart>.from(state.selectedSources);

    if (selectedSources.contains(source)) {
      selectedSources.remove(source);
    } else {
      selectedSources.add(source);
    }

    state = state.copyWith(selectedSources: selectedSources);
  }

  /// 全选/取消全选
  void selectAllSources() {
    if (state.selectedSources.length == state.sources.length) {
      state = state.copyWith(selectedSources: []);
    } else {
      state = state.copyWith(selectedSources: List.from(state.sources));
    }
  }

  /// 进入多选模式（对应原项目 DragSelectTouchHelper.activeSlideSelect）
  void enterMultiSelectMode(BookSourcePart source) {
    // 先选中长按的项
    final selectedSources = [source];
    state = state.copyWith(
      selectedSources: selectedSources,
      isMultiSelectMode: true,
    );
  }

  /// 退出多选模式
  void exitMultiSelectMode() {
    state = state.copyWith(selectedSources: [], isMultiSelectMode: false);
  }

  // ==================== 分组管理方法（对应原项目 GroupManageDialog）====================

  /// 添加分组（对应原项目 viewModel.addGroup Line 82）
  Future<void> addGroup(String groupName) async {
    try {
      // 获取所有书源
      final allSources = await _bookSourceDao.getAllPart();

      // 为每个书源添加新分组
      for (final source in allSources) {
        final existingGroup = source.bookSourceGroup ?? '';
        String newGroup;

        if (existingGroup.isEmpty) {
          newGroup = groupName;
        } else if (existingGroup.contains(groupName)) {
          // 已存在，跳过
          continue;
        } else {
          newGroup = '$existingGroup,$groupName';
        }

        await _bookSourceDao.upGroupBookSource(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: newGroup,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 添加分组失败');
    }
  }

  /// 删除分组（对应原项目 viewModel.delGroup Line 132）
  Future<void> delGroup(String groupName) async {
    try {
      // 获取所有书源
      final allSources = await _bookSourceDao.getAllPart();

      // 从每个书源中移除该分组
      for (final source in allSources) {
        final existingGroup = source.bookSourceGroup ?? '';
        if (existingGroup.isEmpty) continue;

        // 分割分组并移除指定分组
        final groupList = existingGroup
            .split(',')
            .where((g) => g.trim() != groupName)
            .toList();
        final newGroup = groupList.join(',');

        await _bookSourceDao.upGroupBookSource(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: newGroup.isEmpty ? null : newGroup,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 删除分组失败');
    }
  }

  /// 重命名分组（对应原项目 viewModel.upGroup Line 99）
  Future<void> upGroup(String oldGroupName, String? newGroupName) async {
    if (newGroupName == null || newGroupName.trim().isEmpty) return;

    try {
      // 获取所有书源
      final allSources = await _bookSourceDao.getAllPart();

      // 替换每个书源中的旧分组名为新分组名
      for (final source in allSources) {
        final existingGroup = source.bookSourceGroup ?? '';
        if (existingGroup.isEmpty || !existingGroup.contains(oldGroupName)) {
          continue;
        }

        // 替换分组名
        final newGroup = existingGroup.replaceAll(oldGroupName, newGroupName);

        await _bookSourceDao.upGroupBookSource(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: newGroup,
        );
      }

      // 重新加载列表
      await _loadSources();
    } catch (e) {
      print('BookSourceManage: 重命名分组失败');
    }
  }

  // ==================== 排序方法（对应原项目 BookSourceActivity sort）====================

  /// 设置排序方式（对应原项目 Line 191-231）
  Future<void> setSortType(BookSourceSort sortType) async {
    state = state.copyWith(sortType: sortType);
    await _loadSources();
  }

  /// 切换排序方向（对应原项目 Line 185-189）
  Future<void> toggleSortAscending() async {
    state = state.copyWith(sortAscending: !state.sortAscending);
    await _loadSources();
  }
}

/// Provider
final bookSourceManageProvider =
    StateNotifierProvider<BookSourceManageNotifier, BookSourceManageState>(
      (ref) => BookSourceManageNotifier(),
    );
