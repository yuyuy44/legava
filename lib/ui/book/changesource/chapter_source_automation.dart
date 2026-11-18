import 'package:legava/data/entities/book_chapter.dart';

/// 单章换源正文合并（对应上游 `mergeChapterSourceContents`）
///
/// 多章正文按顺序拼接；若上一章以句末标点结尾且其后没有换行，
/// 补一个换行分隔，避免两段正文粘在一行。
String mergeChapterSourceContents(List<String> contents) {
  final buffer = StringBuffer();
  for (var i = 0; i < contents.length; i++) {
    final content = contents[i];
    if (i > 0) {
      final previous = contents[i - 1];
      final lastIndex = _lastNonWhitespace(previous);
      if (lastIndex >= 0 &&
          '。！？.!?'.contains(previous[lastIndex]) &&
          !previous.substring(lastIndex + 1).contains(RegExp(r'[\r\n]'))) {
        buffer.writeln();
      }
    }
    buffer.write(content);
  }
  return buffer.toString();
}

int _lastNonWhitespace(String text) {
  for (var i = text.length - 1; i >= 0; i--) {
    if (text[i].trim().isNotEmpty) return i;
  }
  return -1;
}

/// 下一原章节（对应上游 `nextChapterSourceOriginal`）：跳过分卷标题
BookChapter? nextChapterSourceOriginal(
  List<BookChapter> chapters,
  int currentIndex,
) {
  for (final chapter in chapters) {
    if (!chapter.isVolume && chapter.index > currentIndex) return chapter;
  }
  return null;
}

/// 自动化暂停原因（对应上游 ChapterSourceAutomationPause）
enum ChapterSourceAutomationPause {
  /// 匹配到多个目标章节，需用户选择
  ambiguous,

  /// 目标章节不存在
  missing,

  /// 正文获取失败
  contentError,
}

/// 自动化状态（对应上游 ChapterSourceAutomationState）
sealed class ChapterSourceAutomationState {
  const ChapterSourceAutomationState();
}

class ChapterAutomationIdle extends ChapterSourceAutomationState {
  const ChapterAutomationIdle();
}

class ChapterAutomationReady extends ChapterSourceAutomationState {
  const ChapterAutomationReady({
    required this.sessionId,
    required this.chapterIndex,
    required this.position,
    required this.total,
  });

  final int sessionId;
  final int chapterIndex;
  final int position;
  final int total;
}

class ChapterAutomationCaching extends ChapterSourceAutomationState {
  const ChapterAutomationCaching({
    required this.sessionId,
    required this.chapterIndex,
    required this.position,
    required this.total,
    required this.targetPositions,
  });

  final int sessionId;
  final int chapterIndex;
  final int position;
  final int total;
  final List<int> targetPositions;
}

class ChapterAutomationPaused extends ChapterSourceAutomationState {
  const ChapterAutomationPaused({
    required this.sessionId,
    required this.chapterIndex,
    required this.position,
    required this.total,
    required this.reason,
    required this.targetPositions,
    this.message,
  });

  final int sessionId;
  final int chapterIndex;
  final int position;
  final int total;
  final ChapterSourceAutomationPause reason;
  final List<int> targetPositions;
  final String? message;
}

class ChapterAutomationFinished extends ChapterSourceAutomationState {
  const ChapterAutomationFinished({required this.total});

  final int total;
}

/// 自动化会话（对应上游 ChapterSourceAutomationSession）
class ChapterSourceAutomationSession {
  ChapterSourceAutomationSession({
    required this.id,
    required this.originalBookUrl,
    required this.chapters,
    required this.startIndex,
  }) : cursor = startIndex;

  final int id;
  final String originalBookUrl;
  final List<BookChapter> chapters;
  final int startIndex;
  int cursor;
  bool isFinished = false;

  BookChapter? get currentChapter => isFinished ? null : chapters[cursor];

  void advance() {
    final next = nextChapterSourceOriginal(chapters, cursor);
    if (next == null) {
      isFinished = true;
    } else {
      cursor = chapters.indexOf(next);
    }
  }
}
