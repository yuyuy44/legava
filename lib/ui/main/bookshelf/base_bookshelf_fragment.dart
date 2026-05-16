/// 基础书架 Fragment Mixin - 对应原 Android 项目的 BaseBookshelfFragment.kt
///
/// **原项目架构**: abstract class BaseBookshelfFragment(layoutId: Int)
/// **Flutter 实现**: mixin BaseBookshelfFragmentMixin< T extends StatefulWidget >
///
/// 提供通用功能：
/// - 菜单处理（12个菜单项）
/// - 配置对话框（configBookshelf）
/// - 数据观察（initBookGroupData, observeLiveBus）
/// - 抽象方法（gotoTop, upGroup, upSort）
library;

import 'dart:async'; // StreamSubscription
import 'dart:io'; // File
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ProviderScope, BuildContextX
import 'package:legado_flutter/constants/app_log.dart'; // AppLog
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/book_group.dart'; // BookGroup
import 'package:legado_flutter/data/entities/book.dart'; // Book
import 'package:legado_flutter/ui/localization_config.dart'; // AppStrings
import 'package:legado_flutter/res/values/app_arrays.dart'; // AppArrays
import 'package:legado_flutter/models/web_book/web_book.dart'; // WebBook
import 'package:legado_flutter/data/entities/book_source.dart'; // BookSource
import 'package:legado_flutter/ui/widget/dialog/wait_dialog.dart'; // showWaitDialog, hideWaitDialog
import 'package:legado_flutter/utils/network_utils.dart'; // NetworkUtils.getBaseUrl
import 'package:legado_flutter/ui/main/bookshelf/bookshelf_view_model.dart'; // bookshelfProvider
import 'package:legado_flutter/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legado_flutter/ui/file/file_picker_dialog.dart'; // FilePickerDialog
import 'package:legado_flutter/ui/file/handle_file_contract.dart'; // HandleFileContract
import 'style1/books/base_books_adapter.dart'; // BookItem

// 导出必要的类型
export 'style1/books/books_fragment.dart' show BookshelfStyle;
export 'style1/books/base_books_adapter.dart' show BookItem;

/// 基础书架 Fragment 回调接口
abstract class BaseBookshelfFragmentCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);

  /// 搜索
  void search();

  /// 分组编辑
  void editGroup();
}

/// 基础书架 Fragment Mixin（对应原项目 BaseBookshelfFragment.kt）
///
/// 使用方式：
/// ```dart
/// class BookshelfFragment1State extends State<BookshelfFragment1>
///     with BaseBookshelfFragmentMixin<BookshelfFragment1> {
///   // 实现抽象方法
///   @override
///   void gotoTop() { /* ... */ }
///
///   @override
///   void upGroup(List<BookGroup> data) { /* ... */ }
///
///   @override
///   void upSort() { /* ... */ }
/// }
/// ```
mixin BaseBookshelfFragmentMixin<T extends StatefulWidget> on State<T> {
  /// 分组 ID（对应原项目 Line 76: abstract val groupId: Long）
  late int groupId;

  /// 书籍列表（对应原项目 Line 77: abstract val books: List< Book >）
  late List<BookItem> books;

  /// 分组数据（对应原项目 Line 78: private var groupsLiveData）
  List<BookGroup> bookGroups = [];

  /// 分组数据流订阅（用于清理资源）
  StreamSubscription<List<BookGroup>>? _groupsSubscription;

  /// 初始化分组数据（对应原项目 Line 124-131: initBookGroupData）
  void initBookGroupData() {
    // 取消之前的订阅（对应原项目 Line 125: groupsLiveData?.removeObservers）
    _groupsSubscription?.cancel();

    // 监听分组数据流（对应原项目 Line 126-130）
    _groupsSubscription = appDb.bookGroupDao.watchShow().listen(
      (data) {
        upGroup(data); // 调用抽象方法更新 UI
      },
      onError: (error) {
        debugPrint('分组数据观察错误: $error');
      },
    );
  }

  /// 清理资源（在 dispose 时调用）
  void disposeBookGroupData() {
    _groupsSubscription?.cancel();
    _groupsSubscription = null;
  }

  /// 更新分组（对应原项目 Line 133: abstract fun upGroup(data: List< BookGroup >)）
  void upGroup(List<BookGroup> data);

  /// 更新排序（对应原项目 Line 135: abstract fun upSort()）
  void upSort();

  /// 回到顶部（对应原项目 Line 87: abstract fun gotoTop()）
  void gotoTop();

  /// 观察 LiveBus 事件（对应原项目 Line 137-145: observeLiveBus）
  void observeLiveBus() {
    // 监听添加书籍进度（对应原项目 Line 138-144）
    // 使用 ProviderScope.containerOf 访问 Provider 容器
    final container = ProviderScope.containerOf(context);
    final state = container.read(bookshelfProvider);

    // 当进度变化时，显示/隐藏等待对话框
    if (state.addBookProgress < 0) {
      // 进度 < 0，隐藏对话框
      hideWaitDialog(context);
    } else {
      // 进度 >= 0，显示对话框
      showWaitDialog(context, message: '添加中... (${state.addBookProgress})');
    }
  }

  /// 显示添加书籍URL对话框（对应原项目 Line 148-163: showAddBookByUrlAlert）
  void showAddBookByUrlAlert() {
    final context = this.context; // 捕获 context，避免跨 await 使用

    showDialog(
      context: context,
      builder: (dialogContext) {
        final controller = TextEditingController();

        return AlertDialog(
          title: Text('add_book_url'.getString(context)), // "添加书籍 URL"
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              hintText: 'url',
              border: OutlineInputBorder(),
            ),
            maxLines: null, // 允许多行输入
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('cancel'.getString(context)), // "取消"
            ),
            TextButton(
              onPressed: () async {
                final url = controller.text.trim();
                if (url.isEmpty) return;

                Navigator.of(dialogContext).pop();

                // 显示等待对话框（对应原项目 Line 156-157）
                final context = this.context;
                if (!context.mounted) return;

                // 获取 BookshelfViewModel 实例
                final container = ProviderScope.containerOf(context);
                final viewModel = container.read(bookshelfProvider.notifier);

                // 显示等待对话框并监听取消事件（对应原项目 Line 81-83）
                // 原项目: waitDialog.setOnCancelListener { viewModel.addBookJob?.cancel() }
                showWaitDialog(
                  context,
                  message: '添加中...',
                  onCancel: () {
                    // 用户取消对话框时，取消 addBookJob
                    viewModel.addBookJob?.cancel();
                  },
                );

                // 调用 addBookByUrl 方法
                await _addBookByUrl(url);

                // 隐藏等待对话框
                if (!context.mounted) return;
                hideWaitDialog(context);
              },
              child: Text('ok'.getString(context)), // "确定"
            ),
          ],
        );
      },
    );
  }

  /// 根据 URL 添加书籍（对应原项目 BookshelfViewModel.addBookByUrl Line 38-100）
  Future<void> _addBookByUrl(String bookUrls) async {
    var successCount = 0;

    try {
      // 获取有 bookUrlPattern 的书源（对应原项目 Line 41-43）
      final hasBookUrlPattern = await appDb.bookSourceDao.hasBookUrlPattern;

      // 分割 URL（支持多行输入）
      final urls = bookUrls.split('\n');

      for (final url in urls) {
        final bookUrl = url.trim();
        if (bookUrl.isEmpty) continue;

        // 检查书籍是否已存在（对应原项目 Line 48-51）
        final existingBook = await appDb.bookDao.getByUrl(bookUrl);
        if (existingBook != null) {
          successCount++;
          continue;
        }

        // 获取 baseUrl（对应原项目 Line 52）
        final baseUrl = NetworkUtils.getBaseUrl(bookUrl);
        if (baseUrl == null) continue;

        // 查找匹配的书源（对应原项目 Line 53-66）
        BookSource? source = await appDb.bookSourceDao.getBookSourceAddBook(
          baseUrl,
        );

        if (source == null) {
          // 尝试匹配 bookUrlPattern（对应原项目 Line 55-64）
          for (final bookSourcePart in hasBookUrlPattern) {
            try {
              final bs = await bookSourcePart.getBookSource();
              if (bs != null &&
                  bs.bookUrlPattern != null &&
                  bs.bookUrlPattern!.isNotEmpty &&
                  RegExp(bs.bookUrlPattern!).hasMatch(bookUrl)) {
                source = bs;
                break;
              }
            } catch (_) {
              // 忽略异常
            }
          }
        }

        if (source == null) continue;

        // 创建 Book 对象（对应原项目 Line 67-71）
        final book = Book(
          bookUrl: bookUrl,
          origin: source.bookSourceUrl,
          originName: source.bookSourceName,
        );

        // 获取书籍信息（对应原项目 Line 72-87）
        try {
          await WebBook.getBookInfoAwait(source, book);

          // 检查是否已有同名书籍（对应原项目 Line 75-84）
          final dbBook = await appDb.bookDao.getByNameAuthor(
            book.name,
            book.author,
          );

          if (dbBook != null) {
            // 迁移书籍（对应原项目 Line 77-80）
            // 获取章节目录
            final toc = await WebBook.getChapterListAwait(source, book);

            // 迁移旧书籍配置到新书籍
            dbBook.migrateTo(book, toc);

            // 保存新书籍
            await appDb.bookDao.insert(book);

            // 保存章节目录
            await appDb.bookChapterDao.insertAll(toc);
          } else {
            // 设置 order 并保存（对应原项目 Line 82-83）
            final minOrder = await appDb.bookDao.getMinOrder();
            book.order = minOrder - 1;
            await appDb.bookDao.insert(book);
          }

          successCount++;

          // 更新进度（对应原项目 Line 86）
          _updateAddBookProgress(successCount);
        } catch (e) {
          debugPrint('添加书籍失败: $e');
        }
      }

      // 显示结果（对应原项目 Line 90-94）
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            successCount > 0 ? 'success'.getString(context) : '添加网址失败',
          ),
        ),
      );
    } catch (e) {
      // 错误处理（对应原项目 Line 95-96）
      AppLog().put('添加网址出错\n$e', error: e, toast: true);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('添加网址出错: $e')));
    } finally {
      // 完成后设置进度为 -1（对应原项目 Line 98）
      _updateAddBookProgress(-1);
    }
  }

  /// 配置书架（对应原项目 Line 166-239: configBookshelf）
  void configBookshelf() {
    final context = this.context; // 捕获 context，避免跨 await 使用

    showDialog(
      context: context,
      builder: (dialogContext) {
        // 当前配置值
        var bookshelfLayout = AppConfig.instance.bookshelfLayout;
        var bookshelfSort = AppConfig.instance.bookshelfSort;
        var bookGroupStyle = AppConfig.instance.bookGroupStyle;
        var showUnread = AppConfig.instance.showUnread;
        var showLastUpdateTime = AppConfig.instance.showLastUpdateTime;
        var showWaitUpCount = AppConfig.instance.showWaitUpCount;
        var showBookshelfFastScroller =
            AppConfig.instance.showBookshelfFastScroller;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text('bookshelf_layout'.getString(context)), // "书架布局"
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 布局样式选择（对应原项目 Line 189）
                    Text(
                      'view'.getString(context), // "视图"
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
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
                          ListTile(
                            leading: Radio<int>(value: 0),
                            title: Text(
                              'layout_list'.getString(context),
                            ), // "列表"
                          ),
                          ListTile(
                            leading: Radio<int>(value: 1),
                            title: Text(
                              'layout_grid3'.getString(context),
                            ), // "网格(3列)"
                          ),
                          ListTile(
                            leading: Radio<int>(value: 2),
                            title: Text(
                              'layout_grid4'.getString(context),
                            ), // "网格(4列)"
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    // 排序方式选择（对应原项目 Line 190）
                    Text(
                      'sort'.getString(context), // "排序"
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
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
                          ListTile(
                            leading: Radio<int>(value: 0),
                            title: Text(
                              'bookshelf_px0'.getString(context),
                            ), // "最近阅读"
                          ),
                          ListTile(
                            leading: Radio<int>(value: 1),
                            title: Text(
                              'bookshelf_px1'.getString(context),
                            ), // "更新时间"
                          ),
                          ListTile(
                            leading: Radio<int>(value: 2),
                            title: Text(
                              'bookshelf_px2'.getString(context),
                            ), // "书名"
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    // 分组样式选择（对应原项目 Line 184）
                    Text(
                      'group_style'.getString(context), // "分组样式"
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // 分组样式下拉选择（对应原项目 Line 184: spGroupStyle）
                    DropdownButtonFormField<int>(
                      initialValue: bookGroupStyle,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      items: AppArrays.groupStyle.asMap().entries.map((entry) {
                        return DropdownMenuItem<int>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            bookGroupStyle = value;
                          });
                        }
                      },
                    ),
                    const Divider(),
                    // 显示未读章节数（对应原项目 Line 185）
                    SwitchListTile(
                      title: Text('show_unread'.getString(context)), // "显示未读标记"
                      value: showUnread,
                      onChanged: (value) {
                        setState(() {
                          showUnread = value;
                        });
                      },
                    ),
                    // 显示最后更新时间（对应原项目 Line 186）
                    SwitchListTile(
                      title: Text(
                        'show_last_update_time'.getString(context),
                      ), // "显示最后更新时间"
                      value: showLastUpdateTime,
                      onChanged: (value) {
                        setState(() {
                          showLastUpdateTime = value;
                        });
                      },
                    ),
                    // 显示等待更新数（对应原项目 Line 187）
                    SwitchListTile(
                      title: Text(
                        'show_wait_up_count'.getString(context),
                      ), // "显示等待更新数"
                      value: showWaitUpCount,
                      onChanged: (value) {
                        setState(() {
                          showWaitUpCount = value;
                        });
                      },
                    ),
                    // 显示书架快速滚动条（对应原项目 Line 188）
                    SwitchListTile(
                      title: Text(
                        'show_bookshelf_fast_scroller'.getString(context),
                      ), // "显示快速滚动条"
                      value: showBookshelfFastScroller,
                      onChanged: (value) {
                        setState(() {
                          showBookshelfFastScroller = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text('cancel'.getString(context)), // "取消"
                ),
                TextButton(
                  onPressed: () {
                    // 保存配置（对应原项目 Line 193-235）
                    var notifyMain = false;
                    var recreate = false;

                    // 保存分组样式（对应原项目 Line 197-200）
                    if (AppConfig.instance.bookGroupStyle != bookGroupStyle) {
                      AppConfig.instance.bookGroupStyle = bookGroupStyle;
                      notifyMain = true;
                    }

                    // 保存显示未读（对应原项目 Line 201-204）
                    if (AppConfig.instance.showUnread != showUnread) {
                      AppConfig.instance.showUnread = showUnread;
                      postEvent(EventBus.bookshelfRefresh, "");
                    }

                    // 保存显示最后更新时间（对应原项目 Line 205-208）
                    if (AppConfig.instance.showLastUpdateTime !=
                        showLastUpdateTime) {
                      AppConfig.instance.showLastUpdateTime =
                          showLastUpdateTime;
                      postEvent(EventBus.bookshelfRefresh, "");
                    }

                    // 保存显示等待更新数（对应原项目 Line 209-212）
                    if (AppConfig.instance.showWaitUpCount != showWaitUpCount) {
                      AppConfig.instance.showWaitUpCount = showWaitUpCount;
                      // 发送书架刷新事件（对应原项目 activityViewModel.postUpBooksLiveData(true)）
                      // 原项目通过 LiveData 通知 UI 更新等待更新数
                      // Flutter 中通过 EventBus 发送刷新事件，效果等效
                      postEvent(EventBus.bookshelfRefresh, "");
                    }

                    // 保存显示快速滚动条（对应原项目 Line 213-216）
                    if (AppConfig.instance.showBookshelfFastScroller !=
                        showBookshelfFastScroller) {
                      AppConfig.instance.showBookshelfFastScroller =
                          showBookshelfFastScroller;
                      postEvent(EventBus.bookshelfRefresh, "");
                    }

                    // 保存排序方式（对应原项目 Line 217-220）
                    if (AppConfig.instance.bookshelfSort != bookshelfSort) {
                      AppConfig.instance.bookshelfSort = bookshelfSort;
                      upSort(); // 调用抽象方法更新排序
                    }

                    // 保存布局样式（对应原项目 Line 221-229）
                    if (AppConfig.instance.bookshelfLayout != bookshelfLayout) {
                      AppConfig.instance.bookshelfLayout = bookshelfLayout;
                      // Flutter 中不需要清除 RecycledViewPool
                      // 原项目清除 RecycledViewPool 是为了避免 RecyclerView 复用旧的 ViewHolder
                      // Flutter 的 widget 树重建机制自动处理 widget 复用，无需手动清除缓存
                      recreate = true;
                    }

                    // 发送事件（对应原项目 Line 230-234）
                    if (recreate) {
                      postEvent(EventBus.recreate, "");
                    } else if (notifyMain) {
                      postEvent(EventBus.notifyMain, false);
                    }

                    Navigator.of(dialogContext).pop();
                  },
                  child: Text('ok'.getString(context)), // "确定"
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 导入书架对话框（对应原项目 Line 242-261: importBookshelfAlert）
  void importBookshelfAlert(int groupId) {
    // 捕获 BuildContext，避免跨 await 使用
    final dialogContext = context;

    showDialog(
      context: dialogContext,
      builder: (context) {
        // 使用 Consumer 访问 Riverpod ref
        return Consumer(
          builder: (context, ref, child) {
            final controller = TextEditingController();

            return AlertDialog(
              title: Text(
                'import_bookshelf'.getString(context),
              ), // "Import the list of books"
              content: TextField(
                controller: controller,
                decoration: const InputDecoration(hintText: 'url/json'),
              ),
              actions: [
                // 取消按钮
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('Cancel'),
                ),
                // 中性按钮：选择文件
                TextButton(
                  onPressed: () async {
                    // 关闭当前对话框
                    Navigator.of(context).pop();

                    // 启动文件选择器（对应原项目 Line 255-258）
                    final selectedPath = await showDialog<String>(
                      context: dialogContext,
                      builder: (pickerContext) => FilePickerDialog(
                        mode: HandleFileContract.file, // 文件模式
                        allowExtensions: ['txt', 'json'], // 允许的文件扩展名
                      ),
                    );

                    // 如果用户选择了文件
                    if (selectedPath != null && selectedPath.isNotEmpty) {
                      try {
                        // 读取文件内容
                        final file = File(selectedPath);
                        final content = await file.readAsString();

                        // 调用 viewModel.importBookshelf（对应原项目 Line 250）
                        await ref
                            .read(bookshelfProvider.notifier)
                            .importBookshelf(content, groupId);
                      } catch (e) {
                        // 显示错误信息
                        if (!dialogContext.mounted) return;
                        ScaffoldMessenger.of(
                          dialogContext,
                        ).showSnackBar(SnackBar(content: Text('读取文件失败: $e')));
                      }
                    }
                  },
                  child: const Text('Select File'),
                ),
                // 确定按钮
                TextButton(
                  onPressed: () async {
                    final value = controller.text.trim();
                    if (value.isEmpty) return;

                    Navigator.of(context).pop();

                    // 调用 viewModel.importBookshelf（对应原项目 Line 250）
                    try {
                      await ref
                          .read(bookshelfProvider.notifier)
                          .importBookshelf(value, groupId);
                    } catch (e) {
                      // 显示错误信息
                      if (!dialogContext.mounted) return;
                      ScaffoldMessenger.of(
                        dialogContext,
                      ).showSnackBar(SnackBar(content: Text('导入失败: $e')));
                    }
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 切换书架展示样式（对应原项目 BaseBookshelfFragment Line 221-228）
  void changeBookshelfStyle() {
    // 获取当前布局样式
    final currentLayout = AppConfig.instance.bookshelfLayout;

    // 切换样式：0 -> 1, 1 -> 0
    final newLayout = currentLayout == 0 ? 1 : 0;

    // 保存新样式（对应原项目 Line 222）
    AppConfig.instance.bookshelfLayout = newLayout;

    // 触发页面重建（对应原项目 Line 231 postEvent(EventBus.RECREATE)）
    // Flutter 中使用 setState 触发重建
    if (mounted) {
      setState(() {});
    }
  }

  /// 更新添加书籍进度（对应原项目 addBookProgressLiveData.postValue）
  void _updateAddBookProgress(int progress) {
    try {
      // 使用 ProviderScope.containerOf 访问 Provider 容器
      final container = ProviderScope.containerOf(context);
      final notifier = container.read(bookshelfProvider.notifier);
      notifier.updateAddBookProgress(progress);
    } catch (e) {
      debugPrint('更新进度失败: $e');
    }
  }
}
