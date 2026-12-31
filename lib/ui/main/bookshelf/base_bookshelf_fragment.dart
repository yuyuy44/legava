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

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async'; // StreamSubscription
import 'dart:io'; // File

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // ProviderScope, BuildContextX
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/repository/book_repository.dart';
import 'package:legava/data/repository/book_source_repository.dart';
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/book_group.dart'; // BookGroup
import 'package:legava/data/entities/book_source.dart'; // BookSource
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/view_models/web_book.dart'; // WebBook
// AppStrings
import 'package:legava/res/values/app_arrays.dart'; // AppArrays
import 'package:legava/res/values/app_arrays_localized.dart'; // LocalizedAppArrays
import 'package:legava/ui/book/group/group_manage_dialog.dart'; // GroupManageDialog
import 'package:legava/ui/book/import/local/import_local_activity.dart'; // ImportBookScreen
import 'package:legava/ui/book/info/book_info_activity.dart'; // BookInfoActivity
import 'package:legava/ui/book/read/open_read_book.dart';
import 'package:legava/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:file_drop/file_selector.dart'; // 系统文件选择器
import 'package:legava/ui/file/file_picker_dialog.dart'; // FilePickerDialog（兜底）
// HandleFileContract
import 'package:legava/ui/main/bookshelf/bookshelf_view_model.dart'; // bookshelfViewModelProvider
import 'package:legava/ui/main/bookshelf/style2/bookshelf_fragment2.dart'; // BookshelfFragment2
import 'package:legava/ui/main/bookshelf/style1/bookshelf_fragment1.dart'; // BookshelfFragment1
import 'package:legava/ui/qrcode/qrcode_result.dart'; // QrCodeResult
import 'package:legava/ui/widget/dialog/wait_dialog.dart'; // showWaitDialog, hideWaitDialog
import 'package:legava/utils/java_regex.dart'; // JavaRegex（Java 内联标志兼容层）
import 'package:legava/utils/network_utils.dart'; // NetworkUtils.getBaseUrl
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/json_extensions.dart'; // JsonExtensions.decodeInIsolate

import 'style1/books/base_books_adapter.dart'; // BookItem
import 'style1/books/books_fragment.dart'; // BooksFragment, BookshelfStyle

import 'package:legava/utils/app_toast.dart';

export 'style1/books/base_books_adapter.dart' show BookItem;
// 导出必要的类型
export 'style1/books/books_fragment.dart'
    show BookshelfStyle, BooksFragmentCallback;

/// 基础书架 Fragment 回调接口
abstract class BaseBookshelfFragmentCallback {
  /// 点击书籍
  ///
  /// 返回 `Future<void>` 而非 void：实现内部需要 await（查库、打开阅读页），
  /// 返回 void 时这些 await 之后的异常会成为未捕获错误，调用方无从处理。
  Future<void> clickBook(BookItem book);

  /// 长按书籍
  Future<void> longClickBook(BookItem book);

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
  /// 书籍仓储
  final BookRepository _books = BookRepository();

  /// 书源仓储
  final BookSourceRepository _sources = BookSourceRepository();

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
    unawaited(_groupsSubscription?.cancel());

    // 监听分组数据流（对应原项目 Line 126-130）
    _groupsSubscription = appDb.bookGroupDao.flowShow().listen(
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
    unawaited(_groupsSubscription?.cancel());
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
    final state = container.read(bookshelfViewModelProvider);

    // 当进度变化时，显示/隐藏等待对话框
    if (state.addBookProgress < 0) {
      // 进度 < 0，隐藏对话框
      hideWaitDialog(context);
    } else {
      // 进度 >= 0，显示对话框
      unawaited(
        showWaitDialog(
          context,
          message: I18nFmt.addBookProgressArg(state.addBookProgress),
        ),
      );
    }
  }

  /// 显示添加书籍URL对话框（对应原项目 Line 148-163: showAddBookByUrlAlert）
  void showAddBookByUrlAlert() {
    final context = this.context; // 捕获 context，避免跨 await 使用

    unawaited(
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
                  final viewModel = container.read(
                    bookshelfViewModelProvider.notifier,
                  );

                  // 显示等待对话框并监听取消事件（对应原项目 Line 81-83）
                  // 原项目: waitDialog.setOnCancelListener { viewModel.addBookJob?.cancel() }
                  unawaited(
                    showWaitDialog(
                      context,
                      message: AppI18n.t('adding_dots'),
                      onCancel: () {
                        // 用户取消对话框时，取消 addBookJob
                        unawaited(viewModel.addBookJob?.cancel());
                      },
                    ),
                  );

                  // 调用 addBookByUrl 方法
                  await _addBookByUrl(url, groupId);

                  // 隐藏等待对话框
                  if (!context.mounted) return;
                  hideWaitDialog(context);
                },
                child: Text('ok'.getString(context)), // "确定"
              ),
            ],
          );
        },
      ),
    );
  }

  /// 添加本地书籍（对应原项目 Line 101: R.id.menu_add_local -&gt; startActivity&lt;ImportBookActivity&gt;()）
  ///
  /// 跳转到本地书籍导入页面，从本地文件选择器添加书籍
  void addLocalBook() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ImportBookScreen()));
  }

  /// 扫描二维码添加书籍（对应原项目 menu_add_scan — 调用扫码插件）
  ///
  /// 调用扫码插件获取二维码内容，根据内容类型（URL/JSON）自动选择添加方式：
  /// - 如果是 URL，调用 addBookByUrl 添加书籍
  /// - 如果是 JSON 数组，调用 importBookshelfByJson 导入书架
  Future<void> addBookByScan() async {
    final result = await QrCodeResult.launch(context);
    if (result == null || result.isEmpty) return;

    final text = result.trim();

    // 捕获 context，避免跨 await 使用
    final ctx = context;
    if (!ctx.mounted) return;

    final container = ProviderScope.containerOf(ctx);
    final viewModel = container.read(bookshelfViewModelProvider.notifier);

    try {
      // 判断内容类型并调用对应方法
      if (text.startsWith('http://') || text.startsWith('https://')) {
        // URL：通过 URL 添加书籍（对应原项目 addBookByUrl）
        unawaited(
          showWaitDialog(
            ctx,
            message: AppI18n.t('adding_dots'),
            onCancel: () {
              unawaited(viewModel.addBookJob?.cancel());
            },
          ),
        );
        await viewModel.addBookByUrl(text, groupId);
        if (!ctx.mounted) return;
        hideWaitDialog(ctx);
      } else if (await _isJsonArray(text)) {
        // JSON 数组：通过 JSON 导入书架（对应原项目 importBookshelfByJson）
        await viewModel.importBookshelfByJson(text);
        if (!ctx.mounted) return;
        ScaffoldMessenger.of(ctx)
            .showSnackBar(SnackBar(content: Text(AppI18n.t('import_success'))));
      } else {
        // 无法识别的内容
        if (!ctx.mounted) return;
        AppToast.showMessage(AppI18n.t('qrcode_unrecognized_content'));
      }
    } catch (e) {
      if (!ctx.mounted) return;
      hideWaitDialog(ctx);
      AppToast.showMessage(I18nFmt.scanAddFailedArg(e));
    }
  }

  /// 判断是否是 JSON 数组（对应原项目 String.isJsonArray）
  Future<bool> _isJsonArray(String text) async {
    try {
      final decoded = await JsonExtensions.decodeInIsolate(text);
      return decoded is List;
    } catch (e) {
      return false;
    }
  }

  /// 合并书籍分组掩码（对应原项目 `mergeBookGroupForUrlAdd`）
  ///
  /// `group` 是位掩码，一本书可属多个分组，用 `or` 合并；
  /// `groupId <= 0`（全部/本地/未分组）不参与合并。
  int _mergeBookGroupForUrlAdd(
    int currentGroupMask,
    int selectedShelfGroupId,
  ) => selectedShelfGroupId > 0
      ? currentGroupMask | selectedShelfGroupId
      : currentGroupMask;

  /// 根据 URL 添加书籍（对应原项目 BookshelfViewModel.addBookByUrl Line 38-100）
  Future<void> _addBookByUrl(String bookUrls, int groupId) async {
    var successCount = 0;

    try {
      // 获取有 bookUrlPattern 的书源（对应原项目 Line 41-43）
      final patternSources = await _sources.bookUrlPatternSources();

      // 分割 URL（支持多行输入）
      final urls = bookUrls.split('\n');

      for (final url in urls) {
        final bookUrl = url.trim();
        if (bookUrl.isEmpty) continue;

        // 检查书籍是否已存在（对应原项目 Line 48-51）
        final existingBook = await _books.findByUrl(bookUrl);
        if (existingBook != null) {
          // 已存在也要并入当前分组（对应原项目：
          // `existedBook.group = mergeBookGroupForUrlAdd(existedBook.group, groupId)`）
          final merged = _mergeBookGroupForUrlAdd(existingBook.group, groupId);
          if (merged != existingBook.group) {
            existingBook.group = merged;
            await existingBook.save();
          }
          successCount++;
          continue;
        }

        // 获取 baseUrl（对应原项目 Line 52）
        final baseUrl = NetworkUtils.getBaseUrl(bookUrl);
        if (baseUrl == null) continue;

        // 查找匹配的书源（对应原项目 Line 53-66）
        BookSource? source = await _sources.findForAddBook(baseUrl);

        if (source == null) {
          // 尝试匹配 bookUrlPattern（对应原项目 Line 55-64）
          //
          // 原先这里先取 hasBookUrlPattern（不含 pattern 字段），再逐个
          // `bookSourcePart.getBookSource()` 回查整行 —— 候选书源有多少个
          // 就有多少次全行查询。改为一次取回含 pattern 的精简数据后，
          // 匹配过程零数据库访问（与 bookshelf_view_model 的做法一致）。
          for (final patternSource in patternSources) {
            final pattern = patternSource.bookUrlPattern;
            if (pattern == null || pattern.isEmpty) continue;
            try {
              // 原项目: bookUrl.matches(bs.bookUrlPattern!!.toRegex())——整串匹配
              if (JavaRegex.matches(bookUrl, pattern)) {
                source = await _sources.findByKey(patternSource.bookSourceUrl);
                if (source != null) break;
              }
            } catch (_) {
              // 忽略无效的正则表达式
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
          final dbBook = await _books.findByNameAuthor(book.name, book.author);

          if (dbBook != null) {
            // 迁移书籍（对应原项目 Line 77-80）
            // 获取章节目录
            final toc = await WebBook.getChapterListAwait(source, book);

            // 迁移旧书籍配置到新书籍
            await dbBook.migrateTo(book, toc);

            // 保存新书籍与章节目录（原子操作）
            await _books.addToShelf(book, chapters: toc);

            // 迁移后并入当前分组（对应原项目 migrateBookForUrlAdd）
            final merged = _mergeBookGroupForUrlAdd(dbBook.group, groupId);
            if (merged != dbBook.group) {
              dbBook.group = merged;
              await dbBook.save();
            }
          } else {
            // 设置 order 并保存（对应原项目 Line 82-83）
            final minOrder = await _books.minOrder;
            book.order = minOrder - 1;
            // 并入当前分组（对应原项目 `it.group = merge(...)`）
            book.group = _mergeBookGroupForUrlAdd(book.group, groupId);
            // 获取章节列表（对应原项目 Line 82-84）
            final toc = await WebBook.getChapterListAwait(source, book);
            await _books.addToShelf(book, chapters: toc);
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
      AppToast.showMessage(
        successCount > 0
            ? 'success'.getString(context)
            : AppI18n.t('add_book_url_failed'),
      );
    } catch (e) {
      // 错误处理（对应原项目 Line 95-96）
      AppLog().put('添加网址出错\n$e', error: e, toast: true);
      if (!mounted) return;
      AppToast.showMessage(I18nFmt.addBookUrlErrorArg(e));
    } finally {
      // 完成后设置进度为 -1（对应原项目 Line 98）
      _updateAddBookProgress(-1);
    }
  }

  /// 阅读进度显示模式标签（对应上游 BookshelfReadProgressMode 三档）
  String _readProgressModeLabel(BuildContext context) {
    switch (AppConfig.instance.bookshelfReadProgressMode) {
      case 0:
        return 'hidden'.getString(context);
      case 2:
        return 'enhanced_mode'.getString(context);
      default:
        return 'standard_mode'.getString(context);
    }
  }

  /// 配置书架（对应原项目 Line 166-239: configBookshelf）
  void configBookshelf() {
    final context = this.context; // 捕获 context，避免跨 await 使用

    unawaited(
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
          var showRecentReading = AppConfig.instance.showBookshelfRecentReading;
          var showBookshelfStats = AppConfig.instance.showBookshelfStats;
          var readProgressMode = AppConfig.instance.bookshelfReadProgressMode;
          // 书架条目边距（对应上游 bookshelfMargin，默认 12）
          var bookshelfMargin = AppConfig.instance.bookshelfMargin;
          // 网格是否显示书名（对应上游 showBooknameLayout）
          var showBookname = AppConfig.instance.showBooknameLayout;

          // 边界检查（对应原项目 Line 173-183）
          if (bookGroupStyle < 0 ||
              bookGroupStyle >= AppArrays.groupStyle.length) {
            bookGroupStyle = 0;
          }
          if (bookshelfLayout < 0 || bookshelfLayout > 5) {
            bookshelfLayout = 0;
          }
          if (bookshelfSort < 0 || bookshelfSort > 5) {
            bookshelfSort = 0;
          }

          return StatefulBuilder(
            builder: (context, setState) {
              return AlertDialog(
                title: Text('bookshelf_layout'.getString(context)), // "书架布局"
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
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
                        items: LocalizedAppArrays.groupStyle
                            .asMap()
                            .entries
                            .map((entry) {
                              return DropdownMenuItem<int>(
                                value: entry.key,
                                child: Text(entry.value),
                              );
                            })
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              bookGroupStyle = value;
                            });
                          }
                        },
                      ),
                      const Divider(),
                      // 书架条目边距（对应上游 bookshelfMargin）
                      //
                      // 标题与数值一行、滑块单独一行：窗口变窄时滑块有最小宽度，
                      // 三者挤在一行会 RenderFlex overflow。
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'bookshelf_margin'.getString(context),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            // 固定宽度：否则 0 → 24 时位数变化会把弹窗撑宽
                            SizedBox(
                              width: 28,
                              child: Text(
                                '$bookshelfMargin',
                                textAlign: TextAlign.end,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Slider(
                        value: bookshelfMargin.toDouble(),
                        max: 24,
                        divisions: 24,
                        label: '$bookshelfMargin',
                        onChanged: (value) {
                          setState(() {
                            bookshelfMargin = value.round();
                          });
                        },
                      ),
                      // 显示书名：只对网格布局有意义（对应上游
                      // `bookshelfLayout < 2` 时隐藏该选项）
                      // 保留占位高度，避免切换布局时弹窗尺寸跳动。
                      Visibility(
                        visible: bookshelfLayout >= 2,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: RadioGroup<int>(
                          groupValue: showBookname,
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => showBookname = value);
                            }
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RadioListTile<int>(
                                value: 0,
                                title: Text('show_bookname'.getString(context)),
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              RadioListTile<int>(
                                value: 1,
                                title: Text(
                                  'show_bookname_none'.getString(context),
                                ),
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                              RadioListTile<int>(
                                value: 2,
                                title: Text(
                                  'show_bookname_overlay'.getString(context),
                                ),
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ),
                      ),
                      // 显示未读章节数（对应原项目 Line 185）
                      SwitchListTile(
                        title: Text(
                          'show_unread'.getString(context),
                        ), // "显示未读标记"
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
                      // 显示最近阅读（对应上游 showBookshelfRecentReading，默认关闭）
                      SwitchListTile(
                        title: Text(
                          'show_recent_reading'.getString(context),
                        ), // "显示最近阅读"
                        value: showRecentReading,
                        onChanged: (value) {
                          setState(() {
                            showRecentReading = value;
                          });
                        },
                      ),
                      // 显示书架统计（对应上游 showBookshelfStats，默认关闭）
                      SwitchListTile(
                        title: Text(
                          'show_bookshelf_stats'.getString(context),
                        ), // "显示书架统计"
                        value: showBookshelfStats,
                        onChanged: (value) {
                          setState(() {
                            showBookshelfStats = value;
                          });
                        },
                      ),
                      // 阅读进度显示（对应上游 BookshelfReadProgressMode 三档）
                      ListTile(
                        title: Text(
                          'bookshelf_read_progress'.getString(context),
                        ), // "阅读进度显示"
                        subtitle: Text(_readProgressModeLabel(context)),
                        trailing: DropdownButton<int>(
                          value: readProgressMode,
                          items: [
                            DropdownMenuItem(
                              value: 0,
                              child: Text('hidden'.getString(context)),
                            ),
                            DropdownMenuItem(
                              value: 1,
                              child: Text('standard_mode'.getString(context)),
                            ),
                            DropdownMenuItem(
                              value: 2,
                              child: Text('enhanced_mode'.getString(context)),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => readProgressMode = value);
                            }
                          },
                        ),
                      ),
                      const Divider(),
                      // 左右并排：布局选项 + 排序选项（对应原项目 DialogBookshelfConfigBinding）
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 左侧：布局选项（对应原项目 rgLayout）
                            Expanded(
                              child: RadioGroup<int>(
                                groupValue: bookshelfLayout,
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => bookshelfLayout = value);
                                  }
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'view'.getString(context), // "视图"
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // bookshelfLayout: 0=列表, 1=网格3列, 2=网格4列, 3=网格5列, 4=网格6列
                                    RadioListTile<int>(
                                      value: 0,
                                      title: Text(
                                        'layout_list'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 1,
                                      title: Text(
                                        'layout_grid3'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 2,
                                      title: Text(
                                        'layout_grid4'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 3,
                                      title: Text(
                                        'layout_grid5'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 4,
                                      title: Text(
                                        'layout_grid6'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 5,
                                      title: Text(
                                        'layout_compact'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const VerticalDivider(),
                            // 右侧：排序选项（对应原项目 rgSort）
                            Expanded(
                              child: RadioGroup<int>(
                                groupValue: bookshelfSort,
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => bookshelfSort = value);
                                  }
                                },
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'sort'.getString(context), // "排序"
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    RadioListTile<int>(
                                      value: 0,
                                      title: Text(
                                        'bookshelf_px_0'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 1,
                                      title: Text(
                                        'bookshelf_px_1'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 2,
                                      title: Text(
                                        'bookshelf_px_2'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 3,
                                      title: Text(
                                        'bookshelf_px_3'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 4,
                                      title: Text(
                                        'bookshelf_px_4'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                    RadioListTile<int>(
                                      value: 5,
                                      title: Text(
                                        'bookshelf_px_5'.getString(context),
                                      ),
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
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
                      if (AppConfig.instance.showWaitUpCount !=
                          showWaitUpCount) {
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
                        // thumbVisibility 在 build() 中读取，需要触发重建。
                        postEvent(EventBus.recreate, "");
                      }

                      // 保存显示最近阅读（对应上游 showBookshelfRecentReading）
                      if (AppConfig.instance.showBookshelfRecentReading !=
                          showRecentReading) {
                        AppConfig.instance.showBookshelfRecentReading =
                            showRecentReading;
                        postEvent(EventBus.bookshelfRefresh, "");
                      }

                      // 保存显示书架统计（对应上游 showBookshelfStats）
                      if (AppConfig.instance.showBookshelfStats !=
                          showBookshelfStats) {
                        AppConfig.instance.showBookshelfStats =
                            showBookshelfStats;
                        postEvent(EventBus.bookshelfRefresh, "");
                      }

                      // 保存阅读进度显示模式（对应上游 bookshelfReadProgressMode）
                      if (AppConfig.instance.bookshelfReadProgressMode !=
                          readProgressMode) {
                        AppConfig.instance.bookshelfReadProgressMode =
                            readProgressMode;
                        postEvent(EventBus.bookshelfRefresh, "");
                      }

                      // 保存排序方式（对应原项目 Line 217-220）
                      if (AppConfig.instance.bookshelfSort != bookshelfSort) {
                        AppConfig.instance.bookshelfSort = bookshelfSort;
                        upSort(); // 调用抽象方法更新排序
                      }

                      // 保存书架边距（对应上游 bookshelfMargin，改了要重建布局）
                      if (AppConfig.instance.bookshelfMargin !=
                          bookshelfMargin) {
                        AppConfig.instance.bookshelfMargin = bookshelfMargin;
                        recreate = true;
                      }

                      // 保存是否显示书名（对应上游 showBooknameLayout）
                      if (AppConfig.instance.showBooknameLayout !=
                          showBookname) {
                        AppConfig.instance.showBooknameLayout = showBookname;
                        recreate = true;
                      }

                      // 保存布局样式（对应原项目 Line 221-229）
                      if (AppConfig.instance.bookshelfLayout !=
                          bookshelfLayout) {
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
      ),
    );
  }

  /// 导入书架对话框（对应原项目 Line 242-261: importBookshelfAlert）
  void importBookshelfAlert(int groupId) {
    // 捕获 BuildContext，避免跨 await 使用
    final dialogContext = context;

    // 在 showDialog 之外创建控制器，避免 Consumer.builder 重建时重建控制器导致泄漏与输入丢失
    final controller = TextEditingController();

    unawaited(
      showDialog(
        context: dialogContext,
        builder: (context) {
          // 使用 Consumer 访问 Riverpod ref
          return Consumer(
            builder: (context, ref, child) {
              return AlertDialog(
                title: Text(
                  'import_bookshelf'.getString(context),
                ), // "Import the list of books"
                content: TextField(
                  controller: controller,
                  decoration: const InputDecoration(hintText: 'url/json'),
                ),
                actions: [
                  // 重试上次书单导入的失败项（对应上游下拉重试）
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      unawaited(
                        ref
                            .read(bookshelfViewModelProvider.notifier)
                            .retryFailedBookListImport(),
                      );
                    },
                    child: Text('import_failed'.getString(context)),
                  ),
                  // 取消按钮
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: Text('cancel'.getString(context)),
                  ),
                  // 中性按钮：选择文件
                  TextButton(
                    onPressed: () async {
                      // 关闭当前对话框
                      Navigator.of(context).pop();

                      // 上游是 importBookshelf.launch(HandleFileContract.FILE)，
                      // 即**系统**文件选择器（Android SAF / iOS 文件 App）。
                      // 移植时误用了应用内目录浏览器 FilePickerDialog，
                      // 它只能翻本应用沙盒，也就是看到的「内部文件管理」。
                      // 这里改回系统选择器，个别平台不支持时再兜底。
                      String? selectedPath;
                      try {
                        final xFile = await openFile(
                          acceptedTypeGroups: [
                            const XTypeGroup(
                              label: '书单',
                              extensions: ['txt', 'json'],
                              uniformTypeIdentifiers: [
                                'public.plain-text',
                                'public.json',
                              ],
                            ),
                          ],
                        );
                        selectedPath = xFile?.path;
                      } catch (_) {
                        if (!dialogContext.mounted) return;
                        selectedPath = await showDialog<String>(
                          context: dialogContext,
                          builder: (pickerContext) => const FilePickerDialog(
                            allowExtensions: ['txt', 'json'],
                          ),
                        );
                      }

                      // 如果用户选择了文件
                      if (selectedPath != null && selectedPath.isNotEmpty) {
                        try {
                          // 读取文件内容
                          final file = File(selectedPath);
                          final content = await file.readAsString();

                          // 调用 viewModel.importBookshelf（对应原项目 Line 250）
                          await ref
                              .read(bookshelfViewModelProvider.notifier)
                              .importBookshelf(content, groupId);
                        } catch (e) {
                          // 显示错误信息
                          if (!dialogContext.mounted) return;
                          AppToast.showMessage(I18nFmt.readFileFailedArg(e));
                        }
                      }
                    },
                    child: Text('select_file'.getString(context)),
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
                            .read(bookshelfViewModelProvider.notifier)
                            .importBookshelf(value, groupId);
                      } catch (e) {
                        // 显示错误信息
                        if (!dialogContext.mounted) return;
                        AppToast.showMessage(I18nFmt.importFailedArg(e));
                      }
                    },
                    child: Text('ok'.getString(context)),
                  ),
                ],
              );
            },
          );
        },
      ).whenComplete(() {
        // 对话框关闭后释放控制器，避免内存泄漏
        controller.dispose();
      }),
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
      final notifier = container.read(bookshelfViewModelProvider.notifier);
      notifier.updateAddBookProgress(progress);
    } catch (e) {
      debugPrint('更新进度失败: $e');
    }
  }
}

/// 完整书架页面 Widget - 整合了 BaseBookshelfFragmentMixin
///
/// 对应原项目 BaseBookshelfFragment 子类（如 BookshelfFragment1）
/// 此 Widget 将 Mixin 的功能与 Widget 结合，形成完整的页面
///
/// 使用方式：
/// ```dart
/// class BookshelfPage extends ConsumerStatefulWidget {
///   const BookshelfPage({super.key});
///
///   @override
///   ConsumerState<BookshelfPage> createState() => _BookshelfPageState();
/// }
///
/// class _BookshelfPageState extends ConsumerState<BookshelfPage>
///     with BaseBookshelfFragmentMixin<BookshelfPage> {
///   // ... 实现抽象方法
/// }
/// ```
///
/// 或者直接使用这个完整的 Widget（如果不需要定制）：
/// ```dart
/// BookshelfPageWidget() // 直接使用完整实现
/// ```
class BookshelfPageWidget extends ConsumerStatefulWidget {
  const BookshelfPageWidget({super.key});

  @override
  ConsumerState<BookshelfPageWidget> createState() =>
      BookshelfPageWidgetState();
}

/// BookshelfPageWidget 的 State（公开，以便 MainActivity 通过 GlobalKey 调用 back()）
/// 对应原项目 MainActivity.onBackPressed 中 (fragmentMap[getFragmentId(0)] as? BookshelfFragment2)?.back()
class BookshelfPageWidgetState extends ConsumerState<BookshelfPageWidget>
    with BaseBookshelfFragmentMixin<BookshelfPageWidget> {
  Function()? _eventUnsubscribe;
  final List<Function()> _eventUnsubscribes = [];

  /// BookshelfFragment2 的 GlobalKey，用于调用 back() 方法
  /// 仅在 bookGroupStyle == 1（style2）时使用
  final GlobalKey<BookshelfFragment2State> _fragment2Key =
      GlobalKey<BookshelfFragment2State>();

  /// 返回上级分组（对应原项目 BookshelfFragment2.back()）
  ///
  /// 仅 style2（Folder 模式）有效；style1 无子分组概念，直接返回 false
  /// 由 MainActivity._handleBackPress 在书架页按返回键时调用
  bool back() {
    final state = _fragment2Key.currentState;
    if (state != null) {
      return state.back();
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    groupId = 0; // 默认分组
    books = []; // 初始化空列表
    // 初始化时加载书籍列表
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      // 监听书架刷新事件
      _setupEventListeners();
      // 注意：不在此处调用 initBookGroupData()，因为 BookshelfFragment1/2
      // 各自会订阅 flowShow() 来更新分组数据，此处订阅是冗余的
    });
  }

  void _setupEventListeners() {
    _eventUnsubscribe = observeEvent(EventBus.upBookShelf, (data) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
    });
    // 监听书架回到顶部事件（对应原项目 BaseBookshelfFragment.gotoTop）
    _eventUnsubscribes.add(
      observeEvent(EventBus.bookshelfGotoTop, (data) {
        gotoTop();
      }),
    );
    // 监听布局变更事件（对应原项目 recreate）
    _eventUnsubscribes.add(
      observeEvent(EventBus.recreate, (_) {
        if (!mounted) return;
        setState(() {});
      }),
    );
  }

  @override
  void dispose() {
    _eventUnsubscribe?.call();
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _eventUnsubscribes.clear();
    // 不需要调用 disposeBookGroupData()，因为未在此处订阅 flowShow()
    super.dispose();
  }

  @override
  void gotoTop() {
    // 滚动到顶部
  }

  @override
  void upGroup(List<BookGroup> data) {
    bookGroups = data;
    // 更新 UI
  }

  @override
  void upSort() {
    unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookshelfViewModelProvider);

    // 根据 bookGroupStyle 选择书架样式（对应原项目 getFragmentId）
    // BookshelfFragment1 和 BookshelfFragment2 各自有自己的 Scaffold + AppBar
    final bookGroupStyle = AppConfig.instance.bookGroupStyle;

    Widget bookshelfWidget;
    if (bookGroupStyle == 1) {
      // 使用 style2（对应原项目 BookshelfFragment2 - Folder 模式）
      // 传入 _fragment2Key 以便 MainActivity 通过 GlobalKey 调用 back()
      bookshelfWidget = BookshelfFragment2(
        key: _fragment2Key,
        callback: _DefaultBookshelfCallback(ref, context),
      );
    } else {
      // 使用 style1（对应原项目 BookshelfFragment1 - Tab 标签栏模式）
      bookshelfWidget = BookshelfFragment1(
        style: BookshelfStyle.grid,
        callback: _BookshelfPageCallback(ref, context),
      );
    }

    return Stack(
      children: [
        bookshelfWidget,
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
                    Text(I18nFmt.addingBooksProgressArg(state.addBookProgress)),
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 书架页面回调实现（style1 使用）
class _BookshelfPageCallback
    implements
        BaseBookshelfFragmentCallback,
        BaseBooksAdapterCallback,
        BooksFragmentCallback {
  final WidgetRef ref;
  final BuildContext context;

  _BookshelfPageCallback(this.ref, this.context);

  @override
  Future<void> clickBook(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) {
      // 书籍已被删除，从书架刷新列表
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      return;
    }
    final ctx = context;
    if (!ctx.mounted) return;
    await openReadBook(ctx, book: fullBook);
  }

  @override
  Future<void> longClickBook(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) return;
    final ctx = context;
    if (!ctx.mounted) return;
    Navigator.push(
      ctx,
      MaterialPageRoute(
        builder: (_) => BookInfoActivity(
          bookUrl: fullBook.bookUrl,
          name: fullBook.name,
          author: fullBook.author,
        ),
      ),
    );
  }

  @override
  Future<void> onRefresh() async {
    // 下拉刷新：重新加载书籍列表（对应原项目 SwipeRefreshLayout.onRefresh）
    await ref.read(bookshelfViewModelProvider.notifier).loadBooks();
  }

  @override
  void search() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SearchScreen()),
    );
  }

  @override
  void editGroup() {
    unawaited(GroupManageDialog.show(context));
  }
}

/// 默认书架回调实现（style2 使用，对应 BaseBookshelfFragmentCallback）
class _DefaultBookshelfCallback implements BaseBookshelfFragmentCallback {
  final WidgetRef ref;
  final BuildContext context;

  _DefaultBookshelfCallback(this.ref, this.context);

  @override
  Future<void> clickBook(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) {
      unawaited(ref.read(bookshelfViewModelProvider.notifier).loadBooks());
      return;
    }
    if (!context.mounted) return;
    await openReadBook(context, book: fullBook);
  }

  @override
  Future<void> longClickBook(BookItem book) async {
    final fullBook = await appDb.bookDao.getBook(book.bookUrl);
    if (fullBook == null) return;
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookInfoActivity(
          bookUrl: fullBook.bookUrl,
          name: fullBook.name,
          author: fullBook.author,
        ),
      ),
    );
  }

  @override
  void search() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SearchScreen()),
    );
  }

  @override
  void editGroup() {
    unawaited(GroupManageDialog.show(context));
  }
}
