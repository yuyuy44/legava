import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 段落模式预取文本须与实际播放队列同源，否则缓存文件名命中不了。
void main() {
  ParagraphItem text(String id, String content, int position) => ParagraphItem(
    id: id,
    text: content,
    chapterPosition: position,
    positionRanges: <ParagraphPositionRange>[
      ParagraphPositionRange(0, content.length, position),
    ],
  );

  group('段落模式下一章预取', () {
    test('预取文本是播放队列前缀，长段的每个 chunk 都覆盖', () {
      final items = <ParagraphItem>[
        text('p1', '第一段正文。', 0),
        text('p2', '第二段比较长，需要切成多个朗读块。', 10),
        text('p3', '第三段正文。', 40),
      ];
      const limit = 8;
      final played = ParagraphSpeechQueue.build(
        items,
        limit,
      ).map((speech) => speech.text).toList();
      final prefetched = ParagraphSpeechQueue.buildPrefetch(
        items,
        limit,
        itemLimit: 2,
      ).map((speech) => speech.text).toList();

      expect(prefetched, played.take(prefetched.length).toList());
      expect(prefetched.length, greaterThan(2));
      expect(prefetched.every((value) => value.isNotEmpty), isTrue);
    });

    test('HTTP 朗读服务按段落模式分流，缓存名仍用下一章标题', () {
      final src = File(
        'lib/services/http_read_aloud_service.dart',
      ).readAsStringSync();
      expect(src.contains('if (paragraphMode) {'), isTrue);
      expect(src.contains('ParagraphSpeechQueue.buildPrefetch('), isTrue);
      expect(src.contains('buildParagraphItems(nextTextChapter)'), isTrue);
      expect(
        src.contains('BaseReadAloudController.paragraphSpeechLimit'),
        isTrue,
      );
      expect(src.contains('nextTextChapter.isCompleted'), isTrue);
      expect(src.contains('getNeedReadAloud(pageSplit: readAloudByPage'), isTrue);
      expect(src.contains('_md5SpeakFileName(content, nextTextChapter.title)'),
          isTrue);
      expect(src.contains('await _downloadAudio(fileName, speakText)'), isTrue);
    });
  });
}
