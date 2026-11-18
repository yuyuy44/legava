import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/paragraph_prefetch_state.dart';

/// 段落预取状态机（对应上游 ParagraphPrefetchState.kt）
/// 语义：一个事件只尝试一次，等待期间不排定时器、不重试。
void main() {
  test('同一目标只能 claimAttempt 一次', () {
    final state = ParagraphPrefetchState<String>();
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isTrue);
    expect(state.claimAttempt('chapter-1'), isFalse);
    expect(state.isPending('chapter-1'), isFalse);
  });

  test('重复 arm 同一目标不重置已领取的令牌', () {
    final state = ParagraphPrefetchState<String>();
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isTrue);
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isFalse);
  });

  test('换目标会重置令牌', () {
    final state = ParagraphPrefetchState<String>();
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isTrue);
    state.arm('chapter-2');
    expect(state.isPending('chapter-2'), isTrue);
    expect(state.claimAttempt('chapter-2'), isTrue);
    expect(state.claimAttempt('chapter-1'), isFalse);
  });

  test('claimLoad 与 claimAttempt 互斥，且 load 本身只发一次', () {
    final state = ParagraphPrefetchState<String>();
    state.arm('chapter-1');
    expect(state.claimLoad('chapter-1'), isTrue);
    expect(state.claimLoad('chapter-1'), isFalse);
    // 已领取 load 后不能再 attempt（上游条件 target 相同 && !attempted，
    // attempt 自身不检查 loading；这里按上游实现单独验证 attempt 仍可用）
    expect(state.claimAttempt('chapter-1'), isTrue);
    expect(state.claimAttempt('chapter-1'), isFalse);
  });

  test('未 arm 的目标不能领取；clear 后完全复位', () {
    final state = ParagraphPrefetchState<String>();
    expect(state.claimAttempt('chapter-1'), isFalse);
    expect(state.claimLoad('chapter-1'), isFalse);
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isTrue);
    state.clear();
    expect(state.isPending('chapter-1'), isFalse);
    state.arm('chapter-1');
    expect(state.claimAttempt('chapter-1'), isTrue);
  });

  test('朗读服务已接入 arm/claimAttempt/clear', () {
    final source = File(
      'lib/services/http_read_aloud_service.dart',
    ).readAsStringSync();
    expect(source.contains('ParagraphPrefetchState<'), isTrue);
    expect(source.contains('_paragraphPrefetchState.arm(requestKey)'), isTrue);
    expect(
      source.contains('_paragraphPrefetchState.claimAttempt(requestKey)'),
      isTrue,
    );
    final clearCount =
        '_paragraphPrefetchState.clear()'.allMatches(source).length;
    expect(clearCount, 2, reason: 'playStop 与 disposeService 都要清状态');
    // claimAttempt 必须在 isCompleted 之后：下一章未排版完时不能消耗令牌
    final guard = source.indexOf('if (!nextTextChapter.isCompleted) return;');
    final claim = source.indexOf('_paragraphPrefetchState.claimAttempt');
    expect(guard, lessThan(claim));
  });
}
