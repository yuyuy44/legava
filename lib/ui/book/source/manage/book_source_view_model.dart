import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/data/entities/book_source_part.dart';
import 'package:legado_flutter/constants/app_log.dart';

/// 书源管理状态
class BookSourceManageState {
  final List<BookSourcePart> sources;
  final List<BookSourcePart> selectedSources;
  final bool isLoading;
  final String? error;

  const BookSourceManageState({
    this.sources = const [],
    this.selectedSources = const [],
    this.isLoading = false,
    this.error,
  });

  BookSourceManageState copyWith({
    List<BookSourcePart>? sources,
    List<BookSourcePart>? selectedSources,
    bool? isLoading,
    String? error,
  }) {
    return BookSourceManageState(
      sources: sources ?? this.sources,
      selectedSources: selectedSources ?? this.selectedSources,
      isLoading: isLoading ?? this.isLoading,
      error: error,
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
      // 直接从数据库获取 BookSourcePart 列表（对应原项目的 flowAll）
      final sources = await _bookSourceDao.getAllPart();

      if (!mounted) return;

      state = state.copyWith(sources: sources, isLoading: false);
    } catch (e) {
      if (!mounted) return;

      state = state.copyWith(isLoading: false, error: '加载书源失败: $e');
      AppLog().put('BookSourceManage: 加载书源失败', error: e);
    }
  }

  /// 置顶书源（对应原项目 topSource）
  Future<void> topSource(List<BookSourcePart> sources) async {
    try {
      // TODO: 需要实现 BookSourceDao.upOrder 方法
      throw UnimplementedError('BookSourceDao.upOrder 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 置顶书源失败', error: e);
    }
  }

  /// 置底书源（对应原项目 bottomSource）
  Future<void> bottomSource(List<BookSourcePart> sources) async {
    try {
      // TODO: 需要实现 BookSourceDao.upOrder 方法
      throw UnimplementedError('BookSourceDao.upOrder 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 置底书源失败', error: e);
    }
  }

  /// 删除书源（对应原项目 del）
  Future<void> deleteSources(List<BookSourcePart> sources) async {
    try {
      // TODO: 需要实现 SourceHelp.deleteBookSourceParts
      throw UnimplementedError('SourceHelp.deleteBookSourceParts 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 删除书源失败', error: e);
    }
  }

  /// 更新书源（对应原项目 update）
  Future<void> updateSource(BookSource source) async {
    try {
      await _bookSourceDao.update(source);
      await _loadSources();
    } catch (e) {
      AppLog().put('BookSourceManage: 更新书源失败', error: e);
    }
  }

  /// 启用/禁用书源（对应原项目 enable）
  Future<void> enableSources(bool enable, List<BookSourcePart> sources) async {
    try {
      // TODO: 需要实现 BookSourceDao.enable 方法
      throw UnimplementedError('BookSourceDao.enable 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 启用/禁用书源失败', error: e);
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
      // TODO: 需要实现 BookSourceDao.enableExplore 方法
      throw UnimplementedError('BookSourceDao.enableExplore 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 启用/禁用发现失败', error: e);
    }
  }

  /// 添加到分组（对应原项目 selectionAddToGroups）
  Future<void> addToGroups(List<BookSourcePart> sources, String groups) async {
    try {
      // TODO: 需要实现 BookSourceDao.upGroup 方法
      throw UnimplementedError('BookSourceDao.upGroup 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 添加到分组失败', error: e);
    }
  }

  /// 从分组移除（对应原项目 selectionRemoveFromGroups）
  Future<void> removeFromGroups(
    List<BookSourcePart> sources,
    String groups,
  ) async {
    try {
      // TODO: 需要实现 BookSourceDao.upGroup 方法
      throw UnimplementedError('BookSourceDao.upGroup 尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 从分组移除失败', error: e);
    }
  }

  /// 导出书源到文件（对应原项目 saveToFile）
  Future<String?> exportToFile(List<BookSource> sources) async {
    try {
      // TODO: 需要实现文件导出功能
      throw UnimplementedError('文件导出功能尚未实现');
    } catch (e) {
      AppLog().put('BookSourceManage: 导出书源失败', error: e);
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
}

/// Provider
final bookSourceManageProvider =
    StateNotifierProvider<BookSourceManageNotifier, BookSourceManageState>(
      (ref) => BookSourceManageNotifier(),
    );
