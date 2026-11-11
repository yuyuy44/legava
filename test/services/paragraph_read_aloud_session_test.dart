import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/paragraph_read_aloud.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

void main() {
  const book = 'book://1';
  const chapter = 'chapter://1';

  ParagraphItem text(String id, String content, int position) => ParagraphItem(
    id: id,
    text: content,
    chapterPosition: position,
    positionRanges: <ParagraphPositionRange>[
      ParagraphPositionRange(0, content.length, position),
    ],
  );

  ParagraphItem image(String id, int position) => ParagraphItem(
    id: id,
    text: '',
    imageSrc: 'x.png',
    chapterPosition: position,
  );

  ParagraphReadAloudSession session(
    List<ParagraphItem> displayItems,
    int limit,
  ) => ParagraphReadAloudSession(
    bookUrl: book,
    chapterUrl: chapter,
    chapterIndex: 3,
    displayItems: displayItems,
    queue: ParagraphSpeechQueue.build(displayItems, limit),
  );

  group('shouldPlayParagraphCommand', () {
    test('显式起读可解除暂停', () {
      expect(shouldPlayParagraphCommand(true, false, true), isTrue);
      expect(shouldPlayParagraphCommand(true, false, false), isTrue);
    });

    test('自动刷新保留播放状态时不得把暂停变成播放', () {
      expect(shouldPlayParagraphCommand(true, true, true), isFalse);
      expect(shouldPlayParagraphCommand(true, true, false), isTrue);
    });

    test('请求不播放时恒为 false', () {
      expect(shouldPlayParagraphCommand(false, false, false), isFalse);
    });
  });

  group('startIndexFor', () {
    test('itemId 优先于章内坐标，且图片/静音项参与起点定位', () {
      final display = <ParagraphItem>[
        text('a', '第一段正文', 0),
        image('pic', 5),
        text('b', '第二段正文', 17),
        text('c', '第三段正文', 40),
      ];
      final s = session(display, 4);

      // b 被切成多个 chunk，itemId 定位到它的第一个 chunk
      final firstB = s.queue.indexWhere((e) => e.item.id == 'b');
      expect(s.startIndexFor(0, 'b'), firstB);

      // 锚点指向图片时，从图片之后的第一个可读项起读
      expect(s.startIndexFor(5, 'pic'), firstB);

      // 无 itemId 时按坐标兜底
      expect(s.startIndexFor(40, null), firstB + 2);
    });

    test('目标项全不可读时返回队列长度（调用方跳下一章）', () {
      final display = <ParagraphItem>[
        text('a', '正文', 0),
        image('pic', 2),
        text('silent', '。。。', 3),
      ];
      final s = session(display, 100);
      expect(s.startIndexFor(3, 'silent'), s.queue.length);
      expect(s.startIndexFor(2, 'pic'), 1);
    });

    test('空队列返回 0 起点（值为队列长度）', () {
      final s = session(<ParagraphItem>[image('pic', 0)], 100);
      expect(s.startIndexFor(0, null), 0);
    });
  });

  group('started / finished / highlight', () {
    test('同一长段的多个 chunk 只广播一次，finished 只在末尾为真', () {
      final display = <ParagraphItem>[text('a', '第一句。第二句。第三句。', 10)];
      final s = session(display, 5);
      expect(s.queue.length, greaterThan(1));

      final first = s.started(0);
      expect(first, isNotNull);
      expect(first!.itemId, 'a');
      expect(first.chapterIndex, 3);
      expect(first.chapterPosition, 10);
      expect(s.started(1), isNull);
      expect(s.finished(0), isFalse);
      expect(s.finished(s.queue.length - 1), isTrue);
    });

    test('invalidate 重置去重与游标并递增会话令牌', () {
      final s = session(<ParagraphItem>[text('a', '正文', 0)], 100);
      s.started(0);
      final generation = s.generation;
      s.invalidate();
      expect(s.generation, generation + 1);
      expect(s.announcedParagraphId, isNull);
      expect(s.lastStartedProgress, isNull);
      expect(s.readAloudChapterStart, -1);
      expect(s.waitingForChapter, isTrue);
      expect(s.started(0), isNotNull);
    });

    test('高亮细粒度游标随 upTtsProgress 前移，暂停/未起读时为 null', () {
      final s = session(<ParagraphItem>[text('a', '甲乙丙丁', 10)], 100);
      expect(s.highlight(0, true), isNull);
      s.started(0);
      expect(s.highlight(0, false), isNull);
      final first = s.highlight(0, true);
      expect(first, isNotNull);
      expect(first!.chapterPosition, 10);
      s.readAloudChapterStart = 12;
      expect(s.highlight(0, true)!.chapterPosition, 12);
      expect(s.highlight(5, true), isNull);
    });

    test('contentList 与队列 chunk 一一对应', () {
      final display = <ParagraphItem>[text('a', '第一句。第二句。', 0)];
      final s = session(display, 5);
      expect(s.contentList, s.queue.map((e) => e.text).toList());
    });
  });

  group('事件载荷', () {
    test('ParagraphTtsStart 可 map 往返', () {
      const event = ParagraphTtsStart(
        bookUrl: book,
        chapterUrl: chapter,
        chapterIndex: 7,
        itemId: 'body:1',
        chapterPosition: 88,
      );
      expect(ParagraphTtsStart.maybeFromMap(event.toMap()), isNotNull);
      expect(ParagraphTtsStart.maybeFromMap(event.toMap())!.chapterPosition, 88);
      expect(ParagraphTtsStart.maybeFromMap(event), event);
      expect(ParagraphTtsStart.maybeFromMap('bad'), isNull);
      expect(ParagraphTtsStart.maybeFromMap(<String, dynamic>{}), isNull);
    });

    test('ParagraphTtsStopped 携带会话令牌', () {
      const stopped = ParagraphTtsStopped(
        bookUrl: book,
        chapterIndex: 3,
        readerSession: 7,
      );
      final map = stopped.toMap();
      expect(map['bookUrl'], book);
      expect(map['chapterIndex'], 3);
      expect(map['readerSession'], 7);
    });
  });

  group('段落导航与销毁（源码护栏）', () {
    final base = File(
      'lib/services/base_read_aloud_service.dart',
    ).readAsStringSync();

    test('上一段/下一段在段落模式走 seekParagraphItem', () {
      expect(base.contains('await seekParagraphItem(false)'), isTrue);
      expect(base.contains('await seekParagraphItem(true)'), isTrue);
    });

    test('dispose 广播 paragraphTtsStop 并清理会话', () {
      final body = base.substring(base.indexOf('Future<void> dispose()'));
      expect(body.contains('EventBus.paragraphTtsStop'), isTrue);
      expect(body.contains('paragraphSession = null'), isTrue);
    });
  });

  group('页模式零回归护栏（源码接线）', () {
    final base = File(
      'lib/services/base_read_aloud_service.dart',
    ).readAsStringSync();
    final tts = File(
      'lib/services/tts_read_aloud_service.dart',
    ).readAsStringSync();
    final http = File(
      'lib/services/http_read_aloud_service.dart',
    ).readAsStringSync();

    test('newReadAloud 主体未被段落逻辑改写', () {
      expect(base.contains('Future<void> newReadAloud({'), isTrue);
      expect(base.contains('Future<void> newParagraphReadAloud({'), isTrue);
      expect(base.contains('bool get paragraphMode => paragraphSession != null'),
          isTrue);
    });

    test('TTS 三个回调都按 paragraphMode 分流', () {
      expect(tts.contains('if (paragraphMode) {\n      paragraphStarted(nowSpeak);'),
          isTrue);
      expect(tts.contains('if (paragraphFinished(nowSpeak))'), isTrue);
      expect(tts.contains('if (!paragraphMode && text.contains('), isTrue);
    });

    test('HTTP 位置推进与进度回调都按 paragraphMode 分流', () {
      final updateNextPos = http.substring(http.indexOf('void _updateNextPos()'));
      expect(
        updateNextPos.substring(0, updateNextPos.indexOf('}') + 1)
            .contains('if (paragraphMode)'),
        isTrue,
      );
      expect(http.contains('paragraphStarted(nowSpeak)'), isTrue);
      expect(http.contains('paragraphFinished(nowSpeak)'), isTrue);
    });
  });
}
