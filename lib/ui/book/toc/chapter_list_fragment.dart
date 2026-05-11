import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'toc_view_model.dart';
import 'chapter_list_adapter.dart';

/// 章节列表片段 - 对应原 Android 项目的 ChapterListFragment.kt
///
/// TODO: 需要实现完整的章节列表功能（滚动定位、缓存管理等）
class ChapterListFragment extends ConsumerStatefulWidget {
  final int durChapterIndex;
  final int totalChapters;

  const ChapterListFragment({
    super.key,
    required this.durChapterIndex,
    required this.totalChapters,
  });

  @override
  ConsumerState<ChapterListFragment> createState() =>
      _ChapterListFragmentState();
}

class _ChapterListFragmentState extends ConsumerState<ChapterListFragment> {
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(tocViewModelProvider);

    // TODO: 需要从数据库获取章节列表
    final chapters = <dynamic>[]; // 占位符

    return Column(
      children: [
        // 顶部信息栏（对应原项目 Line 47-53）
        _buildChapterInfoBar(context),
        const Divider(height: 1),
        // 章节列表
        Expanded(
          child: chapters.isEmpty
              ? _buildEmptyView(context)
              : ListView.builder(
                  controller: _scrollController,
                  itemCount: chapters.length,
                  itemBuilder: (context, index) {
                    final chapter = chapters[index];
                    return ChapterListAdapter(
                      chapter: chapter,
                      isCurrentChapter: chapter.index == widget.durChapterIndex,
                      hasCache: false, // TODO: 从数据库获取缓存状态
                      onTap: () {
                        // TODO: 跳转到章节
                      },
                      onLongPress: () {
                        // TODO: 显示缓存/删除菜单
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// 构建章节信息栏
  Widget _buildChapterInfoBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 滚动到顶部
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up),
            onPressed: () {
              _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            tooltip: '滚动到顶部',
          ),
          // 当前章节信息
          GestureDetector(
            onTap: () {
              // 滚动到当前章节
              // TODO: 计算并滚动到 durChapterIndex
            },
            child: Text(
              '第 ${widget.durChapterIndex + 1}/${widget.totalChapters} 章',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          // 滚动到底部
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down),
            onPressed: () {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            },
            tooltip: '滚动到底部',
          ),
        ],
      ),
    );
  }

  /// 构建空视图
  Widget _buildEmptyView(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.menu_book, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text('暂无章节', style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
