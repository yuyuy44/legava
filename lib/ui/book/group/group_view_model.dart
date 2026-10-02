import 'dart:async';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/data/repository/book_group_repository.dart';
import 'package:legava/data/repository/book_repository.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/data/repository/repository_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'group_view_model.g.dart';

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
@Riverpod(keepAlive: true)
class GroupViewModel extends _$GroupViewModel {
  BookGroupRepository get _bookGroupDao =>
      ref.read(bookGroupRepositoryProvider);
  BookRepository get _bookDao => ref.read(bookRepositoryProvider);
  @override
  GroupState build() {
    // 原构造函数 body：build() 期间不允许读写 state，延迟到下一个 microtask
    unawaited(
      Future.microtask(() {
        unawaited(loadGroups());
      }),
    );
    return const GroupState();
  }

  /// 加载所有分组
  Future<void> loadGroups() async {
    state = state.copyWith(isLoading: true);

    try {
      final groupList = await _bookGroupDao.all();
      // 按 order 排序
      groupList.sort((a, b) => a.order.compareTo(b.order));

      state = state.copyWith(groupList: groupList, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: AppI18n.tFormat('load_failed_arg', [e.toString()]),
      );
    }
  }

  /// 更新分组（对应原项目 upGroup）
  Future<void> updateGroups(List<BookGroup> groups) async {
    try {
      for (final group in groups) {
        await _bookGroupDao.update(bookGroup: group);
      }

      // 重新加载
      await loadGroups();
    } catch (e) {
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
      final maxOrder = await _bookGroupDao.maxOrder();

      final bookGroup = BookGroup(
        groupId: groupId,
        groupName: groupName,
        cover: cover,
        bookSort: bookSort,
        enableRefresh: enableRefresh,
        order: maxOrder! + 1,
      );

      // 对应原项目 GroupViewModel.kt Line 35:
      // appDb.bookGroupDao.getByID(groupId) ?: appDb.bookDao.removeGroup(groupId)
      // 如果分组不存在（getByID 返回 null），则清理书籍中对该分组的引用
      final existingGroup = await _bookGroupDao.findById(groupId);
      if (existingGroup == null) {
        await _bookDao.removeGroup(groupId);
      }

      await _bookGroupDao.insert(bookGroup: bookGroup);

      // 重新加载
      await loadGroups();
    } catch (e) {
      rethrow;
    }
  }

  /// 删除分组（对应原项目 delGroup）
  Future<void> deleteGroup(BookGroup bookGroup) async {
    try {
      await _bookGroupDao.remove(bookGroup: bookGroup);

      // 移除所有书籍的该分组
      await _bookDao.removeGroup(bookGroup.groupId);

      // 从列表中移除
      state = state.copyWith(
        groupList: state.groupList
            .where((g) => g.groupId != bookGroup.groupId)
            .toList(),
      );
    } catch (e) {
      rethrow;
    }
  }

  /// 更新分组顺序（拖拽排序后调用）
  Future<void> updateGroupOrder(List<BookGroup> reorderedGroups) async {
    try {
      // 更新每个分组的 order
      for (var i = 0; i < reorderedGroups.length; i++) {
        reorderedGroups[i].order = i + 1;
        await _bookGroupDao.update(bookGroup: reorderedGroups[i]);
      }

      state = state.copyWith(groupList: reorderedGroups);
    } catch (e) {
      rethrow;
    }
  }
}
