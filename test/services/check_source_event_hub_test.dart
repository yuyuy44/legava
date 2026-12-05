import 'package:flutter_test/flutter_test.dart';
import 'package:legava/services/check_source_event_hub.dart';

void main() {
  final ownerA = Object();
  final ownerB = Object();

  test('进度与完成事件按 sessionId 分发', () {
    final progress = <String>[];
    var completions = 0;
    CheckSourceEventHub.addListener(
      ownerA,
      sessionId: 7,
      onProgress: (message, current, total) => progress.add(message),
      onComplete: () => completions++,
    );
    CheckSourceEventHub.addListener(
      ownerB,
      sessionId: 8,
      onProgress: (message, current, total) => progress.add('other:$message'),
      onComplete: () => completions += 10,
    );

    CheckSourceEventHub.emitProgress('a', 1, 2, sessionId: 7);
    CheckSourceEventHub.emitComplete(sessionId: 7);

    expect(progress, ['a']);
    expect(completions, 1);

    CheckSourceEventHub.removeListener(ownerA);
    CheckSourceEventHub.removeListener(ownerB);
  });

  test('无 session 的监听者接收所有会话事件', () {
    final messages = <String>[];
    final owner = Object();
    CheckSourceEventHub.addListener(
      owner,
      onProgress: (message, current, total) => messages.add(message),
    );
    CheckSourceEventHub.emitProgress('one', 1, 1, sessionId: 1);
    CheckSourceEventHub.emitProgress('two', 1, 1, sessionId: 2);
    expect(messages, ['one', 'two']);
    CheckSourceEventHub.removeListener(owner);
  });
}
