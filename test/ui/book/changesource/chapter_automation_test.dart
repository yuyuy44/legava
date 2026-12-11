import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/ui/book/changesource/chapter_source_automation.dart';

/// 单章换源自动化（对应上游 ChapterSourceAutomation / mergeChapterSourceContents）
void main() {
  test('多章正文按顺序合并，句末标点后补换行', () {
    expect(
      mergeChapterSourceContents(['第一段。', '第二段。', '第三段。']),
      '第一段。\n第二段。\n第三段。',
    );
  });

  test('上一段以句末标点结尾且无换行时补一个换行', () {
    // 上游逻辑：previous 末字符是句末标点且其后无 \r\n → append('\n')
    final result = mergeChapterSourceContents(['第一段。\n', '第二段。']);
    expect(result, '第一段。\n第二段。');
  });

  test('上一段末尾无句末标点时不补换行', () {
    expect(mergeChapterSourceContents(['第一段内容', '第二段。']), '第一段内容第二段。');
  });

  test('空列表返回空串', () {
    expect(mergeChapterSourceContents([]), '');
  });

  test('下一原章节跳过分卷', () {
    final chapters = [
      BookChapter(index: 0, title: '第1章', url: 'u1'),
      BookChapter(index: 1, title: '卷', url: 'v', isVolume: true),
      BookChapter(index: 2, title: '第2章', url: 'u2'),
      BookChapter(index: 3, title: '第3章', url: 'u3'),
    ];
    final next = nextChapterSourceOriginal(chapters, 0);
    expect(next?.url, 'u2', reason: '应跳过 isVolume 的分卷');
    expect(nextChapterSourceOriginal(chapters, 3), isNull);
  });

  test('自动化会话推进与结束', () {
    final chapters = [
      BookChapter(index: 0, title: '第1章', url: 'u1'),
      BookChapter(index: 1, title: '第2章', url: 'u2'),
    ];
    final session = ChapterSourceAutomationSession(
      id: 1,
      originalBookUrl: 'book',
      chapters: chapters,
      startIndex: 0,
    );
    expect(session.currentChapter?.url, 'u1');
    session.advance();
    expect(session.currentChapter?.url, 'u2');
    session.advance();
    expect(session.isFinished, isTrue);
    expect(session.currentChapter, isNull);
  });

  test('暂停状态保留原因与目标位置，便于重试/跳过', () {
    const paused = ChapterAutomationPaused(
      sessionId: 7,
      chapterIndex: 3,
      position: 1,
      total: 5,
      reason: ChapterSourceAutomationPause.contentError,
      targetPositions: [2, 5, 8],
      message: 'network error',
    );
    expect(paused.reason, ChapterSourceAutomationPause.contentError);
    expect(paused.targetPositions, [2, 5, 8]);
    expect(paused.message, 'network error');
  });
  test('自动换源一次批量取回完整书源', () {
    final src = File('lib/view_models/read_book_parts.dart').readAsStringSync();
    final start = src.indexOf(
      'final sourceParts = await appDb.bookSourceDao.allTextEnabledPart;',
    );
    final end = src.indexOf('// 等待第一个成功结果', start);
    final section = src.substring(start, end);
    expect(section.contains('getBookSources('), isTrue);
    expect(section.contains('getBookSource('), isFalse);
    expect(section.contains('sourcesByUrl'), isTrue);
  });
}
