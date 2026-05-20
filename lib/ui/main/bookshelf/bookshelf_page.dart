/// 书架页面 - 对应原 Android 项目的 BookshelfFragment
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'bookshelf_view_model.dart';
import 'package:legado_flutter/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/ui/book/import/local/import_local_activity.dart'; // ImportBookScreen
import 'package:legado_flutter/ui/book/import/remote/remote_book_activity.dart'; // RemoteBookActivity
import 'package:legado_flutter/ui/book/cache/cache_activity.dart'; // CacheActivity
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/ui/book/info/book_info_activity.dart'; // BookInfoActivity
import 'package:legado_flutter/ui/book/read/read_activity.dart'; // TextReaderActivity
import 'package:legado_flutter/constants/event_bus.dart'; // postEvent, EventBus
// AboutActivity (for AppLogDialog)
import 'package:legado_flutter/ui/about/app_log_dialog.dart'; // AppLogDialog
import 'package:legado_flutter/ui/book/group/group_manage_dialog.dart'; // GroupManageDialog
import 'package:legado_flutter/ui/main/main_view_model.dart'; // MainViewModel
import 'package:file_selector/file_selector.dart' as fs; // 文件选择器
import 'package:legado_flutter/ui/widget/dialog/wait_dialog.dart'; // WaitDialog
import 'package:legado_flutter/ui/book/manage/bookshelf_manage_activity.dart'; // BookshelfManageActivity
import 'style1/books/base_books_adapter.dart'
    as books_adapter; // BookItem, BaseBooksAdapterCallback
import 'style1/books/books_fragment.dart'
    as books_frag; // BooksFragment, BookshelfStyle

/// 书架页面
class BookshelfPage extends ConsumerWidget {
  const BookshelfPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(bookshelfProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('书架'),
        actions: [
          // 搜索按钮（对应原项目 Line 97: R.id.menu_search）
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              );
            },
          ),
          // 更多菜单按钮 - 使用 PopupMenuButton 在按钮下方弹出（对应原项目 overflow menu）
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            position: PopupMenuPosition.under, // 在按钮下方弹出
            onSelected: (value) => _handleMenuAction(context, ref, value),
            itemBuilder: (context) {
              // 获取主题颜色，确保图标清晰可见
              final iconColor = Theme.of(context).iconTheme.color;

              return [
                // 1. 更新目录（对应原项目 Line 98: R.id.menu_update_toc）
                PopupMenuItem<String>(
                  value: 'update_toc',
                  child: Row(
                    children: [
                      Icon(Icons.refresh, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('更新目录'),
                    ],
                  ),
                ),
                // 2. 添加本地书籍（对应原项目 Line 101: R.id.menu_add_local）
                PopupMenuItem<String>(
                  value: 'add_local',
                  child: Row(
                    children: [
                      Icon(Icons.add, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('添加本地书籍'),
                    ],
                  ),
                ),
                // 3. 远程书籍（对应原项目 Line 96: R.id.menu_remote）
                PopupMenuItem<String>(
                  value: 'remote_book',
                  child: Row(
                    children: [
                      Icon(Icons.cloud, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('远程书籍'),
                    ],
                  ),
                ),
                // 4. 添加URL书籍（对应原项目 Line 102: R.id.menu_add_url）
                PopupMenuItem<String>(
                  value: 'add_url',
                  child: Row(
                    children: [
                      Icon(Icons.link, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('添加URL书籍'),
                    ],
                  ),
                ),
                // 5. 书架管理（对应原项目 Line 103-105: R.id.menu_bookshelf_manage）
                PopupMenuItem<String>(
                  value: 'bookshelf_manage',
                  child: Row(
                    children: [
                      Icon(Icons.manage_accounts, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('书架管理'),
                    ],
                  ),
                ),
                // 6. 缓存管理（对应原项目 Line 107-109: R.id.menu_download）
                PopupMenuItem<String>(
                  value: 'cache',
                  child: Row(
                    children: [
                      Icon(Icons.download, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('缓存管理'),
                    ],
                  ),
                ),
                // 7. 分组管理（对应原项目 Line 100: R.id.menu_group_manage）
                PopupMenuItem<String>(
                  value: 'group_manage',
                  child: Row(
                    children: [
                      Icon(Icons.group, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('分组管理'),
                    ],
                  ),
                ),
                // 8. 书架布局（对应原项目 Line 99: R.id.menu_bookshelf_layout）
                PopupMenuItem<String>(
                  value: 'layout',
                  child: Row(
                    children: [
                      Icon(Icons.view_quilt, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('书架布局'),
                    ],
                  ),
                ),
                // 9. 导出书架（对应原项目 Line 111-117: R.id.menu_export_bookshelf）
                PopupMenuItem<String>(
                  value: 'export',
                  child: Row(
                    children: [
                      Icon(Icons.upload, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('导出书架'),
                    ],
                  ),
                ),
                // 10. 导入书架（对应原项目 Line 119: R.id.menu_import_bookshelf）
                PopupMenuItem<String>(
                  value: 'import',
                  child: Row(
                    children: [
                      Icon(Icons.import_export, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('导入书架'),
                    ],
                  ),
                ),
                // 11. 日志（对应原项目 Line 120: R.id.menu_log）
                PopupMenuItem<String>(
                  value: 'log',
                  child: Row(
                    children: [
                      Icon(Icons.bug_report, size: 20, color: iconColor),
                      const SizedBox(width: 12),
                      const Text('日志'),
                    ],
                  ),
                ),
              ];
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // 书架列表/网格视图（对应原项目 BaseBookshelfFragment 的不同样式）
          // 根据 AppConfig.bookshelfLayout 选择 grid 或 list 样式
          Consumer(
            builder: (context, ref, child) {
              final state = ref.watch(bookshelfProvider);
              final books = state.books;

              // 将 Book 转换为 BookItem
              final bookItems = books.map((book) {
                return books_adapter.BookItem(
                  bookUrl: book.bookUrl,
                  name: book.name,
                  author: book.author,
                  coverUrl: book.coverUrl,
                  durChapterIndex: book.durChapterIndex,
                  totalChapterNum: book.totalChapterNum,
                  isLocal: book.isLocal,
                );
              }).toList();

              // 获取书架布局样式（0=grid, 1=list）
              // 对应原项目 AppConfig.bookshelfLayout
              final layoutStyle = AppConfig.instance.bookshelfLayout == 0
                  ? books_frag.BookshelfStyle.grid
                  : books_frag.BookshelfStyle.list;

              return books_frag.BooksFragment(
                books: bookItems,
                style: layoutStyle,
                callback: _BookshelfPageCallback(ref, context),
              );
            },
          ),

          // 显示添加进度
          if (state.addBookProgress >= 0)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('正在添加书籍...'),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: null, // 不确定进度
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          // 显示添加书籍对话框（对应原项目 Line 148-163: showAddBookByUrlAlert）
          _showAddBookDialog(context, ref);
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  /// 显示添加书籍对话框（对应原项目 Line 148-163: showAddBookByUrlAlert）
  void _showAddBookDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('添加书籍'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: '输入书籍 URL（每行一个）'),
          maxLines: 5,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              final urls = controller.text.trim();
              if (urls.isEmpty) {
                Navigator.pop(dialogContext);
                return;
              }

              // 关闭对话框
              Navigator.pop(dialogContext);

              // 显示等待对话框（对应原项目 Line 156-158: waitDialog.show()）
              showWaitDialog(
                context,
                message: '添加中...',
                onCancel: () {
                  // 取消添加任务（对应原项目 setOnCancelListener）
                  ref.read(bookshelfProvider.notifier).cancelAddBookJob();
                },
              );

              try {
                // 调用 ViewModel 的 addBookByUrl 方法
                final viewModel = ref.read(bookshelfProvider.notifier);
                await viewModel.addBookByUrl(urls);

                // 重新加载书籍列表
                await viewModel.loadBooks();

                // 隐藏等待对话框
                if (context.mounted) {
                  hideWaitDialog(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(const SnackBar(content: Text('添加成功')));
                }
              } catch (e) {
                // 隐藏等待对话框并显示错误
                if (context.mounted) {
                  hideWaitDialog(context);
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
                }
              }
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 处理菜单项点击事件
  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    String action,
  ) async {
    switch (action) {
      case 'update_toc':
        // 对应原项目 Line 98: R.id.menu_update_toc -> activityViewModel.upToc(books)
        final books = ref.read(bookshelfProvider).books;
        if (books.isNotEmpty) {
          // 调用 MainViewModel 的 upToc 方法（对应原项目 activityViewModel.upToc）
          ref.read(mainViewModelProvider.notifier).upToc(books);

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('已添加 ${books.length} 本书籍到更新队列')),
          );
        } else {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('书架为空，无需更新')));
        }
        break;
      case 'add_local':
        // 对应原项目 Line 101: R.id.menu_add_local -> startActivity<ImportBookActivity>()
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const ImportBookScreen()));
        break;
      case 'remote_book':
        // 对应原项目 Line 96: R.id.menu_remote -> startActivity<RemoteBookActivity>()
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const RemoteBookActivity()));
        break;
      case 'add_url':
        _showAddBookDialog(context, ref);
        break;
      case 'bookshelf_manage':
        // 对应原项目 Line 103-105: R.id.menu_bookshelf_manage -> startActivity<BookshelfManageActivity>()
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const BookshelfManageActivity(groupId: -1),
          ),
        );
        break;
      case 'cache':
        // 对应原项目 Line 107-109: R.id.menu_download -> startActivity<CacheActivity>
        Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const CacheActivity()));
        break;
      case 'group_manage':
        // 对应原项目 Line 100: R.id.menu_group_manage -> showGroupManageDialog()
        _showGroupManageDialog(context);
        break;
      case 'layout':
        // 对应原项目 Line 99: R.id.menu_bookshelf_layout -> configBookshelf()
        _showConfigDialog(context, ref);
        break;
      case 'export':
        // 对应原项目 Line 111-117: R.id.menu_export_bookshelf -> viewModel.exportBookshelf(books)
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);

        navigator.pop();

        final viewModel = ref.read(bookshelfProvider.notifier);
        final books = ref.read(bookshelfProvider).books;

        if (books.isEmpty) {
          messenger.showSnackBar(const SnackBar(content: Text('书架为空，无法导出')));
          return;
        }

        try {
          await viewModel.exportBookshelf(books, (filePath) {
            messenger.showSnackBar(SnackBar(content: Text('导出成功: $filePath')));
          });
        } catch (e) {
          messenger.showSnackBar(SnackBar(content: Text('导出失败: $e')));
        }
        break;
      case 'import':
        // 对应原项目 Line 119: R.id.menu_import_bookshelf -> importBookshelfAlert(groupId)
        _showImportBookshelfDialog(context, ref, 0); // groupId = 0 表示默认分组
        break;
      case 'log':
        // 对应原项目 Line 120: R.id.menu_log -> showDialogFragment<AppLogDialog>()
        showDialog(
          context: context,
          builder: (dialogContext) => const AppLogDialog(),
        );
        break;
    }
  }

  /// 显示分组管理对话框（对应原项目 Line 242-261: importBookshelfAlert）
  void _showGroupManageDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('分组管理'),
          content: const GroupManageDialog(),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('关闭'),
            ),
          ],
        );
      },
    );
  }
}

/// 书架页面回调实现（对应原项目 BooksFragment.Callback）
class _BookshelfPageCallback implements books_adapter.BaseBooksAdapterCallback {
  final WidgetRef ref;
  final BuildContext context;

  _BookshelfPageCallback(this.ref, this.context);

  @override
  void clickBook(books_adapter.BookItem book) async {
    // 对应原项目 Line 97-100: callBack.open(it) - 打开阅读器
    // 提前捕获 Navigator，避免跨 await 使用 BuildContext
    final navigator = Navigator.of(context);

    // 从数据库获取完整 Book 对象
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) return;

    // 打开阅读器（对应原项目 startActivity<TextReaderActivity>）
    navigator.push(
      MaterialPageRoute(builder: (_) => TextReaderActivity(book: fullBook)),
    );
  }

  @override
  void longClickBook(books_adapter.BookItem book) async {
    // 对应原项目 Line 103-107: callBack.openBookInfo(it) - 打开书籍详情页
    // 提前捕获 Navigator，避免跨 await 使用 BuildContext
    final navigator = Navigator.of(context);

    // 从数据库获取完整 Book 对象
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) return;

    // 打开书籍详情页（对应原项目 startActivity<BookInfoActivity>）
    navigator.push(
      MaterialPageRoute(
        builder: (_) => BookInfoActivity(
          bookUrl: fullBook.bookUrl,
          name: fullBook.name,
          author: fullBook.author,
        ),
      ),
    );
  }
}

/// 显示书架配置对话框（对应原项目 Line 166-239: configBookshelf）
void _showConfigDialog(BuildContext context, WidgetRef ref) {
  // 当前配置值（对应原项目 Line 168-190）
  var bookshelfLayout = AppConfig.instance.bookshelfLayout;
  var bookshelfSort = AppConfig.instance.bookshelfSort;
  var bookGroupStyle = AppConfig.instance.bookGroupStyle;
  var showUnread = AppConfig.instance.showUnread;
  var showLastUpdateTime = AppConfig.instance.showLastUpdateTime;
  var showWaitUpCount = AppConfig.instance.showWaitUpCount;
  var showBookshelfFastScroller = AppConfig.instance.showBookshelfFastScroller;

  showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: const Text('书架布局'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 分组样式选择（对应原项目 Line 184 + arrays.xml Line 15-18）
                  const Text(
                    '分组样式',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<int>(
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          bookGroupStyle = value;
                        });
                      }
                    },
                    child: Column(
                      children: [
                        // Tab (对应原项目 arrays.xml Line 16)
                        ListTile(
                          leading: Radio<int>(value: 0),
                          title: const Text('标签式'),
                        ),
                        // Folder (对应原项目 arrays.xml Line 17)
                        ListTile(
                          leading: Radio<int>(value: 1),
                          title: const Text('文件夹式'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  // 显示选项（对应原项目 Line 185-188）
                  const Text(
                    '显示选项',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  CheckboxListTile(
                    title: const Text('显示未读章节数'),
                    value: showUnread,
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          showUnread = value;
                        });
                      }
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('显示最后更新时间'),
                    value: showLastUpdateTime,
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          showLastUpdateTime = value;
                        });
                      }
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('显示待更新数量'),
                    value: showWaitUpCount,
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          showWaitUpCount = value;
                        });
                      }
                    },
                  ),
                  CheckboxListTile(
                    title: const Text('显示快速滚动条'),
                    value: showBookshelfFastScroller,
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          showBookshelfFastScroller = value;
                        });
                      }
                    },
                  ),
                  const Divider(),
                  // 布局样式选择（对应原项目 Line 189 + dialog_bookshelf_config.xml Line 86-121）
                  const Text(
                    '视图',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<int>(
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          bookshelfLayout = value;
                        });
                      }
                    },
                    child: Column(
                      children: [
                        // layout_list (对应原项目 strings.xml Line 60)
                        ListTile(
                          leading: Radio<int>(value: 0),
                          title: const Text('列表'),
                        ),
                        // layout_grid3 (对应原项目 strings.xml Line 61)
                        ListTile(
                          leading: Radio<int>(value: 1),
                          title: const Text('网格3列'),
                        ),
                        // layout_grid4 (对应原项目 strings.xml Line 62)
                        ListTile(
                          leading: Radio<int>(value: 2),
                          title: const Text('网格4列'),
                        ),
                        // layout_grid5 (对应原项目 strings.xml Line 63)
                        ListTile(
                          leading: Radio<int>(value: 3),
                          title: const Text('网格5列'),
                        ),
                        // layout_grid6 (对应原项目 strings.xml Line 64)
                        ListTile(
                          leading: Radio<int>(value: 4),
                          title: const Text('网格6列'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
                  // 排序方式选择（对应原项目 Line 190 + arrays.xml Line 20-28 + strings.xml Line 246-249, 1144-1145）
                  const Text(
                    '排序',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  RadioGroup<int>(
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          bookshelfSort = value;
                        });
                      }
                    },
                    child: Column(
                      children: [
                        // text_default (对应原项目 arrays.xml Line 21)
                        ListTile(
                          leading: Radio<int>(value: 0),
                          title: const Text('默认'),
                        ),
                        // bookshelf_px_0: By recent list (对应原项目 strings.xml Line 246)
                        ListTile(
                          leading: Radio<int>(value: 1),
                          title: const Text('最近阅读'),
                        ),
                        // bookshelf_px_1: By update time (对应原项目 strings.xml Line 247)
                        ListTile(
                          leading: Radio<int>(value: 2),
                          title: const Text('更新时间'),
                        ),
                        // bookshelf_px_2: By book title (对应原项目 strings.xml Line 248)
                        ListTile(
                          leading: Radio<int>(value: 3),
                          title: const Text('书名'),
                        ),
                        // bookshelf_px_3: By sort manually (对应原项目 strings.xml Line 249)
                        ListTile(
                          leading: Radio<int>(value: 4),
                          title: const Text('手动排序'),
                        ),
                        // bookshelf_px_4: Comprehensive (对应原项目 strings.xml Line 1144)
                        ListTile(
                          leading: Radio<int>(value: 5),
                          title: const Text('综合排序'),
                        ),
                        // bookshelf_px_5: Sort by author (对应原项目 strings.xml Line 1145)
                        ListTile(
                          leading: Radio<int>(value: 6),
                          title: const Text('按作者排序'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('取消'),
              ),
              TextButton(
                onPressed: () {
                  // 保存配置（对应原项目 Line 194-235）
                  var notifyMain = false;
                  var recreate = false;

                  // 保存分组样式（对应原项目 Line 197-200）
                  if (AppConfig.instance.bookGroupStyle != bookGroupStyle) {
                    AppConfig.instance.bookGroupStyle = bookGroupStyle;
                    notifyMain = true;
                  }

                  // 保存显示选项（对应原项目 Line 201-216）
                  if (AppConfig.instance.showUnread != showUnread) {
                    AppConfig.instance.showUnread = showUnread;
                    postEvent(EventBus.bookshelfRefresh, ''); // 对应原项目 Line 203
                  }
                  if (AppConfig.instance.showLastUpdateTime !=
                      showLastUpdateTime) {
                    AppConfig.instance.showLastUpdateTime = showLastUpdateTime;
                    postEvent(EventBus.bookshelfRefresh, ''); // 对应原项目 Line 207
                  }
                  if (AppConfig.instance.showWaitUpCount != showWaitUpCount) {
                    AppConfig.instance.showWaitUpCount = showWaitUpCount;
                    // 调用 MainViewModel._postUpBooksLiveData(true) - 对应原项目 Line 211
                    ref
                        .read(mainViewModelProvider.notifier)
                        .postUpBooksLiveData(reset: true);
                  }
                  if (AppConfig.instance.showBookshelfFastScroller !=
                      showBookshelfFastScroller) {
                    AppConfig.instance.showBookshelfFastScroller =
                        showBookshelfFastScroller;
                    postEvent(EventBus.bookshelfRefresh, ''); // 对应原项目 Line 215
                  }

                  // 保存排序方式（对应原项目 Line 217-220）
                  if (AppConfig.instance.bookshelfSort != bookshelfSort) {
                    AppConfig.instance.bookshelfSort = bookshelfSort;
                  }

                  // 保存布局样式（对应原项目 Line 221-229）
                  if (AppConfig.instance.bookshelfLayout != bookshelfLayout) {
                    AppConfig.instance.bookshelfLayout = bookshelfLayout;
                    recreate = true;
                  }

                  Navigator.of(context).pop();

                  // 重新加载书籍列表以应用新排序
                  ref.read(bookshelfProvider.notifier).loadBooks();

                  // 发送事件通知（对应原项目 Line 230-234）
                  if (recreate) {
                    // 布局样式变化，需要重建页面
                    postEvent(EventBus.recreate, '');
                  } else if (notifyMain) {
                    // 分组样式变化，通知主 Activity
                    postEvent(EventBus.notifyMain, false);
                  }
                },
                child: const Text('确定'),
              ),
            ],
          );
        },
      );
    },
  );
}

/// 显示导入书架对话框（对应原项目 Line 242-261: importBookshelfAlert）
///
/// [groupId] - 分组 ID，0 表示默认分组
void _showImportBookshelfDialog(
  BuildContext context,
  WidgetRef ref,
  int groupId,
) {
  final controller = TextEditingController();

  showDialog(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('导入书架'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'url/json'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          // 选择文件按钮（对应原项目 Line 254-259: neutralButton(R.string.select_file)）
          TextButton(
            onPressed: () async {
              // 打开文件选择器（对应原项目 importBookshelf.launch）
              final typeGroup = fs.XTypeGroup(
                label: '书架文件',
                extensions: ['txt', 'json'],
              );

              final file = await fs.openFile(acceptedTypeGroups: [typeGroup]);
              if (file == null || !dialogContext.mounted) return;

              Navigator.of(dialogContext).pop();

              try {
                // 读取文件内容
                final bytes = await file.readAsBytes();
                final content = String.fromCharCodes(bytes);

                // 调用 viewModel.importBookshelf（对应原项目 Line 250）
                await ref
                    .read(bookshelfProvider.notifier)
                    .importBookshelf(content, groupId);

                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(
                  dialogContext,
                ).showSnackBar(const SnackBar(content: Text('导入成功')));
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(
                  dialogContext,
                ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
              }
            },
            child: const Text('选择文件'),
          ),
          TextButton(
            onPressed: () async {
              final value = controller.text.trim();
              if (value.isEmpty) return;

              Navigator.of(dialogContext).pop();

              // 调用 viewModel.importBookshelf（对应原项目 Line 250）
              try {
                await ref
                    .read(bookshelfProvider.notifier)
                    .importBookshelf(value, groupId);

                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(
                  dialogContext,
                ).showSnackBar(const SnackBar(content: Text('导入成功')));
              } catch (e) {
                if (!dialogContext.mounted) return;
                ScaffoldMessenger.of(
                  dialogContext,
                ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
              }
            },
            child: const Text('确定'),
          ),
        ],
      );
    },
  );
}
