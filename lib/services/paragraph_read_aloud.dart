import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_aloud_highlight.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 段落朗读起点事件（对应上游 `ParagraphTtsStart`）
class ParagraphTtsStart {
  final String bookUrl;
  final String chapterUrl;
  final int chapterIndex;
  final String itemId;
  final int chapterPosition;

  const ParagraphTtsStart({
    required this.bookUrl,
    required this.chapterUrl,
    required this.chapterIndex,
    required this.itemId,
    required this.chapterPosition,
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
    'bookUrl': bookUrl,
    'chapterUrl': chapterUrl,
    'chapterIndex': chapterIndex,
    'itemId': itemId,
    'chapterPosition': chapterPosition,
  };

  static ParagraphTtsStart? maybeFromMap(Object? value) {
    if (value is ParagraphTtsStart) return value;
    if (value is Map) {
      final bookUrl = value['bookUrl'];
      final chapterUrl = value['chapterUrl'];
      final chapterIndex = value['chapterIndex'];
      final itemId = value['itemId'];
      final chapterPosition = value['chapterPosition'];
      if (bookUrl is String &&
          chapterUrl is String &&
          chapterIndex is int &&
          itemId is String &&
          chapterPosition is int) {
        return ParagraphTtsStart(
          bookUrl: bookUrl,
          chapterUrl: chapterUrl,
          chapterIndex: chapterIndex,
          itemId: itemId,
          chapterPosition: chapterPosition,
        );
      }
    }
    return null;
  }
}

/// 段落朗读停止事件（对应上游 `ParagraphTtsStopped`）
class ParagraphTtsStopped {
  final String bookUrl;
  final int chapterIndex;
  final int readerSession;

  const ParagraphTtsStopped({
    required this.bookUrl,
    required this.chapterIndex,
    required this.readerSession,
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
    'bookUrl': bookUrl,
    'chapterIndex': chapterIndex,
    'readerSession': readerSession,
  };
}

/// 正在朗读的显示项进度（对应上游 `ParagraphProgress`）
class ParagraphProgress {
  final String bookUrl;
  final int chapterIndex;
  final int chapterPosition;
  final String chapterUrl;
  final String itemId;

  const ParagraphProgress({
    required this.bookUrl,
    required this.chapterIndex,
    required this.chapterPosition,
    required this.chapterUrl,
    required this.itemId,
  });
}

/// 自动重建队列时是否允许真正发声
///
/// 对应上游 `shouldPlayParagraphCommand`：服务已运行且要求保留播放状态时，
/// 若当前是暂停态，自动刷新/换章不能把暂停变成播放；显式「从此处朗读」
/// （preservePlaybackState = false）可以解除暂停。
bool shouldPlayParagraphCommand(
  bool requestedPlay,
  bool preservePlaybackState,
  bool paused,
) => requestedPlay && (!preservePlaybackState || !paused);

/// 段落朗读会话
///
/// 对应上游 `BaseReadAloudService` 中段落模式那一组状态：
/// `paragraphMode / paragraphSpeechItems / announcedParagraphId /
/// readAloudChapterStart / lastStartedParagraphProgress / paragraphSession`。
///
/// 本端把索引仍交给控制器的 `nowSpeak`（服务播放循环按它推进），这个对象
/// 只持有元数据与换算逻辑，避免同一份状态出现两个真值来源。
class ParagraphReadAloudSession {
  final String bookUrl;
  final String chapterUrl;
  final int chapterIndex;

  /// 完整显示项列表（含图片、静音项）
  ///
  /// 上游 `prepareParagraphChapter` 用 `chapter.paragraphItems` 定位起点，
  /// 而不是从朗读队列反推：图片/纯标点不进队列，但锚点 itemId 可能正指向
  /// 它们，漏掉会让起点落到错误段落。
  final List<ParagraphItem> displayItems;

  final List<ParagraphSpeechItem> queue;

  /// 会话令牌：每次重建队列递增，用于让迟到的旧 TTS 回调失效
  int generation;

  /// 已宣布过的显示项 id —— 一个长段的多个 chunk 只触发一次 UI 跟随
  String? announcedParagraphId;

  /// 细粒度朗读游标（对应上游 readAloudChapterStart）
  int readAloudChapterStart = -1;

  /// 最近一次真正开始朗读的显示项
  ParagraphProgress? lastStartedProgress;

  /// 跨章加载期间阻止 play()
  bool waitingForChapter = false;

  ParagraphReadAloudSession({
    required this.bookUrl,
    required this.chapterUrl,
    required this.chapterIndex,
    required this.displayItems,
    required this.queue,
    this.generation = 1,
  });

  /// 交给服务播放循环的文本队列（一个 chunk = 一次 speak）
  List<String> get contentList =>
      queue.map((speech) => speech.text).toList(growable: false);

  /// 按 itemId 优先、章内坐标兜底定位起始 chunk
  ///
  /// 对应上游 `prepareParagraphChapter`：找不到（例如目标项全是图片/标点）
  /// 时返回队列长度，调用方据此直接跳下一章。
  int startIndexFor(int position, String? itemId) {
    final displayIndices = <String, int>{
      for (var i = 0; i < displayItems.length; i++) displayItems[i].id: i,
    };
    var startIndex = -1;
    if (itemId != null) {
      startIndex = displayItems.indexWhere((item) => item.id == itemId);
    }
    if (startIndex < 0) {
      startIndex = ParagraphPosition.findItemIndex(displayItems, position);
      if (startIndex < 0) startIndex = 0;
    }
    for (var i = 0; i < queue.length; i++) {
      if ((displayIndices[queue[i].item.id] ?? -1) >= startIndex) return i;
    }
    return queue.length;
  }

  /// 某个 chunk 开始朗读
  ///
  /// 返回需要广播的事件；同一显示项的后续 chunk 返回 null（去重）。
  ParagraphTtsStart? started(int index) {
    final speech = index >= 0 && index < queue.length
        ? queue[index]
        : null;
    if (speech == null) return null;
    final item = speech.item;
    readAloudChapterStart = speech.chapterPosition;
    lastStartedProgress = ParagraphProgress(
      bookUrl: bookUrl,
      chapterIndex: chapterIndex,
      chapterPosition: item.chapterPosition,
      chapterUrl: chapterUrl,
      itemId: item.id,
    );
    if (announcedParagraphId == item.id) return null;
    announcedParagraphId = item.id;
    return ParagraphTtsStart(
      bookUrl: bookUrl,
      chapterUrl: chapterUrl,
      chapterIndex: chapterIndex,
      itemId: item.id,
      chapterPosition: item.chapterPosition,
    );
  }

  /// 某个 chunk 朗读完成，返回本章是否已读完
  bool finished(int index) => index + 1 >= queue.length;

  /// 上一段/下一段：跳过同段其它 chunk
  int? adjacentItemStart(int currentIndex, bool next) =>
      ParagraphSpeechQueue.adjacentItemStart(queue, currentIndex, next);

  /// 当前应显示的高亮
  ///
  /// 对应上游 `currentParagraphHighlight()`：必须仍在播放、游标有效、
  /// 且当前 chunk 的 item 与最近宣布的进度一致。
  ParagraphAloudHighlight? highlight(int currentIndex, bool isPlaying) {
    if (!isPlaying) return null;
    final speech = currentIndex >= 0 && currentIndex < queue.length
        ? queue[currentIndex]
        : null;
    if (speech == null) return null;
    final progress = lastStartedProgress;
    if (progress == null || progress.itemId != speech.item.id) return null;
    if (readAloudChapterStart < 0) return null;
    return ParagraphAloudHighlight(
      bookUrl: bookUrl,
      chapterUrl: chapterUrl,
      itemId: speech.item.id,
      chapterPosition: readAloudChapterStart,
    );
  }

  /// 重建/换章时重置会话内状态
  void invalidate() {
    generation++;
    announcedParagraphId = null;
    lastStartedProgress = null;
    readAloudChapterStart = -1;
    waitingForChapter = true;
  }
}
