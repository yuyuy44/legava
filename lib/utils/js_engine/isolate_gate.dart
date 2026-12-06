/// 跨 isolate 同步门闩。
///
/// QuickJS 的 `sendMessage` 是 FFI 同步回调：JS 求值线程会一直停在回调里，
/// 直到 Dart 侧返回。上游 Rhino 正是靠 `runBlocking` 让 JS 线程等 WebView，
/// 本端把 JS 求值放进 worker isolate 后，需要一个**不依赖 Dart 事件循环**
/// 的等待机制——因为 worker 此刻正被 FFI 占住，收不了 SendPort 消息。
///
/// 这里用进程内共享的原生内存（`IntPtr` 槽 + `Utf8` 字符串地址）实现：
/// 同一进程的所有 isolate 共享地址空间，写槽是原子对齐写（与
/// flutter_qjs_next 的 moduleHandler 同一套做法，见其 isolate.dart:140）。
/// 因此**不需要改 Rust、不需要重建 DLL**。
///
/// 槽方向：
///   command 主 → worker（求值命令）
///   reply   worker → 主（求值结果）
///   ready   worker → 主（引擎就绪）
///   requests[i] worker → 主（第 i 个桥调用）
///   results[i]  主 → worker（第 i 个桥调用结果）
library;

import 'dart:ffi';
import 'dart:io' show sleep;

import 'package:ffi/ffi.dart';

class IsolateGate {
  /// 并发桥调用槽数。worker 单线程串行求值，正常一次只占 1 个；留余量给
  /// 嵌套求值（例如桥回调内部又触发一次 JS 求值）。
  static const int slotCount = 32;

  /// 轮询间隔。1ms 与 flutter_qjs_next 的 moduleHandler 一致。
  static const Duration _poll = Duration(milliseconds: 1);

  /// 阻塞等待的兜底上限，避免 worker 崩溃后主 isolate 永久卡死。
  static const int _defaultTimeoutMs = 60000;

  final Pointer<IntPtr> _command;
  final Pointer<IntPtr> _reply;
  final Pointer<IntPtr> _ready;
  final Pointer<IntPtr> _requests;
  final Pointer<IntPtr> _results;
  bool _disposed = false;

  IsolateGate()
    : _command = calloc<IntPtr>(),
      _reply = calloc<IntPtr>(),
      _ready = calloc<IntPtr>(),
      _requests = calloc<IntPtr>(slotCount),
      _results = calloc<IntPtr>(slotCount);

  /// 传给 worker isolate 的地址表（纯 int，可安全跨 isolate）
  Map<String, int> get addresses => <String, int>{
    'command': _command.address,
    'reply': _reply.address,
    'ready': _ready.address,
    'requests': _requests.address,
    'results': _results.address,
  };

  bool get isReady => _ready.value == 1;

  /// worker 已释放引擎并退出；主 isolate 需等到这个状态才能释放共享内存，
  /// 否则 worker 可能还在读槽，形成 use-after-free。
  bool get isClosed => _ready.value == 2;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    calloc.free(_command);
    calloc.free(_reply);
    calloc.free(_ready);
    calloc.free(_requests);
    calloc.free(_results);
  }

  // ==================== 主 isolate 侧 ====================

  void sendCommand(String json) => _publish(_command, json);

  String? takeReply() => _take(_reply);

  /// 发布桥结果。worker 超时后会把结果槽标记为 -1；迟到结果必须丢弃，
  /// 否则会污染下一轮同槽的桥调用。
  void publishBridgeResult(int index, String json) {
    final slot = _results + index;
    if (slot.value == -1) {
      slot.value = 0;
      return;
    }
    _publish(slot, json);
  }

  /// 领取 worker 发来的桥请求（返回 null 表示该槽空闲）。
  String? takeBridgeRequest(int index) => _take(_requests + index);

  /// 同步等待 worker 就绪。用于让 `createRuntime()` 保持同步签名，
  /// 从而不必改动任何引擎创建调用点。
  bool waitReady({int timeoutMs = 15000}) {
    // 用墙钟而不是循环次数：Windows 的 sleep(1ms) 实际可能接近 15ms，
    // 迭代计时会把 15s 放大成几分钟，表现为假死。
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (_ready.value == 0 && DateTime.now().isBefore(deadline)) {
      sleep(_poll);
    }
    return _ready.value != 0;
  }

  /// 同步等待求值结果。等待期间**主动 drain 桥请求**，否则 worker 会卡在
  /// 它的 FFI 回调里，形成互等。
  String? waitReplySync({
    required void Function(int index) onBridgeRequest,
    int timeoutMs = _defaultTimeoutMs,
  }) {
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      for (var i = 0; i < slotCount; i++) {
        if ((_requests + i).value != 0) onBridgeRequest(i);
      }
      final reply = takeReply();
      if (reply != null) return reply;
      sleep(_poll);
    }
    return null;
  }

  /// 异步等待求值结果：每次让出事件循环，主 isolate（WebView 所在）保持可用。
  /// 这是 `java.webView` 严格等价的关键。
  Future<String?> waitReplyAsync({
    required Future<void> Function(int index) onBridgeRequest,
    int timeoutMs = _defaultTimeoutMs,
    bool Function(String reply)? accept,
  }) async {
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (DateTime.now().isBefore(deadline)) {
      var handled = 0;
      for (var i = 0; i < slotCount; i++) {
        if ((_requests + i).value != 0) {
          await onBridgeRequest(i);
          handled++;
        }
      }
      final reply = takeReply();
      // 超时任务的迟到 reply 必须丢弃并继续等，否则会被下一次求值误当成
      // 自己的结果（单 reply 槽 + 无请求编号时会出现这种串话）。
      if (reply != null && (accept == null || accept(reply))) return reply;
      // 密集 Packages.* 书源（签名算法）一次求值会触发几百次桥调用。
      // 刚处理过桥请求就立刻再轮询一轮，避免每次都白等 1ms；空闲时才
      // 用常规间隔，不在长时间 WebView 渲染期间空转 CPU。
      await Future<void>.delayed(handled > 0 ? Duration.zero : _poll);
    }
    return null;
  }

  // ==================== worker isolate 侧（静态，按地址访问） ====================

  static void signalReady(int readyAddress) {
    Pointer<IntPtr>.fromAddress(readyAddress).value = 1;
  }

  static void signalClosed(int readyAddress) {
    Pointer<IntPtr>.fromAddress(readyAddress).value = 2;
  }

  static String? takeCommand(int commandAddress) =>
      _take(Pointer<IntPtr>.fromAddress(commandAddress));

  static void publishReply(int replyAddress, String json) =>
      _publish(Pointer<IntPtr>.fromAddress(replyAddress), json);

  static void publishBridgeRequest(
    int requestsAddress,
    int resultsAddress,
    int index,
    String json,
  ) {
    // 新请求前清掉上一轮超时留下的取消标记/迟到结果。
    (Pointer<IntPtr>.fromAddress(resultsAddress) + index).value = 0;
    _publish(Pointer<IntPtr>.fromAddress(requestsAddress) + index, json);
  }

  /// worker 阻塞等某个桥调用的结果。
  static String? waitBridgeResult(
    int resultsAddress, {
    int index = 0,
    int timeoutMs = _defaultTimeoutMs,
  }) {
    final slot = Pointer<IntPtr>.fromAddress(resultsAddress) + index;
    final deadline = DateTime.now().add(Duration(milliseconds: timeoutMs));
    while (slot.value == 0 && DateTime.now().isBefore(deadline)) {
      sleep(_poll);
    }
    if (!DateTime.now().isBefore(deadline)) {
      // 保留取消标记，由主侧 publishBridgeResult 消费；不能在 worker 侧清掉，
      // 否则迟到的异步桥结果仍会写进同一个槽。
      slot.value = -1;
      return '';
    }
    return _take(slot);
  }

  /// 把字符串写入槽：分配原生 Utf8，槽里放地址，由领取方读取并释放。
  static void _publish(Pointer<IntPtr> slot, String value) {
    final ptr = value.toNativeUtf8();
    slot.value = ptr.address;
  }

  /// 读取并清空槽。`null` 表示槽里没有内容。
  static String? _take(Pointer<IntPtr> slot) {
    final address = slot.value;
    if (address == 0) return null;
    slot.value = 0;
    // 负值只作「失败」标记，不是可释放的指针。
    if (address < 0) return '';
    final ptr = Pointer<Utf8>.fromAddress(address);
    final value = ptr.toDartString();
    malloc.free(ptr);
    return value;
  }
}

/// 「只收集桥回调、不注册到 JS 引擎」的宿主。
///
/// `JsBridge` 在 `_engine` 不是 `JavascriptRuntime` 时会走
/// `registerBridge(name, callback)` 降级分支，回调里没有任何 JS 注入副作用
/// ——正好可以把整套 `java.*` 桥回调导出给 worker isolate 转发，而无需改动
/// 那上百个 `_register` / `_registerAsync` 调用。
///
/// 放在这里（只依赖 dart:ffi）是为了让 `js_bridge.dart` 能识别它而不产生
/// 与 `worker_js_evaluator.dart` 的循环 import。
abstract class RemoteBridgeCollector {
  void registerBridge(String name, dynamic Function(dynamic) callback);

  /// 注销一次性桥（如 evalJSAsync 的临时结果通道）。
  void unregisterBridge(String name);

  /// 异步桥：返回值必须按字符串回传，因为 `kJavaObjectScript` 里对
  /// `connect` / `ajax` 等结果做了 `JSON.parse`，与 `_registerAsync` 的
  /// 现有 JS 包装层约定一致。
  void registerAsyncBridge(
    String name,
    Future<dynamic> Function(dynamic) callback,
  );
}
