import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book_group.dart';
import 'package:legado_flutter/constants/app_log.dart';

/// 分组管理状态
class GroupState {
  final List<BookGroup> groupList;
  final bool isLoading;
  final String? error;

  const GroupState({
    this.groupList = const [],
    this.isLoading = false,
    this.error,
  });

  GroupState copyWith({
    List<BookGroup>? groupList,
    bool? isLoading,
    String? error,
  }) {
    return GroupState(
      groupList: groupList ?? this.groupList,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

/// 分组管理 Notifier（对应原项目 GroupViewModel）
class GroupViewModel extends StateNotifier<GroupState> {
  final _bookGroupDao = appDb.bookGroupDao;
  final _bookDao = appDb.bookDao;

  GroupViewModel() : super(const GroupState()) {
    loadGroups();
  }

  /// 加载所有分组
  Future<void> loadGroups() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final groupList = await _bookGroupDao.getAll();
      // 按 order 排序
      groupList.sort((a, b) => a.order.compareTo(b.order));

      state = state.copyWith(groupList: groupList, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '加载失败: $e');
      AppLog().put('Group: 加载分组异常', error: e);
    }
  }

  /// 更新分组（对应原项目 upGroup）
  Future<void> updateGroups(List<BookGroup> groups) async {
    try {
      for (final group in groups) {
        await _bookGroupDao.update(group);
      }

      // 重新加载
      await loadGroups();
    } catch (e) {
      AppLog().put('Group: 更新分组失败', error: e);
      rethrow;
    }
  }

  /// 添加分组（对应原项目 addGroup）
  Future<void> addGroup({
    required String groupName,
    required int bookSort,
    required bool enableRefresh,
    String? cover,
  }) async {
    try {
      // 获取未使用的 ID
      final groupId = await _bookGroupDao.getUnusedId();

      // 获取最大 order
      final maxOrder = await _bookGroupDao.getMaxOrder();

      final bookGroup = BookGroup(
        groupId: groupId,
        groupName: groupName,
        cover: cover,
        bookSort: bookSort,
        enableRefresh: enableRefresh,
        order: maxOrder + 1,
      );

      await _bookGroupDao.insert(bookGroup);

      // 重新加载
      await loadGroups();
    } catch (e) {
      AppLog().put('Group: 添加分组失败', error: e);
      rethrow;
    }
  }

  /// 删除分组（对应原项目 delGroup）
  Future<void> deleteGroup(BookGroup bookGroup) async {
    try {
      await _bookGroupDao.delete(bookGroup);

      // 移除所有书籍的该分组
      await _bookDao.removeGroup(bookGroup.groupId);

      // 从列表中移除
      state = state.copyWith(
        groupList: state.groupList
            .where((g) => g.groupId != bookGroup.groupId)
            .toList(),
      );
    } catch (e) {
      AppLog().put('Group: 删除分组失败', error: e);
      rethrow;
    }
  }

  /// 更新分组顺序（拖拽排序后调用）
  Future<void> updateGroupOrder(List<BookGroup> reorderedGroups) async {
    try {
      // 更新每个分组的 order
      for (var i = 0; i < reorderedGroups.length; i++) {
        reorderedGroups[i].order = i + 1;
        await _bookGroupDao.update(reorderedGroups[i]);
      }

      state = state.copyWith(groupList: reorderedGroups);
    } catch (e) {
      AppLog().put('Group: 更新分组顺序失败', error: e);
      rethrow;
    }
  }
}

/// Group ViewModel Provider
final groupViewModelProvider =
    StateNotifierProvider<GroupViewModel, GroupState>(
      (ref) => GroupViewModel(),
    );
