/// RSS JS 扩展 - 对应原项目的 RssJsExtensions.kt
library;

import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/rss_source.dart';
import 'package:legava_flutter/ui/book/search/book_search_activity.dart';
import 'package:legava_flutter/ui/association/add_to_bookshelf_dialog.dart';
import 'package:legava_flutter/ui/rss/read/read_rss_activity.dart';

/// RSS JS 扩展类
class RssJsExtensions {
  final ReadRssActivity activity;

  RssJsExtensions(this.activity);

  /// 获取源（对应原项目 Line 12-14）
  RssSource? getSource() {
    // 调用 activity 的 getSource 方法
    final state = activity as dynamic;
    if (state is State && state.mounted) {
      return (state as dynamic).getSource();
    }
    return null;
  }

  /// 搜索书籍（对应原项目 Line 16-18）
  void searchBook(String key) {
    // 启动搜索页面
    final context = (activity as dynamic).context;
    if (context != null && context is BuildContext) {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (context) => const SearchScreen()));
    }
  }

  /// 添加书籍到书架（对应原项目 Line 20-22）
  void addBook(String bookUrl) {
    // 显示添加到书架对话框
    final context = (activity as dynamic).context;
    if (context != null && context is BuildContext) {
      showDialog(
        context: context,
        builder: (context) => AddToBookshelfDialog(bookUrl: bookUrl),
      );
    }
  }
}
