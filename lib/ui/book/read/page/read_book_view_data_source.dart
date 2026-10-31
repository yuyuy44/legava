/// ReadView 的 ReadBook 数据源（对应原项目 ReadView + ReadBook）
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read_book.dart';

import 'api/data_source.dart';

import 'package:legava/view_models/read/page/entities/text_chapter.dart';

import 'dart:async';

/// 将 [readBookProvider] 适配为 [TextPageFactory] 所需的 [DataSource]
class ReadBookViewDataSource implements DataSource {
  final WidgetRef ref;
  final void Function({required bool resetPageOffset}) onUpContent;

  ReadBookViewDataSource(this.ref, this.onUpContent);

  ReadBookState get _state => ref.read(readBookProvider);

  ReadBookNotifier get _notifier => ref.read(readBookProvider.notifier);

  @override
  int get pageIndex => _state.durPageIndex;

  @override
  void setPageIndex(int index) {
    _notifier.setPageIndex(index);
  }

  @override
  TextChapter? get currentChapter => _state.displayTextChapter;

  @override
  TextChapter? get prevChapter => _state.prevTextChapter;

  @override
  TextChapter? get nextChapter => _state.nextTextChapter;

  @override
  String? get msg => _state.msg;

  @override
  bool get isScroll => ReadBookConfig.durConfig.curPageAnim() == 3;

  @override
  bool hasPrevChapter() => _state.hasPrevChapter;

  @override
  bool hasNextChapter() => _state.hasNextChapter;

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    // 对应原项目 ReadBook.moveToNextChapter
    // 异步切换到下一章，章节加载完成后刷新视图。
    // 第一个参数是 showToast，不是 upContent；这里固定传 false，
    // 是否刷新视图由后面的 upContent 参数单独决定。
    unawaited(
      _notifier
          .moveToNextChapter(false, upContentInPlace: upContentInPlace)
          .then((_) {
            if (upContent) {
              onUpContent(resetPageOffset: false);
            }
          }),
    );
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    // 对应原项目 ReadBook.moveToPrevChapter
    // 异步切换到上一章，章节加载完成后刷新视图。
    // 第一个参数是 showToast，不是 upContent（同上）。
    unawaited(
      _notifier
          .moveToPrevChapter(false, upContentInPlace: upContentInPlace)
          .then((_) {
            if (upContent) {
              onUpContent(resetPageOffset: false);
            }
          }),
    );
  }

  @override
  void upContent({required bool resetPageOffset}) {
    onUpContent(resetPageOffset: resetPageOffset);
  }
}
