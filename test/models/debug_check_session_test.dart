import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/debug.dart';

/// 校验会话 / 快照（对应上游 Debug.kt 的 check-session 区）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const urlA = 'https://a.com';
  const urlB = 'https://b.com';

  setUp(() {
    // 清掉上一个用例可能残留的会话与消息
    Debug.callback = null;
    Debug.finishCurrentCheckSession();
    Debug.debugMessageMap.clear();
    Debug.debugTimeMap.clear();
  });

  tearDown(() {
    Debug.callback = null;
    Debug.finishCurrentCheckSession();
  });

  test('开启会话后占用通道，二次申请返回 null', () {
    final session = Debug.tryStartCheckSession();
    expect(session, isNotNull);
    expect(Debug.isChecking, isTrue);
    expect(Debug.currentCheckSession(), session);

    // 同一时间只允许一个校验会话
    expect(Debug.tryStartCheckSession(), isNull);

    Debug.finishChecking(session!);
    expect(Debug.isChecking, isFalse);
    expect(Debug.currentCheckSession(), isNull);
  });

  test('调试面板占用通道时无法开始校验', () {
    Debug.callback = _NoopCallback();
    expect(Debug.tryStartCheckSession(), isNull);
  });

  test('prepareCheckSession 清掉本批书源的历史消息', () {
    Debug.debugMessageMap[urlA] = '旧消息';
    Debug.debugTimeMap[urlA] = 1;

    final session = Debug.tryStartCheckSession()!;
    Debug.prepareCheckSession(session, [urlA, urlB]);

    expect(Debug.debugMessageMap.containsKey(urlA), isFalse);
    expect(Debug.debugTimeMap.containsKey(urlA), isFalse);
  });

  test('startChecking / recordCheckResult 进入快照', () {
    final session = Debug.tryStartCheckSession()!;
    Debug.markCheckServiceStarted(session);
    Debug.prepareCheckSession(session, [urlA, urlB]);

    Debug.startChecking(session, urlA);
    Debug.recordCheckResult(
      session,
      urlA,
      const CheckSourceResult(CheckSourceStatus.passed),
    );

    final snapshot = Debug.getCheckSnapshot(session, [urlA, urlB]);
    expect(snapshot.messages[urlA], contains('开始校验'));
    expect(snapshot.messages[urlB], isEmpty);
    expect(snapshot.results[urlA]?.status, CheckSourceStatus.passed);
    expect(snapshot.results.containsKey(urlB), isFalse);
  });

  test('finishChecking 保留结束快照，take 后消费掉', () {
    final session = Debug.tryStartCheckSession()!;
    Debug.markCheckServiceStarted(session);
    Debug.prepareCheckSession(session, [urlA]);
    Debug.startChecking(session, urlA);
    Debug.recordCheckResult(
      session,
      urlA,
      const CheckSourceResult(CheckSourceStatus.failed, '解析失败'),
    );

    expect(Debug.finishChecking(session), isTrue);
    expect(Debug.isCheckServiceStarted(session), isTrue);

    final snapshot = Debug.getCheckSnapshot(session, [urlA]);
    expect(snapshot.results[urlA]?.status, CheckSourceStatus.failed);
    expect(snapshot.results[urlA]?.detail, '解析失败');

    Debug.takeCheckSnapshot(session, [urlA]);
    final afterTake = Debug.getCheckSnapshot(session, [urlA]);
    expect(afterTake.results, isEmpty);
  });

  test('结束快照最多保留 4 个（超出淘汰最旧）', () {
    final sessions = <int>[];
    for (var i = 0; i < 5; i++) {
      final session = Debug.tryStartCheckSession()!;
      Debug.markCheckServiceStarted(session);
      Debug.prepareCheckSession(session, [urlA]);
      Debug.recordCheckResult(
        session,
        urlA,
        const CheckSourceResult(CheckSourceStatus.passed),
      );
      Debug.finishChecking(session);
      sessions.add(session);
    }

    // 最旧的已被淘汰，最近 4 个仍在
    expect(Debug.isCheckServiceStarted(sessions.first), isFalse);
    for (final session in sessions.skip(1)) {
      expect(Debug.isCheckServiceStarted(session), isTrue);
    }
  });

  test('updateFinalMessage 不改写开始时间戳（respondTime 不会变成 1.7e12）', () {
    final session = Debug.tryStartCheckSession()!;
    Debug.markCheckServiceStarted(session);
    Debug.prepareCheckSession(session, [urlA]);
    Debug.startChecking(session, urlA);

    Debug.updateFinalMessage(session, urlA, '校验成功');

    final respondTime = Debug.getRespondTimeInSession(session, urlA);
    // 1 小时以内（回归：之前会把 debugTimeMap 改写成耗时，
    // 再算 now - 耗时 ≈ 1.7e12）
    expect(respondTime, lessThan(3600000));

    // 失败时额外加 timeout 惩罚
    final failed = Debug.getRespondTimeInSession(
      session,
      urlA,
      succeeded: false,
    );
    expect(failed, greaterThan(respondTime));
  });

  test('非本会话的调用被忽略', () {
    final session = Debug.tryStartCheckSession()!;
    Debug.markCheckServiceStarted(session);
    Debug.prepareCheckSession(session, [urlA]);

    final other = session + 1000;
    Debug.startChecking(other, urlA);
    Debug.recordCheckResult(
      other,
      urlA,
      const CheckSourceResult(CheckSourceStatus.passed),
    );
    Debug.updateFinalMessage(other, urlA, '不该出现');
    expect(Debug.getCheckSnapshot(session, [urlA]).results, isEmpty);
    expect(Debug.getCheckSnapshot(session, [urlA]).messages[urlA], isEmpty);
  });
}

class _NoopCallback implements Callback {
  @override
  void printLog(int state, String msg) {}
}
