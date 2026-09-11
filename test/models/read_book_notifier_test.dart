import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/models/read_book.dart';
import 'package:legava_flutter/ui/book/read/page/entities/text_chapter.dart';

import '../test_helper.dart';

/// ReadBookNotifier 状态机单测。
///
/// 覆盖不依赖网络/分页的纯状态转换，并守护 UI 所依赖的核心不变量
/// [ReadBookState.contentLoadFinish]（ReadView 据此在「数据加载中」与内容页之间切换）：
///   - 加载中（isInitFinish=false 且 curTextChapter 为 null）-> contentLoadFinish=false；
///   - 就绪（curTextChapter 已排版）-> contentLoadFinish=true；
///   - closeBook 重置为初始 idle 状态；
///   - 无章节时翻页返回 false（不会越界）。
void main() {
  setUp(setUpTestEnv);
  tearDown(tearDownTestEnv);

  test('初始状态：idle 且未就绪', () {
    final notifier = ReadBookNotifier();
    expect(notifier.state.status, ReadStatus.idle);
    expect(notifier.state.isInitFinish, isFalse);
    // 初始无内容 -> 加载中
    expect(notifier.state.contentLoadFinish, isFalse);
  });

  test('contentLoadFinish 不变量：加载中=false，就绪=true', () {
    // 加载中：无 curTextChapter -> false（ReadView 显示「数据加载中」）
    expect(
      const ReadBookState(status: ReadStatus.loading).contentLoadFinish,
      isFalse,
    );

    // 就绪：curTextChapter 已排版 -> true（ReadView 应渲染内容页）
    expect(
      ReadBookState(
        status: ReadStatus.reading,
        isInitFinish: true,
        curTextChapter: TextChapter.emptyTextChapter,
      ).contentLoadFinish,
      isTrue,
    );

    // 错误态且无内容 -> false
    expect(
      const ReadBookState(status: ReadStatus.error, error: 'boom')
          .contentLoadFinish,
      isFalse,
    );
  });

  test('closeBook 重置为初始 idle 状态', () {
    final notifier = ReadBookNotifier();
    notifier.state = notifier.state.copyWith(
      isInitFinish: true,
      status: ReadStatus.reading,
      curTextChapter: TextChapter.emptyTextChapter,
      durChapterIndex: 3,
    );
    expect(notifier.state.isInitFinish, isTrue);

    notifier.closeBook();
    expect(notifier.state, const ReadBookState());
    expect(notifier.state.status, ReadStatus.idle);
    expect(notifier.state.isInitFinish, isFalse);
  });

  test('无章节时翻页返回 false（不越界）', () {
    final notifier = ReadBookNotifier();
    expect(notifier.moveToNextPage(), isFalse);
    expect(notifier.moveToPrevPage(), isFalse);
  });

  test('updateDurChapterPos 更新阅读字符位置', () {
    final notifier = ReadBookNotifier();
    notifier.updateDurChapterPos(42);
    expect(notifier.state.durChapterPos, 42);
  });
}
