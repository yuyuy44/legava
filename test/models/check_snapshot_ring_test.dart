import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/debug.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('最近 4 个已完成校验会话按 FIFO 保留', () {
    Debug.finishCurrentCheckSession();
    try {
      for (var i = 1; i <= 5; i++) {
        final session = Debug.tryStartCheckSession()!;
        Debug.markCheckServiceStarted(session);
        Debug.prepareCheckSession(session, ['https://example.com/$i']);
        expect(Debug.finishChecking(session), isTrue);
      }
      final recent = Debug.recentFinishedCheckSnapshots;
      expect(recent.length, Debug.maxFinishedCheckSessions);
      final ids = recent.map((e) => e.sessionId).toList();
      expect(ids, orderedEquals([ids[0], ids[0] + 1, ids[0] + 2, ids[0] + 3]));
    } finally {
      Debug.finishCurrentCheckSession();
    }
  });
}
