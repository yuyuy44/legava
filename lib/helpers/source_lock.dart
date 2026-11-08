/// 书源并发工具的全局状态
///
/// 对应上游 `SourceLock.kt`：进程级 `ConcurrentHashMap`，key 维度是
/// `sourceKey@name`。之前这些状态放在 `kJavaObjectScript` 里，而该脚本在
/// **每次 eval 前都会重新求值**，导致 `java.tick(name)` 每次都从 0 开始，
/// `singleFlight` 的 epoch 也跨不了调用。把状态移到宿主 Dart 全局后，
/// 多次 evalJS、多个作用域之间都能保持，与上游进程级语义一致。
library;

/// 上游 SourceLock.MAX_WAIT_MS
const int kSourceLockMaxWaitMs = 300000;

/// 上游 SourceLock 默认超时
const int kSourceLockDefaultWaitMs = 15000;

/// 上游 SourceLock.MAX_COUNTERS
const int kSourceLockMaxCounters = 4096;

class _Flight {
  int epoch = 0;
  bool held = false;
}

final Map<String, _Flight> _flights = <String, _Flight>{};
final Map<String, int> _counters = <String, int>{};
final List<String> _counterOrder = <String>[];

/// 构造并发 key，并按上游规则校验
///
/// 上游 `sourceConcurrencyKey`：name 不能为空白、长度 <= 256，且必须能
/// 拿到书源 key（否则抛「并发工具只能在书源、订阅源或朗读源中使用」）。
String sourceConcurrencyKey(String name, String sourceKey, {int? timeoutMs}) {
  if (name.trim().isEmpty || name.length > 256) {
    throw ArgumentError('name 不能为空且长度不能超过 256');
  }
  if (sourceKey.isEmpty) {
    throw StateError('并发工具只能在书源、订阅源或朗读源中使用');
  }
  final wait = timeoutMs ?? kSourceLockDefaultWaitMs;
  if (wait < 0 || wait > kSourceLockMaxWaitMs) {
    throw ArgumentError('timeoutMs 必须在 0..$kSourceLockMaxWaitMs 之间');
  }
  return '$sourceKey@$name';
}

/// 尝试进入 singleFlight
///
/// 上游是 `tryLock(waitMs)` + epoch 判定：同线程重入直接跳过；等待期间
/// 若已有一次成功执行（epoch 变化）则丢弃本次。本端 JS 求值在主 isolate
/// 同步串行，不存在真并行，故 `held` 只需表达重入；epoch 仍保留，便于
/// 后续接入异步桥/多 isolate 时维持合并语义。
bool sourceSingleFlightBegin(String key) {
  final flight = _flights.putIfAbsent(key, () => _Flight());
  if (flight.held) return false;
  flight.held = true;
  return true;
}

/// 结束 singleFlight；成功执行才推进 epoch
void sourceSingleFlightEnd(String key, {required bool success}) {
  final flight = _flights[key];
  if (flight == null) return;
  flight.held = false;
  if (success) flight.epoch++;
}

/// tick：进程全局、accessOrder LRU、返回旧值
int sourceTick(String key) {
  final value = _counters[key] ?? 0;
  _counters[key] = value >= 0x7fffffff ? 0 : value + 1;
  _counterOrder.remove(key);
  _counterOrder.add(key);
  while (_counterOrder.length > kSourceLockMaxCounters) {
    _counters.remove(_counterOrder.removeAt(0));
  }
  return value;
}

/// 仅供测试：重置全局状态
void resetSourceLockForTest() {
  _flights.clear();
  _counters.clear();
  _counterOrder.clear();
}
