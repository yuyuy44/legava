import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/ui/book/audio/audio_play_activity.dart';
import 'package:legado_flutter/ui/book/manga/read_manga_activity.dart';
import 'package:legado_flutter/ui/book/read/read_activity.dart';
import 'book_info_view_model.dart';
import '../changesource/change_book_source_dialog.dart';
import '../changecover/change_cover_dialog.dart';
import '../group/group_manage_dialog.dart';
import '../toc/chapter_list_fragment.dart';
import 'edit/book_info_edit_activity.dart'; // BookInfoEditActivity

/// 书籍详情界面 - 对应原 Android 项目的 BookInfoActivity
class BookInfoActivity extends ConsumerStatefulWidget {
  final String? bookUrl;
  final String? name;
  final String? author;

  const BookInfoActivity({super.key, this.bookUrl, this.name, this.author});

  @override
  ConsumerState<BookInfoActivity> createState() => _BookInfoActivityState();
}

class _BookInfoActivityState extends ConsumerState<BookInfoActivity> {
  @override
  void initState() {
    super.initState();
    // 初始化数据
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref
          .read(bookInfoProvider.notifier)
          .initData(
            bookUrl: widget.bookUrl,
            name: widget.name,
            author: widget.author,
          );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookInfoProvider);
    final notifier = ref.read(bookInfoProvider.notifier);

    if (state.isLoading && state.book == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (state.error != null && state.book == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('书籍详情')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(state.error!),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () {
                  notifier.initData(
                    bookUrl: widget.bookUrl,
                    name: widget.name,
                    author: widget.author,
                  );
                },
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    final book = state.book;
    if (book == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('书籍详情')),
        body: const Center(child: Text('书籍不存在')),
      );
    }

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 折叠工具栏
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // 背景模糊图
                  book.coverUrl != null && book.coverUrl!.isNotEmpty
                      ? Image.network(
                          book.coverUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Theme.of(
                                context,
                              ).colorScheme.surfaceContainerHighest,
                            );
                          },
                        )
                      : Container(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                        ),
                  // 渐变遮罩
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.7),
                        ],
                      ),
                    ),
                  ),
                  // 书籍信息
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          book.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          book.author,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 16,
                          ),
                        ),
                        if (book.kind != null && book.kind!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            book.kind!,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {
                  _showMoreOptions(book);
                },
              ),
            ],
          ),

          // 书籍详细信息
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 操作按钮
                  _buildActionButtons(book),

                  const SizedBox(height: 24),

                  // 简介
                  _buildIntroSection(book),

                  const SizedBox(height: 24),

                  // 最新章节
                  _buildLatestChapterSection(book),

                  const SizedBox(height: 24),

                  // 阅读进度
                  _buildReadingProgressSection(book),

                  const SizedBox(height: 24),

                  // 书籍信息
                  _buildBookInfoSection(book),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          _openReader();
        },
        icon: const Icon(Icons.menu_book),
        label: const Text('开始阅读'),
      ),
    );
  }

  Widget _buildActionButtons(Book book) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              // 换源
              _changeSource(book);
            },
            icon: const Icon(Icons.swap_horiz),
            label: const Text('换源'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () {
              _updateChapters();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('更新'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: () {
              _viewToc();
            },
            icon: const Icon(Icons.list),
            label: const Text('目录'),
          ),
        ),
      ],
    );
  }

  Widget _buildIntroSection(Book book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '简介',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          book.getDisplayIntro() ?? '暂无简介',
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.8),
            height: 1.6,
          ),
        ),
      ],
    );
  }

  Widget _buildLatestChapterSection(Book book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '最新章节',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.new_releases, size: 20),
          title: Text(
            book.latestChapterTitle ?? '未知',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            _formatTime(book.latestChapterTime),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadingProgressSection(Book book) {
    final unreadCount = book.getUnreadChapterNum();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '阅读进度',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      book.durChapterTitle ?? '未开始阅读',
                      style: const TextStyle(fontSize: 14),
                    ),
                    if (unreadCount > 0)
                      Chip(
                        label: Text('$unreadCount 章未读'),
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        labelStyle: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: book.totalChapterNum > 0
                      ? (book.durChapterIndex + 1) / book.totalChapterNum
                      : 0,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '第 ${book.durChapterIndex + 1}/${book.totalChapterNum} 章',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    Text(
                      '${((book.durChapterIndex + 1) / book.totalChapterNum * 100).toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBookInfoSection(Book book) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '书籍信息',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Card(
          child: Column(
            children: [
              _buildInfoRow('书源', book.originName),
              const Divider(height: 1),
              _buildInfoRow('类型', book.kind ?? '未知'),
              const Divider(height: 1),
              _buildInfoRow('字数', book.wordCount ?? '未知'),
              const Divider(height: 1),
              _buildInfoRow('总章节', '${book.totalChapterNum} 章'),
              const Divider(height: 1),
              _buildInfoRow('更新时间', _formatTime(book.lastCheckTime)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
        ],
      ),
    );
  }

  void _showMoreOptions(Book book) {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('编辑'),
              onTap: () {
                Navigator.pop(context);
                _editBookInfo();
              },
            ),
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('更换封面'),
              onTap: () {
                Navigator.pop(context);
                _changeCover();
              },
            ),
            ListTile(
              leading: const Icon(Icons.group),
              title: const Text('分组管理'),
              onTap: () {
                Navigator.pop(context);
                _manageGroups();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('删除'),
              onTap: () {
                Navigator.pop(context);
                _confirmDelete(book);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Book book) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除《${book.name}》吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(bookInfoProvider.notifier).deleteBook();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已删除')));
      }
    }
  }

  void _changeSource(Book book) {
    showDialog(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: book),
    );
  }

  Future<void> _updateChapters() async {
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('更新目录中...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      // 调用 Notifier 的 refreshToc 方法
      await ref.read(bookInfoProvider.notifier).refreshToc();

      // 关闭加载对话框
      if (mounted) {
        Navigator.of(context).pop();

        // 显示成功提示
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('目录更新成功')));
      }
    } catch (e) {
      // 关闭加载对话框
      if (mounted) {
        Navigator.of(context).pop();

        // 显示错误提示
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('更新失败: $e')));
      }
    }
  }

  void _viewToc() {
    // 打开目录页面（对应原项目 Line 569）
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => ChapterListFragment(
          durChapterIndex: book.durChapterIndex,
          totalChapters: state.chapterList.length,
        ),
      ),
    );
  }

  void _openReader() {
    // 打开阅读器（对应原项目 startReadActivity）
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    final navigator = Navigator.of(context);

    if (book.isAudio) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => AudioPlayActivity(bookUrl: book.bookUrl),
        ),
      );
      return;
    }

    if (!book.isLocal && book.isImage && AppConfig.instance.showMangaUi) {
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ReadMangaActivity(bookUrl: book.bookUrl),
        ),
      );
      return;
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => TextReaderActivity(
          book: book,
          initialChapterIndex: book.durChapterIndex,
        ),
      ),
    );
  }

  /// 编辑书籍信息（对应原项目 Line 450）
  void _editBookInfo() {
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    // 跳转到编辑页面（对应原项目 Line 451-456）
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookInfoEditActivity(bookUrl: book.bookUrl),
      ),
    );
  }

  /// 更换封面（对应原项目 Line 458）
  Future<void> _changeCover() async {
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    // 显示更换封面对话框
    final result = await showDialog<String>(
      context: context,
      builder: (context) => ChangeCoverDialog(
        bookName: book.name,
        bookAuthor: book.getRealAuthor(),
      ),
    );

    if (result != null && mounted) {
      // 更新书籍封面
      final notifier = ref.read(bookInfoProvider.notifier);
      await notifier.updateCover(result);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('封面已更新')));
      }
    }
  }

  /// 分组管理（对应原项目 Line 466）
  Future<void> _manageGroups() async {
    final book = ref.read(bookInfoProvider).book;
    if (book == null) return;

    // 显示分组管理对话框
    await showDialog(
      context: context,
      builder: (context) => const GroupManageDialog(),
    );

    if (mounted) {
      // 刷新书籍信息以显示最新的分组
      final currentBook = ref.read(bookInfoProvider).book;
      if (currentBook != null) {
        final notifier = ref.read(bookInfoProvider.notifier);
        await notifier.loadBookInfo(currentBook);
      }
    }
  }

  String _formatTime(int timestamp) {
    if (timestamp == 0) return '未知';
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays > 365) {
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } else if (diff.inDays > 0) {
      return '${diff.inDays}天前';
    } else if (diff.inHours > 0) {
      return '${diff.inHours}小时前';
    } else if (diff.inMinutes > 0) {
      return '${diff.inMinutes}分钟前';
    } else {
      return '刚刚';
    }
  }
}
