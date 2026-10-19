import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/base_read_aloud_service.dart';

/// 对齐上游 BaseReadAloudServiceTest / ChapterStopTimerTest 的口径，
/// 覆盖本次新增的三个纯函数：
/// - findReadAloudSentenceStart（句首回退，上游用 java BreakIterator）
/// - ChapterStopTimer（按章节定时 decrement）
/// - nextSleepTimerIncrement（+10 分钟按钮步进，分钟/章节互斥）
void main() {
  group('findReadAloudSentenceStart', () {
    test('空文本返回 0', () {
      expect(findReadAloudSentenceStart('', 0), 0);
    });

    test('偏移为 0 时返回 0', () {
      expect(findReadAloudSentenceStart('你好世界。', 0), 0);
    });

    test('回退到 offset 前最后一个句末标点之后', () {
      const text = '第一句。第二句。第三句';
      // offset=6 位于「第二句」中间，句首应为 4（「。」之后）
      expect(findReadAloudSentenceStart(text, 6), 4);
      // offset=10 位于「第三句」中间，句首应为 8
      expect(findReadAloudSentenceStart(text, 10), 8);
    });

    test('句末标点后的右引号/括号/空白一并跳过', () {
      const text = '他说：“走吧。”我们走。';
      // offset=11 位于第二句（「我们走」）中间，句首为 8（跳过句号后的右引号）
      expect(findReadAloudSentenceStart(text, 11), 8);
    });

    test('前面没有句末标点时回退到段首 0', () {
      const text = '没有标点的一段文字';
      expect(findReadAloudSentenceStart(text, 5), 0);
    });

    test('超出长度的 offset 收敛到文本末尾', () {
      const text = '只有一句。';
      expect(findReadAloudSentenceStart(text, 999), text.length);
    });

    test('英文句点不算句边界（对应原项目 markSentencesMid 口径）', () {
      const text = 'He said 3.14 loudly';
      expect(findReadAloudSentenceStart(text, 10), 0);
    });

    test('英文句点后接空格视为句边界（A#30 保真）', () {
      const text = 'First sentence. Second sentence';
      // offset 落在第二句中间 → 应回退到「. 」之后（16）
      expect(findReadAloudSentenceStart(text, 25), 16);
    });

    test('英文缩写内部句点不算句边界', () {
      const text = 'Mr. Smith went home';
      // 「Mr.」的句点后紧跟字母 → 不是边界，整段只有一句
      expect(findReadAloudSentenceStart(text, 12), 0);
    });

    test('版本号中的多个句点不算句边界', () {
      const text = 'version 1.2.3 released';
      expect(findReadAloudSentenceStart(text, 14), 0);
    });

    test('全角句点视为句边界', () {
      const text = '第一句．第二句';
      expect(findReadAloudSentenceStart(text, 6), 4);
    });
  });

  group('shouldRewindReadAloudToSentenceStart', () {
    test('开启句首起读且非跳末段时为 true', () {
      expect(shouldRewindReadAloudToSentenceStart(true, false), isTrue);
    });

    test('关闭句首起读时为 false', () {
      expect(shouldRewindReadAloudToSentenceStart(false, false), isFalse);
    });

    test('跳到上一章最后一段时不回退（toLast 优先）', () {
      expect(shouldRewindReadAloudToSentenceStart(true, true), isFalse);
    });
  });

  group('ChapterStopTimer', () {
    test('未启用时 onChapterCompleted 返回 null', () {
      expect(ChapterStopTimer(0).onChapterCompleted(), isNull);
    });

    test('负数归零为未启用', () {
      final timer = ChapterStopTimer(-3);
      expect(timer.remaining, 0);
      expect(timer.onChapterCompleted(), isNull);
    });

    test('每完成一章减一，减到 0 时 shouldStop', () {
      final timer = ChapterStopTimer(2);
      final first = timer.onChapterCompleted()!;
      expect(first.remaining, 1);
      expect(first.shouldStop, isFalse);
      final second = timer.onChapterCompleted()!;
      expect(second.remaining, 0);
      expect(second.shouldStop, isTrue);
      expect(timer.onChapterCompleted(), isNull);
    });

    test('set 归一化到 0..99', () {
      final timer = ChapterStopTimer(0);
      expect(timer.set(150), 99);
      expect(timer.set(-5), 0);
      expect(timer.set(3), 3);
    });

    test('clear 后回到未启用', () {
      final timer = ChapterStopTimer(5);
      timer.clear();
      expect(timer.remaining, 0);
      expect(timer.onChapterCompleted(), isNull);
    });
  });

  group('nextSleepTimerIncrement', () {
    test('分钟为 0 且不偏好章节时按 +10 分钟步进', () {
      final next = nextSleepTimerIncrement(0, 0, false);
      expect(next.minute, 10);
      expect(next.chapter, 0);
    });

    test('分钟按 10 递增并在 180 封顶后归零', () {
      expect(nextSleepTimerIncrement(30, 0, false).minute, 40);
      expect(nextSleepTimerIncrement(180, 0, false).minute, 0);
    });

    test('已启用章节定时时只继续加章节', () {
      final next = nextSleepTimerIncrement(30, 2, false);
      expect(next.chapter, 3);
      expect(next.minute, 0);
    });

    test('章节数上限 99', () {
      final next = nextSleepTimerIncrement(0, 99, true);
      expect(next.chapter, 99);
    });

    test('分钟为 0 且上次选的是按章节时从 1 章开始', () {
      final next = nextSleepTimerIncrement(0, 0, true);
      expect(next.chapter, 1);
      expect(next.minute, 0);
    });
  });
}
