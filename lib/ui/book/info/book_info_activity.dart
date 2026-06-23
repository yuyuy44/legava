import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/book.dart';
import 'package:legado_flutter/data/entities/book_source.dart';
import 'package:legado_flutter/constants/book_type.dart';
import 'package:legado_flutter/helpers/app_webdav.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/local_config.dart';
import 'package:legado_flutter/models/book_cover.dart';
import 'package:legado_flutter/ui/book/read/open_read_book.dart';
import 'package:legado_flutter/ui/book/search/book_search_activity.dart';
import 'package:legado_flutter/ui/book/toc/toc_activity_result.dart';
import 'package:legado_flutter/ui/widget/dialog/variable_dialog.dart';
import 'package:legado_flutter/ui/widget/dialog/photo_dialog.dart';
import 'package:legado_flutter/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legado_flutter/ui/login/source_login_activity.dart';
import 'package:legado_flutter/ui/book/changecover/change_cover_dialog.dart';
import 'package:legado_flutter/ui/about/app_log_dialog.dart';
import 'book_info_view_model.dart';
import '../changesource/change_book_source_dialog.dart';
import '../group/group_select_dialog.dart';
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
  /// 简介 FocusNode（对应原项目 binding.tvIntro）
  /// 用于 dispatchTouchEvent 中清除焦点逻辑
  final FocusNode _introFocusNode = FocusNode();

  /// 简介是否有选中文本（对应原项目 binding.tvIntro.hasSelection()）
  bool _introHasSelection = false;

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
    // 监听书籍加载完成后加载分组名称
    ref.listenManual(bookInfoProvider, (previous, next) {
      if (next.book != null && previous?.book != next.book) {
        ref.read(bookInfoProvider.notifier).loadGroup(next.book!.group);
      }
    });
  }

  @override
  void dispose() {
    _introFocusNode.dispose();
    super.dispose();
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
      body: Listener(
        // 对应原项目 dispatchTouchEvent Line 295-304
        // 当用户点击屏幕时，如果简介有焦点且有选中文本，清除焦点
        onPointerDown: (_) {
          if (_introFocusNode.hasFocus && _introHasSelection) {
            _introFocusNode.unfocus();
          }
        },
        child: RefreshIndicator(
          onRefresh: () => ref.read(bookInfoProvider.notifier).refreshBook(book),
          child: CustomScrollView(
          slivers: [
            // 折叠工具栏
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    // 背景模糊图（对应原项目 BookCover.loadBlur Line 372）
                    // 原项目: if (!AppConfig.isEInkMode) { BookCover.loadBlur(...) }
                    AppConfig.instance.isEInkMode
                        ? Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                          )
                        : BookCover.loadBlur(
                            book.getDisplayCover(),
                            loadOnlyWifi: false,
                            sourceOrigin: book.origin,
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
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          // 封面缩略图（对应原项目 ivCover，点击弹出换封面对话框，长按弹出大图预览）
                          GestureDetector(
                            onTap: () => _changeCover(book),
                            onLongPress: () {
                              // 长按封面查看大图（对应原项目 ivCover.setOnLongClickListener → PhotoDialog）
                              final coverUrl = book.getDisplayCover();
                              if (coverUrl != null && coverUrl.isNotEmpty) {
                                showDialog(
                                  context: context,
                                  builder: (context) => PhotoDialog(
                                    src: coverUrl,
                                    sourceOrigin: book.origin,
                                  ),
                                );
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: SizedBox(
                                width: 80,
                                height: 110,
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: book.coverUrl != null && book.coverUrl!.isNotEmpty
                                          ? Image.network(
                                              book.coverUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return Container(
                                                  color: Colors.white24,
                                                  child: const Icon(
                                                    Icons.book,
                                                    color: Colors.white54,
                                                  ),
                                                );
                                              },
                                            )
                                          : Container(
                                              color: Colors.white24,
                                              child: const Icon(
                                                Icons.book,
                                                color: Colors.white54,
                                              ),
                                            ),
                                    ),
                                    // 换封面提示图标
                                    Positioned(
                                      right: 2,
                                      bottom: 2,
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Icon(
                                          Icons.image,
                                          size: 14,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // 书名和作者
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    // 点击书名搜索（对应原项目 tvName.setOnClickListener）
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => SearchScreen(
                                          searchScope: book.name,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    book.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () {
                                    // 点击作者搜索（对应原项目 tvAuthor.setOnClickListener）
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (context) => SearchScreen(
                                          searchScope: book.author,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    book.author,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 16,
                                    ),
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
                  ],
                ),
              ),
              actions: [
                // 编辑按钮（对应原项目 menu_edit，仅书架内可见）
                if (state.inBookshelf)
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _editBookInfo(),
                  ),
                // 分享按钮（对应原项目 menu_share_it）
                IconButton(
                  icon: const Icon(Icons.share),
                  onPressed: () => _shareBook(book),
                ),
                // 更多选项
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (value) => _handleMenuAction(value, book),
                  itemBuilder: (context) => [
                    // 上传到远程（对应原项目 menu_upload，仅本地书籍可见）
                    if (book.isLocal)
                      const PopupMenuItem(value: 'upload', child: Text('上传到远程')),
                    const PopupMenuItem(value: 'refresh', child: Text('刷新')),
                    if (state.bookSource?.loginUrl != null &&
                        state.bookSource!.loginUrl!.isNotEmpty)
                      const PopupMenuItem(value: 'login', child: Text('登录')),
                    const PopupMenuItem(value: 'top', child: Text('置顶')),
                    if (state.bookSource != null)
                      const PopupMenuItem(
                        value: 'set_source_variable',
                        child: Text('设置源变量'),
                      ),
                    if (state.bookSource != null)
                      const PopupMenuItem(
                        value: 'set_book_variable',
                        child: Text('设置书籍变量'),
                      ),
                    const PopupMenuItem(
                      value: 'copy_book_url',
                      child: Text('复制书籍URL'),
                    ),
                    const PopupMenuItem(
                      value: 'copy_toc_url',
                      child: Text('复制目录URL'),
                    ),
                    if (state.bookSource != null)
                      CheckedPopupMenuItem(
                        value: 'can_update',
                        checked: book.canUpdate,
                        child: const Text('允许更新'),
                      ),
                    // 分割长章节（对应原项目 menu_split_long_chapter，仅本地TXT显示）
                    if (book.isLocalTxt)
                      CheckedPopupMenuItem(
                        value: 'split_long_chapter',
                        checked: book.getSplitLongChapter(),
                        child: const Text('分割长章节'),
                      ),
                    // 删除提醒（对应原项目 menu_delete_alert，checkable）
                    CheckedPopupMenuItem(
                      value: 'delete_alert',
                      checked: LocalConfig.bookInfoDeleteAlert,
                      child: const Text('删除提醒'),
                    ),
                    const PopupMenuItem(
                      value: 'clear_cache',
                      child: Text('清除缓存'),
                    ),
                    // 日志（对应原项目 menu_log）
                    const PopupMenuItem(value: 'log', child: Text('日志')),
                  ],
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
                    // 简介
                    _buildIntroSection(book),

                    const SizedBox(height: 24),

                    // 书籍信息（含内联按钮：换源、查看目录、换组）
                    _buildBookInfoSection(book, state.bookSource, state),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
      // 底部操作栏（对应原项目 fl_action，包含 tvShelf + tvRead）
      bottomNavigationBar: BottomAppBar(
        padding: EdgeInsets.zero,
        child: Row(
          children: [
            // 加入/移出书架按钮（对应原项目 tvShelf）
            Expanded(
              child: SizedBox(
                height: 50,
                child: InkWell(
                  onTap: () => _toggleBookshelf(book, state.inBookshelf),
                  child: Center(
                    child: Text(
                      state.inBookshelf ? '移出书架' : '加入书架',
                      style: TextStyle(
                        fontSize: 15,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // 阅读按钮（对应原项目 tvRead，AccentBgTextView 强调色背景）
            Expanded(
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.zero,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openReader(),
                    child: Center(
                      child: Text(
                        '阅读',
                        style: TextStyle(
                          fontSize: 15,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
        // 对应原项目 ScrollTextView，使用 SingleChildScrollView + SelectableText 实现可滚动可选中
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 200),
          child: SingleChildScrollView(
            child: SelectableText(
              book.getDisplayIntro() ?? '暂无简介',
              focusNode: _introFocusNode,
              // 对应原项目 binding.tvIntro.hasSelection()
              // 用于 dispatchTouchEvent 中判断是否有选中文本
              onSelectionChanged: (selection, cause) {
                _introHasSelection = !selection.isCollapsed;
              },
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.8),
                height: 1.6,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBookInfoSection(Book book, BookSource? bookSource, BookInfoState state) {
    final accentColor = Theme.of(context).colorScheme.primary;
    final onAccentColor = Theme.of(context).colorScheme.onPrimary;

    // 获取类型标签列表（对应原项目 BaseBook.getKindList()，字数+类型合并为标签）
    final kindList = book.getKindList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 信息行列表（对应原项目 ll_info，顺序：作者→书源→最新章节→分组→目录）
        Card(
          child: Column(
            children: [
              // 作者行（对应原项目 tv_author，图标 ic_author，格式"作者：xxx"）
              _buildInfoRow('作者', book.author, icon: Icons.person_outline),
              const Divider(height: 1),
              // 书源名称 + 换源按钮（对应原项目 tvOrigin + tvChangeSource，图标 ic_web_outline）
              InkWell(
                onTap: () => _editSource(book, bookSource),
                child: _buildInfoRowWithAction(
                  label: '书源',
                  value: book.originName,
                  actionText: '换源',
                  accentColor: accentColor,
                  onAccentColor: onAccentColor,
                  onActionTap: () => _changeSource(book),
                  icon: Icons.language,
                ),
              ),
              const Divider(height: 1),
              // 最新章节（对应原项目 tvLasted，格式"最新：xxx"，图标 ic_book_last）
              _buildInfoRow('最新', book.latestChapterTitle ?? '未知', icon: Icons.explore),
              const Divider(height: 1),
              // 分组 + 换组按钮（对应原项目 tvGroup + tvChangeGroup，图标 ic_groups）
              _buildInfoRowWithAction(
                label: '分组',
                value: _getGroupLabel(state),
                actionText: '换组',
                accentColor: accentColor,
                onAccentColor: onAccentColor,
                onActionTap: () => _changeGroup(book),
                icon: Icons.account_tree_outlined,
              ),
              const Divider(height: 1),
              // 目录 + 查看目录按钮（对应原项目 tvToc + tvTocView，图标 ic_folder_open）
              _buildInfoRowWithAction(
                label: '目录',
                value: '共 ${book.totalChapterNum} 章',
                actionText: '查看',
                accentColor: accentColor,
                onAccentColor: onAccentColor,
                onActionTap: () => _viewToc(),
                icon: Icons.folder_open,
              ),
            ],
          ),
        ),
        // 类型标签栏（对应原项目 lb_kind LabelsBar，字数+类型合并为标签展示）
        if (kindList.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: kindList.map((kind) => Chip(
              label: Text(kind, style: const TextStyle(fontSize: 12)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 4),
            )).toList(),
          ),
        ],
      ],
    );
  }

  /// 构建带内联操作按钮的信息行（对应原项目 AccentBgTextView 样式）
  Widget _buildInfoRowWithAction({
    required String label,
    required String value,
    required String actionText,
    required Color accentColor,
    required Color onAccentColor,
    required VoidCallback onActionTap,
    IconData? icon,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // 前导图标（对应原项目 ic_author/ic_web_outline/ic_book_last/ic_groups/ic_folder_open）
          if (icon != null) ...[
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 56,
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
          const SizedBox(width: 8),
          // 内联操作按钮（对应原项目 AccentBgTextView）
          Material(
            color: accentColor,
            borderRadius: BorderRadius.circular(2),
            child: InkWell(
              onTap: onActionTap,
              borderRadius: BorderRadius.circular(2),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                child: Text(
                  actionText,
                  style: TextStyle(
                    fontSize: 13,
                    color: onAccentColor,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          // 前导图标（对应原项目 ic_author/ic_web_outline/ic_book_last/ic_groups/ic_folder_open）
          if (icon != null) ...[
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 56,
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

  /// 获取分组按钮标签（对应原项目 BookInfoActivity.upGroup Line 409-421）
  String _getGroupLabel(BookInfoState state) {
    final book = state.book;
    if (book == null) return '分组';

    final groupName = state.groupName;
    if (groupName == null || groupName.isEmpty) {
      // 没有分组名称时，本地书籍显示"本地无分组"，其他显示"未分组"
      return book.isLocal ? '本地无分组' : '未分组';
    }
    return groupName;
  }

  /// 处理菜单操作（对应原项目 onCompatOptionsItemSelected）
  void _handleMenuAction(String action, Book book) {
    final notifier = ref.read(bookInfoProvider.notifier);
    switch (action) {
      case 'upload':
        // 对应原项目 BookInfoActivity menu_upload
        if (book.origin.startsWith(BookType.webDavTag)) {
          // 已有远程URL，弹出确认对话框
          showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('提示'),
              content: const Text('确定上传？'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('取消'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('确定'),
                ),
              ],
            ),
          ).then((confirmed) {
            if (confirmed == true) {
              _uploadBook(book);
            }
          });
        } else {
          // 没有远程URL，直接上传
          _uploadBook(book);
        }
        break;
      case 'refresh':
        notifier.refreshBook(book);
        break;
      case 'login':
        final bookSource = ref.read(bookInfoProvider).bookSource;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => SourceLoginActivity(
              sourceKey: bookSource?.bookSourceUrl ?? '',
              sourceType: 'bookSource',
            ),
          ),
        );
        break;
      case 'top':
        notifier.topBook();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已置顶')));
        break;
      case 'set_source_variable':
        _setSourceVariable();
        break;
      case 'set_book_variable':
        _setBookVariable(book);
        break;
      case 'copy_book_url':
        Clipboard.setData(ClipboardData(text: book.bookUrl));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已复制书籍URL')));
        break;
      case 'copy_toc_url':
        Clipboard.setData(ClipboardData(text: book.tocUrl));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已复制目录URL')));
        break;
      case 'can_update':
        book.canUpdate = !book.canUpdate;
        if (ref.read(bookInfoProvider).inBookshelf) {
          if (!book.canUpdate) {
            book.removeType([BookType.updateError]);
          }
          notifier.saveBook(book);
        }
        setState(() {});
        break;
      case 'split_long_chapter':
        // 对应原项目 menu_split_long_chapter Line 253-260
        final newSplit = !book.getSplitLongChapter();
        book.setSplitLongChapter(newSplit);
        notifier.loadBookInfo(book, canReName: false);
        if (!newSplit) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('关闭分割长章节后加载内容可能需要更多时间')));
        }
        setState(() {});
        break;
      case 'clear_cache':
        notifier.clearCache();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('缓存已清除')));
        break;
      case 'delete_alert':
        // 对应原项目 menu_delete_alert Line 268
        LocalConfig.bookInfoDeleteAlert = !LocalConfig.bookInfoDeleteAlert;
        setState(() {});
        break;
      case 'log':
        // 对应原项目 menu_log Line 257
        showDialog(
          context: context,
          builder: (context) => const AppLogDialog(),
        );
        break;
    }
  }

  /// 上传书籍到WebDav（对应原项目 BookInfoActivity.upLoadBook）
  Future<void> _uploadBook(Book book) async {
    // 显示加载对话框
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text('上传中...', style: Theme.of(ctx).textTheme.titleMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    try {
      final bookWebDav = AppWebDav().defaultBookWebDav;
      if (bookWebDav == null) {
        if (!mounted) return;
        Navigator.of(context).pop(); // 关闭加载对话框
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('未配置WebDav')));
        return;
      }
      await bookWebDav.upload(book);
      book.lastCheckTime = DateTime.now().millisecondsSinceEpoch;
      await ref.read(bookInfoProvider.notifier).saveBook(book);
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('上传成功')));
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // 关闭加载对话框
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  /// 换封面（对应原项目 ivCover.setOnClickListener Line 423-428）
  void _changeCover(Book book) {
    showDialog(
      context: context,
      builder: (context) => ChangeCoverDialog(
        bookName: book.name,
        bookAuthor: book.author,
        onCoverSelected: (coverUrl) {
          if (mounted) {
            ref.read(bookInfoProvider.notifier).updateCover(coverUrl);
          }
        },
      ),
    );
  }

  /// 分享书籍（对应原项目 menu_share_it）
  void _shareBook(Book book) {
    final text = '${book.name}\n${book.author}\n${book.bookUrl}';
    SharePlus.instance.share(ShareParams(text: text));
  }

  /// 设置源变量（对应原项目 menu_set_source_variable）
  void _setSourceVariable() {
    final source = ref.read(bookInfoProvider).bookSource;
    if (source == null) return;

    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: '设置源变量',
        variableKey: source.bookSourceUrl,
        variable: source.getVariable(),
        comment: source.getDisplayVariableComment('源变量可在js中通过source.getVariable()获取'),
        callback: _SourceVariableCallback(ref),
      ),
    );
  }

  /// 设置书籍变量（对应原项目 menu_set_book_variable）
  void _setBookVariable(Book book) {
    final source = ref.read(bookInfoProvider).bookSource;
    if (source == null) return;

    showDialog(
      context: context,
      builder: (context) => VariableDialog(
        title: '设置书籍变量',
        variableKey: book.bookUrl,
        variable: book.getVariable('custom'),
        comment: source.getDisplayVariableComment('书籍变量可在js中通过book.getVariable("custom")获取'),
        callback: _BookVariableCallback(ref, book),
      ),
    );
  }

  /// 加入/移出书架（对应原项目 tvShelf.setOnClickListener）
  Future<void> _toggleBookshelf(Book book, bool inBookshelf) async {
    if (inBookshelf) {
      // 移出书架
      _confirmDelete(book);
    } else {
      // 加入书架
      await ref.read(bookInfoProvider.notifier).addToBookshelf();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已加入书架')));
      }
    }
  }

  /// 分组选择（对应原项目 tvChangeGroup.setOnClickListener）
  Future<void> _changeGroup(Book book) async {
    final result = await showDialog<int>(
      context: context,
      builder: (context) => GroupSelectDialog(groupId: book.group),
    );

    if (result != null && mounted) {
      book.group = result;

      // 如果不在书架且 groupId > 0，自动加入书架（对应原项目 BookInfoActivity 分组选择后自动加入书架逻辑）
      if (!ref.read(bookInfoProvider).inBookshelf && result > 0) {
        await ref.read(bookInfoProvider.notifier).addToBookshelf();
        if (!mounted) return;
        // 加入书架后再设置分组
        book.group = result;
        await ref.read(bookInfoProvider.notifier).saveBook(book);
        if (!mounted) return;
        // 重新加载分组名称
        await ref.read(bookInfoProvider.notifier).loadGroup(result);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已加入书架并设置分组')),
        );
        setState(() {});
      } else {
        await ref.read(bookInfoProvider.notifier).saveBook(book);
        // 重新加载分组名称
        await ref.read(bookInfoProvider.notifier).loadGroup(result);
        if (mounted) {
          setState(() {});
        }
      }
    }
  }

  /// 点击书源名称跳转编辑（对应原项目 tvOrigin.setOnClickListener）
  void _editSource(Book book, BookSource? bookSource) {
    if (book.isLocal) return;
    if (bookSource == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书源不存在')));
      return;
    }
    // 跳转到书源编辑页（对应原项目 editSourceResult.launch）
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => BookSourceEditActivity(
          bookSourceUrl: book.origin,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Book book) async {
    // 对应原项目 BookInfoActivity.deleteBook Line 580-618
    if (LocalConfig.bookInfoDeleteAlert) {
      // 显示确认对话框（带删除原文件选项）
      bool deleteOriginal = LocalConfig.deleteBookOriginal;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('确认删除'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('确定要删除《${book.name}》吗？'),
                // 对于本地书籍显示"同时删除原文件"选项（对应原项目 Line 586-596）
                if (book.isLocal)
                  CheckboxListTile(
                    value: deleteOriginal,
                    title: const Text('删除原文件'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (value) {
                      setDialogState(() {
                        deleteOriginal = value ?? false;
                      });
                    },
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () {
                  // 保存删除原文件选项（对应原项目 Line 606-608）
                  if (book.isLocal) {
                    LocalConfig.deleteBookOriginal = deleteOriginal;
                  }
                  Navigator.pop(context, true);
                },
                child: const Text('删除'),
              ),
            ],
          ),
        ),
      );

      if (confirmed == true && mounted) {
        await ref.read(bookInfoProvider.notifier).deleteBook(
          deleteOriginal: book.isLocal ? LocalConfig.deleteBookOriginal : false,
        );
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('已删除')));
        }
      }
    } else {
      // 不显示确认提示，直接删除（对应原项目 Line 614-617）
      await ref.read(bookInfoProvider.notifier).deleteBook(
        deleteOriginal: book.isLocal ? LocalConfig.deleteBookOriginal : false,
      );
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

  void _viewToc() {
    // 打开目录页面（对应原项目 Line 569）
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    showModalBottomSheet<TocActivityResult>(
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
    ).then((result) {
      // 目录选择后跳转阅读（对应原项目 BookInfoActivity 中目录选择后跳转阅读的逻辑）
      if (result != null && mounted) {
        _openReaderAtChapter(result.index, result.chapterPos);
      }
    });
  }

  /// 跳转到指定章节阅读（对应原项目目录选择后跳转阅读）
  Future<void> _openReaderAtChapter(int chapterIndex, int chapterPos) async {
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    // 更新阅读进度
    book.durChapterIndex = chapterIndex;
    book.durChapterPos = chapterPos;
    if (chapterIndex < state.chapterList.length) {
      book.durChapterTitle = state.chapterList[chapterIndex].title;
    }

    // 如果在书架，保存进度
    if (state.inBookshelf) {
      await ref.read(bookInfoProvider.notifier).saveBook(book);
    }

    if (mounted) {
      openReadBook(context, book: book, inBookshelf: state.inBookshelf);
    }
  }

  void _openReader() async {
    final state = ref.read(bookInfoProvider);
    final book = state.book;
    if (book == null) return;

    // 如果不在书架，先保存再跳转（对应原项目 BookInfoActivity 阅读按钮逻辑）
    if (!state.inBookshelf) {
      // 添加 notShelf 标记（对应原项目 Book.addType(BookType.notShelf)）
      book.addType([BookType.notShelf]);
      // 保存书籍和章节列表
      await ref.read(bookInfoProvider.notifier).saveBook(book);
      if (state.chapterList.isNotEmpty) {
        await appDb.bookChapterDao.insertChapter(chaptersList: state.chapterList);
      }
    }

    if (mounted) {
      openReadBook(context, book: book, inBookshelf: state.inBookshelf);
    }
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
}

/// 书源变量设置回调（对应原项目 VariableDialog.Callback）
class _SourceVariableCallback implements VariableDialogCallback {
  final WidgetRef ref;
  _SourceVariableCallback(this.ref);

  @override
  void setVariable(String key, String? variable) {
    final source = ref.read(bookInfoProvider).bookSource;
    source?.setVariable(variable);
  }
}

/// 书籍变量设置回调（对应原项目 VariableDialog.Callback）
class _BookVariableCallback implements VariableDialogCallback {
  final WidgetRef ref;
  final Book book;
  _BookVariableCallback(this.ref, this.book);

  @override
  void setVariable(String key, String? variable) {
    book.putVariable('custom', variable);
  }
}
