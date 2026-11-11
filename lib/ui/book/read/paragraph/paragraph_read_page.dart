import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/services/paragraph_read_aloud.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/read_aloud.dart';
import 'package:legava/view_models/read_book.dart';

import 'paragraph_aloud_highlight.dart';
import 'paragraph_item.dart';
import 'paragraph_read_view.dart';

/// 段落阅读模式的宿主 - 对应原项目 ReadBookActivity.updateParagraphMode /
/// renderParagraphContent / saveParagraphTop 的 Flutter 侧组织。
///
/// 单独订阅阅读状态，避免让阅读页的窄订阅 build 因为章节内容变化而整棵重建。
class ParagraphReadPage extends ConsumerStatefulWidget {
  final VoidCallback onMenu;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final VoidCallback onPlayPause;
  final ValueChanged<String> onImageTap;

  const ParagraphReadPage({
    super.key,
    required this.onMenu,
    required this.onPreviousChapter,
    required this.onNextChapter,
    required this.onPlayPause,
    required this.onImageTap,
  });

  @override
  ConsumerState<ParagraphReadPage> createState() => ParagraphReadPageState();
}

class ParagraphReadPageState extends ConsumerState<ParagraphReadPage> {
  final GlobalKey<ParagraphReadViewState> viewKey =
      GlobalKey<ParagraphReadViewState>();

  /// 暂停朗读时的段落视口（对应上游 pausedParagraphViewport）
  double? _pausedParagraphViewport;

  final List<void Function()> _cancelEvents = <void Function()>[];

  /// 最近一次 PARAGRAPH_TTS_START 的显示项，用于把细粒度进度事件
  /// 换算成高亮（上游 currentParagraphHighlight 的 UI 侧等价）
  ParagraphTtsStart? _spokenItem;

  @override
  void initState() {
    super.initState();
    _cancelEvents.add(
      observeEvent(EventBus.paragraphTtsStart, (data) {
        final event = ParagraphTtsStart.maybeFromMap(data);
        if (event == null || !mounted) return;
        _spokenItem = event;
        final view = viewKey.currentState;
        view?.updateReadAloudHighlight(_highlightFrom(event, event.chapterPosition));
        // 上游仅在「正在播放且跟随朗读」时 followSpeech
        final aloud = ref.read(readAloudProvider);
        if (aloud.isSpeaking && aloud.followReadAloudPosition) {
          view?.followSpeech(event.itemId);
        }
      }),
    );
    _cancelEvents.add(
      observeEvent(EventBus.ttsProgress, (data) {
        if (!mounted || _spokenItem == null) return;
        int? progress;
        if (data is int) {
          progress = data;
        } else if (data is Map) {
          progress = data['progress'] as int?;
        }
        if (progress == null) return;
        // 段落模式 TTS_PROGRESS 只重算高亮，不翻页、不改浏览位置
        viewKey.currentState?.updateReadAloudHighlight(
          _highlightFrom(_spokenItem!, progress),
        );
      }),
    );
    _cancelEvents.add(
      observeEvent(EventBus.aloudState, (data) {
        // STOP(0) 清空高亮；PAUSE(3) 保留当前高亮（上游只重算）
        if (data == 0) {
          _spokenItem = null;
          viewKey.currentState?.updateReadAloudHighlight(null);
        }
      }),
    );
    _cancelEvents.add(
      observeEvent(EventBus.paragraphTtsStop, (data) {
        // 对应上游 PARAGRAPH_TTS_STOP Line 3400-3407：服务停止时固化
        // 顶部显示项进度，避免段落模式没有「当前页」概念而丢进度。
        if (data is! Map || !mounted) return;
        final state = ref.read(readBookProvider);
        final book = state.book;
        if (book == null || data['bookUrl'] != book.bookUrl) return;
        final top = viewKey.currentState?.topItem;
        if (top == null) return;
        _onTopItemChanged(top);
      }),
    );
  }

  ParagraphAloudHighlight _highlightFrom(
    ParagraphTtsStart event,
    int position,
  ) => ParagraphAloudHighlight(
    bookUrl: event.bookUrl,
    chapterUrl: event.chapterUrl,
    itemId: event.itemId,
    chapterPosition: position,
  );

  @override
  void dispose() {
    for (final cancel in _cancelEvents) {
      cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 与上游 renderParagraphContent 一致：章节、提示、进度、章节范围、
    // 朗读状态都会影响视图，但每一项都单独订阅，避免整页重建。
    final chapter = ref.watch(
      readBookProvider.select((state) => state.curTextChapter),
    );
    final msg = ref.watch(readBookProvider.select((state) => state.msg));
    final position = ref.watch(
      readBookProvider.select((state) => state.durChapterPos),
    );
    final chapterIndex = ref.watch(
      readBookProvider.select((state) => state.durChapterIndex),
    );
    final chaptersSize = ref.watch(
      readBookProvider.select((state) => state.chapterList.length),
    );
    final book = ref.watch(readBookProvider.select((state) => state.book));
    final currentChapter = ref.watch(
      readBookProvider.select((state) => state.currentChapter),
    );
    final isPlaying = ref.watch(
      readAloudProvider.select((state) => state.isSpeaking),
    );

    // 对应上游 renderParagraphContentIfNeeded Line 426-429：
    // 只有锚点仍属于当前章节且位置未变时才用 itemId 精确定位到段落项。
    final anchor = book?.readConfig?.paragraphAnchor;
    final initialItemId =
        anchor != null &&
            anchor.chapterUrl == currentChapter?.url &&
            anchor.chapterPosition == position
        ? anchor.itemId
        : null;

    return ParagraphReadView(
      key: viewKey,
      chapter: chapter,
      message: (msg != null && msg.isNotEmpty)
          ? msg
          : AppI18n.t('loading'),
      initialPosition: position,
      initialItemId: initialItemId,
      chapterIndex: chapterIndex,
      chaptersSize: chaptersSize,
      isPlaying: isPlaying,
      book: book,
      onMenu: widget.onMenu,
      onPreviousChapter: widget.onPreviousChapter,
      onNextChapter: widget.onNextChapter,
      onPlayPause: _onPlayPause,
      onImageTap: widget.onImageTap,
      onTopItemChanged: _onTopItemChanged,
      onUserScroll: _onUserScroll,
    );
  }

  /// 播放/暂停三态（对应上游 playParagraph Line 468-484）
  ///
  /// - 正在播放：保存视口后暂停；
  /// - 已暂停：跟随朗读时先还原视口再恢复；
  /// - 未运行：从顶部可见段落起读。
  void _onPlayPause() {
    final aloud = ref.read(readAloudProvider);
    final viewState = viewKey.currentState;
    if (aloud.isSpeaking) {
      _pausedParagraphViewport = viewState?.captureViewport();
      widget.onPlayPause();
      return;
    }
    if (aloud.isRun) {
      if (aloud.followReadAloudPosition) {
        final viewport = _pausedParagraphViewport;
        if (viewport != null) viewState?.restoreViewport(viewport);
      }
      _pausedParagraphViewport = null;
      widget.onPlayPause();
      return;
    }
    _pausedParagraphViewport = null;
    final top = viewState?.topItem;
    final notifier = ref.read(readBookProvider.notifier);
    // 对应上游 startParagraphFromTop Line 460-465：显式带上顶部段落的
    // itemId，让朗读队列精确从该显示项起读（同章位置可能同时命中图片）。
    if (top != null) {
      final state = ref.read(readBookProvider);
      if (state.durChapterPos != top.chapterPosition) {
        notifier.updateDurChapterPos(top.chapterPosition);
      }
      final book = state.book;
      final chapter = state.currentChapter;
      if (book != null && chapter != null) {
        book.config.paragraphAnchor = ParagraphAnchor(
          chapterUrl: chapter.url,
          itemId: top.id,
          chapterPosition: top.chapterPosition,
        );
      }
    }
    widget.onPlayPause();
  }

  /// 保存顶部段落对应的阅读位置（对应上游 saveParagraphTop）
  ///
  /// 上游在朗读跟随时跳过，避免把朗读游标拖回用户当前浏览位置。
  void _onTopItemChanged(ParagraphItem item) {
    final aloud = ref.read(readAloudProvider);
    if (aloud.isRun && aloud.followReadAloudPosition) return;
    final state = ref.read(readBookProvider);
    final book = state.book;
    final currentChapter = state.currentChapter;
    final notifier = ref.read(readBookProvider.notifier);

    // 对应上游 saveParagraphTop Line 443-457：位置与锚点任一变化都要落库。
    final currentBook = book;
    final anchor =
        currentBook != null && currentChapter != null
        ? ParagraphAnchor(
            chapterUrl: currentChapter.url,
            itemId: item.id,
            chapterPosition: item.chapterPosition,
          )
        : null;
    final anchorChanged =
        anchor != null &&
        currentBook!.readConfig?.paragraphAnchor != anchor;
    final positionChanged = state.durChapterPos != item.chapterPosition;
    if (anchor != null) currentBook!.config.paragraphAnchor = anchor;
    if (positionChanged) notifier.updateDurChapterPos(item.chapterPosition);
    if (positionChanged || anchorChanged) {
      unawaited(notifier.saveProgress());
    }
  }

  /// 段落模式下按键/滚轮改道到原生列表（对应上游 keyPage / mouseWheelPage）
  void scrollScreen(bool forward) =>
      viewKey.currentState?.scrollScreen(forward);

  void scrollByPixels(double distance) =>
      viewKey.currentState?.scrollByPixels(distance);

  /// 用户主动滚动时让朗读位置脱离跟随（对应上游 onUserScroll）
  void _onUserScroll() {
    final aloud = ref.read(readAloudProvider);
    if (aloud.isRun && aloud.followReadAloudPosition) {
      ref.read(readAloudProvider.notifier).detachReadAloudFollow();
    }
  }
}
