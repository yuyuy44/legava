import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/ui/rss/source/debug/rss_source_debug_view_model.dart';

/// 订阅源调试页 autoDispose 的销毁竞态
///
/// 用户报的崩溃：页面退出后 provider 已 dispose，但 `startDebug` 的
/// `await Debug.startDebugRss(...)` 还没结束，`finally` 中再次读写
/// `state` 触发：
/// `Cannot use the Ref ... after it has been disposed`。
///
/// 这里验证销毁后调用各公开入口都不会再触碰 `ref`/`state`。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Debug.isChecking = false;
    Debug.cancelDebug(destroy: true);
  });

  tearDown(() {
    Debug.cancelDebug(destroy: true);
  });

  test('销毁后 addLog / clearLogs / initData / startDebug 不再抛异常', () async {
    final container = ProviderContainer();
    final notifier = container.read(
      rssSourceDebugViewModelProvider('https://a.example').notifier,
    );
    container.dispose();
    await Future<void>.delayed(Duration.zero);

    // 不抛 UnmountedRefException / Ref disposed 异常即通过
    expect(() => notifier.addLog(1, '普通日志'), returnsNormally);
    expect(() => notifier.addLog(-1, '错误日志'), returnsNormally);
    expect(notifier.clearLogs, returnsNormally);
    await notifier.initData();
    await notifier.startDebug();
    await notifier.selectSort(0);
  });

  test('调试通道按 owner 释放，不会误取消其它调试会话', () {
    final owner = _Callback();
    final other = _Callback();

    expect(Debug.tryAcquireCallback(owner), isTrue);
    // 已被占用时，另一个会话拿不到通道
    expect(Debug.tryAcquireCallback(other), isFalse);

    // 非持有者不能取消（页面 onDispose 不应误杀其它会话）
    expect(Debug.cancelDebug(destroy: true, owner: other), isFalse);
    expect(Debug.callback, same(owner));

    // 持有者可以正常释放
    expect(Debug.cancelDebug(destroy: true, owner: owner), isTrue);
    expect(Debug.callback, isNull);
  });
}

class _Callback implements Callback {
  @override
  void printLog(int state, String msg) {}
}
