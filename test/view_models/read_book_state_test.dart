import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';

TextChapter _chapter(int index) {
  return TextChapter(
    chapter: BookChapter(index: index, title: 'Chapter $index'),
    position: index,
    title: 'Chapter $index',
    chaptersSize: 10,
    textPages: <TextPage>[
      TextPage(index: 0, text: 'body', title: 'Chapter $index'),
    ],
  )..isCompleted = true;
}

void main() {
  group('ReadBookState.copyWith chapter clearing', () {
    test('null chapter argument keeps the existing chapter by default', () {
      final cur = _chapter(1);
      final state = ReadBookState(curTextChapter: cur);

      expect(state.copyWith().curTextChapter, same(cur));
      expect(state.copyWith(curTextChapter: null).curTextChapter, same(cur));
    });

    test('clearCurTextChapter explicitly clears only the current chapter', () {
      final cur = _chapter(1);
      final prev = _chapter(0);
      final next = _chapter(2);
      final state = ReadBookState(
        curTextChapter: cur,
        prevTextChapter: prev,
        nextTextChapter: next,
      );

      final cleared = state.copyWith(clearCurTextChapter: true);

      expect(cleared.curTextChapter, isNull);
      expect(cleared.prevTextChapter, same(prev));
      expect(cleared.nextTextChapter, same(next));
    });

    test('clearPrevTextChapter and clearNextTextChapter are independent', () {
      final cur = _chapter(1);
      final prev = _chapter(0);
      final next = _chapter(2);
      final state = ReadBookState(
        curTextChapter: cur,
        prevTextChapter: prev,
        nextTextChapter: next,
      );

      final clearedPrev = state.copyWith(clearPrevTextChapter: true);
      expect(clearedPrev.curTextChapter, same(cur));
      expect(clearedPrev.prevTextChapter, isNull);
      expect(clearedPrev.nextTextChapter, same(next));

      final clearedNext = state.copyWith(clearNextTextChapter: true);
      expect(clearedNext.curTextChapter, same(cur));
      expect(clearedNext.prevTextChapter, same(prev));
      expect(clearedNext.nextTextChapter, isNull);
    });

    test('clearTextChapters clears all three chapters', () {
      final state = ReadBookState(
        curTextChapter: _chapter(1),
        prevTextChapter: _chapter(0),
        nextTextChapter: _chapter(2),
      );

      final cleared = state.copyWith(clearTextChapters: true);

      expect(cleared.curTextChapter, isNull);
      expect(cleared.prevTextChapter, isNull);
      expect(cleared.nextTextChapter, isNull);
    });
  });

  group('ReadBookState.preloadedChapterForTarget', () {
    final chapterList = <BookChapter>[
      BookChapter(index: 0, title: 'Chapter 0'),
      BookChapter(index: 1, title: 'Chapter 1'),
      BookChapter(index: 2, title: 'Chapter 2'),
    ];

    ReadBookState stateWith(TextChapter? next) {
      return ReadBookState(chapterList: chapterList, nextTextChapter: next);
    }

    test('returns a completed chapter whose position matches the target', () {
      final next = _chapter(1);
      final state = stateWith(next);

      expect(state.preloadedChapterForTarget(next, 1), same(next));
    });

    test('rejects null, incomplete, and empty preloaded chapters', () {
      final state = stateWith(null);

      expect(state.preloadedChapterForTarget(null, 1), isNull);

      final incomplete = _chapter(1)..isCompleted = false;
      expect(state.preloadedChapterForTarget(incomplete, 1), isNull);

      final empty = TextChapter(
        chapter: BookChapter(index: 1, title: 'Chapter 1'),
        position: 1,
        title: 'Chapter 1',
        chaptersSize: 3,
        textPages: const <TextPage>[],
      )..isCompleted = true;
      expect(state.preloadedChapterForTarget(empty, 1), isNull);
    });

    test('rejects a chapter whose position belongs to another target', () {
      final wrong = _chapter(2);
      final state = stateWith(wrong);

      expect(state.preloadedChapterForTarget(wrong, 1), isNull);
    });

    test('rejects an out-of-range target', () {
      final next = _chapter(1);
      final state = stateWith(next);

      expect(state.preloadedChapterForTarget(next, -1), isNull);
      expect(state.preloadedChapterForTarget(next, chapterList.length), isNull);
    });
  });
}
