/// 样式1书籍 Fragment - 对应原 Android 项目的 style1/books/BooksFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/main/main_view_model.dart';
import 'base_books_adapter.dart';
import 'books_adapter_grid.dart';
import 'books_adapter_list.dart';

/// 书架展示样式枚举
enum BookshelfStyle {
  grid, // 网格视图
  list, // 列表视图
}

/// 样式1书籍 Fragment 回调接口
abstract class BooksFragmentCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);

  /// 下拉刷新（更新书籍目录）
  Future<void> onRefresh();
}

/// 样式1书籍 Fragment
class BooksFragment extends ConsumerStatefulWidget {
  final List<BookItem> books;
  final BookshelfStyle style;
  final int groupId; // 分组 ID（对应原项目 groupId）
  final bool enableRefresh; // 是否启用下拉刷新（对应原项目 enableRefresh）
  final dynamic callback; // 使用 dynamic 以支持多种回调类型

  const BooksFragment({
    super.key,
    required this.books,
    required this.style,
    this.groupId = -1,
    this.enableRefresh = true,
    required this.callback,
  });

  @override
  ConsumerState<BooksFragment> createState() => BooksFragmentState();
}

class BooksFragmentState extends ConsumerState<BooksFragment> {
  final ScrollController _scrollController = ScrollController();

  /// 最后更新时间定时器（对应原项目 upLastUpdateTimeJob）
  Timer? _lastUpdateTimeTimer;

  /// 最后更新时间刷新 tick（每 30 秒自增，仅触发时间文本局部重建，避免整页 setState）
  final ValueNotifier<int> _updateTimeTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _startLastUpdateTimeJob();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _updateTimeTick.dispose();
    _lastUpdateTimeTimer?.cancel();
    super.dispose();
  }

  void gotoTop() {
    // 对应原项目 BooksFragment.gotoTop()：区分 EInk 模式
    // EInk 使用 scrollToPosition（jumpTo，瞬时，减少刷新），
    // 非 EInk 使用 smoothScrollToPosition（animateTo）。
    // 同仓库 bookshelf_fragment2.dart 已正确实现，此处为补齐遗漏。
    if (!_scrollController.hasClients) return;
    if (AppConfig.instance.isEInkMode) {
      _scrollController.jumpTo(0);
    } else {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  /// 启动最后更新时间定时刷新（对应原项目 startLastUpdateTimeJob）
  /// 每30秒刷新一次最后更新时间
  void _startLastUpdateTimeJob() {
    _lastUpdateTimeTimer?.cancel();
    if (!AppConfig.instance.showLastUpdateTime ||
        widget.style != BookshelfStyle.list) {
      return;
    }
    _lastUpdateTimeTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) {
        // 仅自增 tick 触发时间文本的 ValueListenableBuilder 局部重建，
        // 避免整页 setState 导致整个书架重建。
        _updateTimeTick.value = _updateTimeTick.value + 1;
      }
    });
  }

  /// 下拉刷新回调（对应原项目 SwipeRefreshLayout.onRefresh -> activityViewModel.upToc）
  Future<void> _handleRefresh() async {
    // 对应原项目: activityViewModel.upToc(booksAdapter.getItems())
    final mainVm = ref.read(mainViewModelProvider.notifier);
    final bookList = await appDb.bookDao.getBooksByBookUrls(
      widget.books.map((e) => e.bookUrl).toList(),
    );
    await mainVm.upToc(bookList);

    // 同时调用 callback 的 onRefresh
    if (widget.callback is BooksFragmentCallback) {
      await (widget.callback as BooksFragmentCallback).onRefresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.books.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.book, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            // 文案较长，窄屏（iPhone XS 等）会折行；不设 textAlign 时
            // 多行按 start 对齐，整体看起来像「靠左」，故显式居中 + 左右留白。
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                'bookshelf_empty'.getString(context),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, color: Colors.grey),
              ),
            ),
          ],
        ),
      );
    }

    final BaseBooksAdapter adapter;
    if (widget.style == BookshelfStyle.grid) {
      adapter = BooksAdapterGrid(
        books: widget.books,
        callback: widget.callback,
        scrollController: _scrollController,
      );
    } else {
      adapter = BooksAdapterList(
        books: widget.books,
        callback: widget.callback,
        scrollController: _scrollController,
        updateTimeTick: _updateTimeTick,
      );
    }

    // 包裹 RefreshIndicator 实现下拉刷新（对应原项目 SwipeRefreshLayout）
    // enableRefresh 控制是否启用下拉刷新（对应原项目 binding.refreshLayout.isEnabled = enableRefresh）
    return RefreshIndicator(
      onRefresh: widget.enableRefresh ? _handleRefresh : () async {},
      notificationPredicate: widget.enableRefresh
          ? defaultScrollNotificationPredicate
          : (_) => false,
      child: adapter,
    );
  }
}
