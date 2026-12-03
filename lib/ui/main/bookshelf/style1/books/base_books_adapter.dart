/// 样式1基础书籍适配器 - 对应原 Android 项目的 style1/books/BaseBooksAdapter.kt
library;

import 'package:flutter/foundation.dart'; // ValueListenable
import 'package:material_ui/material_ui.dart';

/// 书籍项数据模型
class BookItem {
  final String bookUrl;
  final String name;
  final String author;
  final String? coverUrl;
  final int durChapterIndex;
  final int durChapterPos;
  final int totalChapterNum;

  /// 模拟阅读时的已解锁章数（对应 Book.simulatedTotalChapterNum）
  final int simulatedTotalChapterNum;
  final bool isLocal;
  final String? durChapterTitle; // 当前阅读章节标题
  final String? latestChapterTitle; // 最新章节标题
  final int durChapterTime; // 最近阅读时间
  final int latestChapterTime; // 最新章节更新时间
  final int lastCheckCount; // 最近一次发现新章节的数量（>0表示有更新）
  final int group; // 书籍所属分组
  final int order; // 手动排序字段（对应原项目 Book.order）
  final bool fileMissing; // 本地书籍文件是否缺失

  const BookItem({
    required this.bookUrl,
    required this.name,
    required this.author,
    this.coverUrl,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.totalChapterNum = 0,
    this.simulatedTotalChapterNum = 0,
    this.isLocal = false,
    this.durChapterTitle,
    this.latestChapterTitle,
    this.durChapterTime = 0,
    this.latestChapterTime = 0,
    this.lastCheckCount = 0,
    this.group = 0,
    this.order = 0,
    this.fileMissing = false,
  });

  /// 获取未读章节数（对应原项目 Book.getUnreadChapterNum）
  int get unreadChapterNum {
    if (totalChapterNum <= 0) return 0;
    return totalChapterNum - durChapterIndex - 1;
  }

  /// 是否有更新（对应原项目 lastCheckCount > 0）
  bool get hasUpdate => lastCheckCount > 0;
}

/// 样式1基础书籍适配器回调接口
abstract class BaseBooksAdapterCallback {
  /// 点击书籍
  void clickBook(BookItem book);

  /// 长按书籍
  void longClickBook(BookItem book);
}

/// 样式1基础书籍适配器（抽象基类）
abstract class BaseBooksAdapter extends StatefulWidget {
  final List<BookItem> books;
  final BaseBooksAdapterCallback callback;

  /// 最后更新时间刷新 tick（由父级 Fragment 提供，每 30 秒自增，
  /// 触发时间文本 ValueListenableBuilder 局部重建，避免整页 setState）
  final ValueListenable<int>? updateTimeTick;

  const BaseBooksAdapter({
    super.key,
    required this.books,
    required this.callback,
    this.updateTimeTick,
  });
}
