import 'dart:async';

import 'package:flutter/material.dart';
import 'package:legava/models/analyze_rule/rss_js_actions.dart';

import '../../app_router.dart'; // navigatorKey
import '../../association/add_to_bookshelf_dialog.dart'; // AddToBookshelfDialog
import '../../book/search/book_search_activity.dart'; // SearchScreen

/// [RssJsActions] 的 UI 实现
///
/// 依赖注入方向为 UI → 模型：这里持有导航与弹窗的具体实现，
/// 模型层（AnalyzeRule）只面向 [RssJsActions] 接口调用。
class RssJsActionsImpl implements RssJsActions {
  @override
  void searchBook(String key) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    unawaited(
      Navigator.of(context).push<dynamic>(
        MaterialPageRoute<dynamic>(
          builder: (_) => SearchScreen(query: key),
        ),
      ),
    );
  }

  @override
  void addBook(String bookUrl) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    unawaited(
      showDialog<dynamic>(
        context: context,
        builder: (_) => AddToBookshelfDialog(bookUrl: bookUrl),
      ),
    );
  }
}
