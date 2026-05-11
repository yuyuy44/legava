import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/constants/event_bus.dart'
    as event_bus; // EventBus
import 'package:legado_flutter/utils/event_bus_extensions.dart'; // eventBus
import 'config/manga_footer_setting_dialog.dart'; // MangaFooterSettingDialog
import '../changesource/change_book_source_dialog.dart'; // ChangeSourceDialog
import 'read_manga_view_model.dart';

/// 漫画阅读界面 - 对应原 Android 项目的 ReadMangaActivity
class ReadMangaActivity extends ConsumerStatefulWidget {
  final String bookUrl;
  final bool inBookshelf;

  const ReadMangaActivity({
    super.key,
    required this.bookUrl,
    this.inBookshelf = true,
  });

  @override
  ConsumerState<ReadMangaActivity> createState() => _ReadMangaActivityState();
}

class _ReadMangaActivityState extends ConsumerState<ReadMangaActivity> {
  // 事件订阅者（用于清理）
  final List<void Function()> _unsubscribers = [];

  @override
  void initState() {
    super.initState();

    // 初始化
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(readMangaProvider.notifier)
          .initData(widget.bookUrl, inBookshelf: widget.inBookshelf);
    });

    // 注册事件监听（对应原项目 ReadManga.register(this) Line 158）
    _registerEventListeners();
  }

  @override
  void dispose() {
    // 取消事件监听（对应原项目 ReadManga.unregister(this) Line 398）
    for (final unsubscribe in _unsubscribers) {
      unsubscribe();
    }
    _unsubscribers.clear();

    super.dispose();
  }

  /// 注册事件监听器（对应原项目 Callback 接口）
  void _registerEventListeners() {
    // 监听 showLoading 事件（对应原项目 mCallback?.showLoading() Line 541）
    final showLoadingUnsubscribe = eventBus.listen(
      event_bus.EventBus.showLoading,
      (_) {
        _showLoading();
      },
    );
    _unsubscribers.add(() => showLoadingUnsubscribe.cancel());

    // 监听 upContent 事件（对应原项目 mCallback?.upContent() Line 544）
    final upContentUnsubscribe = eventBus.listen(event_bus.EventBus.upContent, (
      _,
    ) {
      _upContent();
    });
    _unsubscribers.add(() => upContentUnsubscribe.cancel());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(readMangaProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(state.book?.name ?? '漫画阅读'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '设置',
            onPressed: () {
              _showMangaSettings();
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'change_source':
                  _changeSource();
                  break;
                case 'remove_from_bookshelf':
                  _removeFromBookshelf();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem<String>(
                value: 'change_source',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz),
                    SizedBox(width: 8),
                    Text('换源'),
                  ],
                ),
              ),
              const PopupMenuItem<String>(
                value: 'remove_from_bookshelf',
                child: Row(
                  children: [
                    Icon(Icons.delete),
                    SizedBox(width: 8),
                    Text('从书架移除'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('错误: ${state.error}'),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      ref
                          .read(readMangaProvider.notifier)
                          .initData(
                            widget.bookUrl,
                            inBookshelf: widget.inBookshelf,
                          );
                    },
                    child: const Text('重试'),
                  ),
                ],
              ),
            )
          : _buildMangaReader(state),
    );
  }

  /// 构建漫画阅读器
  Widget _buildMangaReader(ReadMangaState state) {
    // 检查是否有书籍和章节
    if (state.book == null || state.chapters.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(state.book?.name ?? '加载中...'),
          ],
        ),
      );
    }

    // 使用 Stack 布局，支持加载动画覆盖（对应原项目 binding.flLoading）
    return Stack(
      children: [
        // 主内容：章节列表
        ListView.builder(
          itemCount: state.chapters.length,
          itemBuilder: (context, index) {
            final chapter = state.chapters[index];
            final isCurrent = index == state.durChapterIndex;

            return ListTile(
              title: Text(
                chapter.title,
                style: TextStyle(
                  fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                  color: isCurrent ? Theme.of(context).primaryColor : null,
                ),
              ),
              subtitle: Text('章节 ${index + 1}'),
              onTap: () {
                // 打开章节
                ref.read(readMangaProvider.notifier).openChapter(index);
              },
            );
          },
        ),

        // 加载动画覆盖层（对应原项目 binding.flLoading.isVisible）
        if (state.isContentLoading)
          Container(
            color: Colors.black54, // 半透明黑色背景
            child: const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  /// 显示漫画设置对话框（对应原项目 Line 45-47, 540-543）
  void _showMangaSettings() {
    // 显示底部设置对话框（对应原项目 Line 542）
    showDialog(
      context: context,
      builder: (context) => const MangaFooterSettingDialog(),
    );
  }

  /// 换源（对应原项目 Line 53）
  Future<void> _changeSource() async {
    final book = ref.read(readMangaProvider).book;
    if (book == null) return;

    // 显示换源对话框（对应原项目 Line 53）
    final result = await showDialog<Book>(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: book),
    );

    if (!mounted) return;

    if (result != null) {
      // 用户选择了新书源，更新书籍信息
      AppLog().put('ReadMangaActivity: 换源成功 - ${result.name}');

      // 重新初始化数据（对应原项目换源后的刷新逻辑）
      final notifier = ref.read(readMangaProvider.notifier);
      await notifier.initData(result.bookUrl, inBookshelf: true);

      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('换源成功，正在加载新内容...')));
    }
  }

  /// 从书架移除
  Future<void> _removeFromBookshelf() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认移除'),
        content: const Text('确定要从书架移除此书籍吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(readMangaProvider.notifier).removeFromBookshelf();
      if (mounted) {
        Navigator.pop(context);
      }
    }
  }

  /// 显示加载动画（对应原项目 showLoading Line 418-422）
  void _showLoading() {
    // 调用 ViewModel 显示加载动画（对应原项目 binding.flLoading.isVisible = true）
    ref.read(readMangaProvider.notifier).showLoading();
  }

  /// 更新内容（对应原项目 upContent Line 254-290）
  void _upContent() {
    // 调用 ViewModel 隐藏加载动画并刷新内容
    // 对应原项目：
    // 1. setTitle(ReadManga.book?.name)
    // 2. val data = ReadManga.mangaContents
    // 3. mAdapter.submitList(list)
    // 4. mLayoutManager.scrollToPositionWithOffset(pos, 0)
    // 5. binding.flLoading.isGone = true
    ref.read(readMangaProvider.notifier).upContent();
  }
}
