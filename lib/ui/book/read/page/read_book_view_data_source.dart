/// ReadView 的 ReadBook 数据源（对应原项目 ReadView + ReadBook）
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'api/data_source.dart';
import 'entities/text_chapter.dart';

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
  TextChapter? get currentChapter => _state.curTextChapter;

  @override
  TextChapter? get prevChapter => _state.prevTextChapter;

  @override
  TextChapter? get nextChapter => _state.nextTextChapter;

  @override
  String? get msg => _state.msg;

  @override
  bool get isScroll => ReadBookConfig.instance.pageAnimation == 3;

  @override
  bool hasPrevChapter() => _state.hasPrevChapter;

  @override
  bool hasNextChapter() => _state.hasNextChapter;

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    _notifier.moveToNextChapter(upContent, upContentInPlace: upContentInPlace);
    if (upContent && upContentInPlace) {
      onUpContent(resetPageOffset: false);
    }
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    _notifier.moveToPrevChapter(upContent, upContentInPlace: upContentInPlace);
    if (upContent && upContentInPlace) {
      onUpContent(resetPageOffset: false);
    }
  }

  @override
  void upContent({required bool resetPageOffset}) {
    onUpContent(resetPageOffset: resetPageOffset);
  }
}
