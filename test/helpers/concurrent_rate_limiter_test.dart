import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/concurrent_rate_limiter.dart';

/// 并发限流器测试
///
/// 重点覆盖「固定间隔」模式不会把请求永久卡死：
/// 曾因新建记录的 frequency 初始化为 1，而该模式只要 frequency > 0 就要求等待，
/// 且 frequency 仅在请求结束后才递减，导致请求永远无法开始（实测永久挂起）。
/// 表现为书源探索无响应、页面一直转圈。
class _TestSource extends BookSource {
  _TestSource(String? rate) {
    concurrentRate = rate;
  }
}

void main() {
  test('固定间隔模式：首个请求不会被卡死', () async {
    final limiter = ConcurrentRateLimiter(_TestSource('1000'));
    final result = await limiter
        .withLimit(() async => 'ok')
        .timeout(const Duration(seconds: 5), onTimeout: () => 'TIMEOUT');
    expect(result, 'ok');
  });

  test('固定间隔模式：并发的后续请求仍受间隔限制', () async {
    final limiter = ConcurrentRateLimiter(_TestSource('1000'));
    final first = limiter.withLimit(() async {
      await Future.delayed(const Duration(milliseconds: 800));
      return 'first';
    });
    await Future.delayed(const Duration(milliseconds: 50));

    final sw = Stopwatch()..start();
    final second = await limiter
        .withLimit(() async => 'second')
        .timeout(const Duration(seconds: 5), onTimeout: () => 'TIMEOUT');
    sw.stop();
    await first;

    expect(second, 'second');
    // 应被间隔挡住，而不是立即返回
    expect(sw.elapsedMilliseconds, greaterThan(500));
  });

  test('频率模式与未设置时均放行', () async {
    for (final rate in ['5/1000', null, '0']) {
      final limiter = ConcurrentRateLimiter(_TestSource(rate));
      final result = await limiter
          .withLimit(() async => 'ok')
          .timeout(const Duration(seconds: 3), onTimeout: () => 'TIMEOUT');
      expect(result, 'ok', reason: 'rate=$rate 不应被卡住');
    }
  });
}
