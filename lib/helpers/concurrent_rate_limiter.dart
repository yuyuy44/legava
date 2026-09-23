/// 并发限流器 - 对应原 Android 项目的 help/ConcurrentRateLimiter.kt
///
/// 用于控制书源访问的并发率，避免触发服务器限流或封禁
///
/// 支持两种模式：
/// 1. 固定间隔模式：每次访问后等待指定毫秒数（如 "1000" 表示间隔1秒）
/// 2. 频率限制模式：指定时间内允许访问次数（如 "5/1000" 表示1秒内最多5次）
library;

import '../data/entities/base_source.dart';
import 'dart:async';

/// 并发记录
class ConcurrentRecord {
  /// 是否是频率限制模式（true: 次数/毫秒, false: 固定间隔）
  final bool isConcurrent;

  /// 上次访问时间戳
  int time;

  /// 访问频率计数
  int frequency;

  ConcurrentRecord(this.isConcurrent, this.time, this.frequency);
}

/// 并发异常
class ConcurrentException implements Exception {
  final String message;
  final int waitTime;

  ConcurrentException(this.message, {required this.waitTime});

  @override
  String toString() => 'ConcurrentException: $message (wait: ${waitTime}ms)';
}

/// 并发限流器
class ConcurrentRateLimiter {
  final BaseSource? source;

  /// 并发记录表。
  ///
  /// 按 [BaseSource.getKey]（书源唯一标识）累积。历史上曾被审计指出"全文无 remove/clear、
  /// 按 sourceKey 无限增长"——实际上常驻条目数被用户的书源总数天然上界约束，并不会在单次会话内
  /// 随请求无限膨胀。此处仍加一个宽松的容量上限（[maxConcurrentRecords]），超出时淘汰最久未使用的
  /// 记录（LRU），作为长连接 App 的兜底，避免极端多书源场景下常驻内存持续增长。
  // 默认 Map 字面量即为 LinkedHashMap（保持插入顺序），`keys.first` 即最久未使用项，
  // 正好用于 LRU 淘汰。
  static final Map<String, ConcurrentRecord> _concurrentRecordMap = {};

  /// [_concurrentRecordMap] 的容量上限。
  ///
  /// 正常用户的书源数量远低于此值，淘汰逻辑几乎不会触发；仅作为长尾兜底。
  static const int maxConcurrentRecords = 4096;

  // 用于同步的锁对象 - 对应原项目的 synchronized
  static final _mapLock = Object();

  ConcurrentRateLimiter(this.source);

  /// 开始访问，进行并发判断
  ///
  /// 返回 ConcurrentRecord 或 null（如果不需要限流）
  /// 如果超出限制，抛出 ConcurrentException
  ConcurrentRecord? _fetchStart() {
    if (source == null) return null;

    final concurrentRate = source!.concurrentRate;
    if (concurrentRate == null || concurrentRate.isEmpty || concurrentRate == '0') {
      return null;
    }

    final rateIndex = concurrentRate.indexOf('/');
    final sourceKey = source!.getKey();

    // 对应原项目：synchronized(concurrentRecordMap)
    ConcurrentRecord? fetchRecord;
    lock(_mapLock, () {
      fetchRecord = _concurrentRecordMap[sourceKey];
      if (fetchRecord == null) {
        // frequency 表示「正在进行的请求数」，新建时必须为 0：
        // 固定间隔模式下 _calculateWaitTime 只要 frequency > 0 就要求等待，
        // 而 frequency 仅在 fetchEnd（请求结束后）才递减；
        // 若新建为 1，则首个请求就判定需要等待，而它自己又永远不会结束，
        // 于是 getConcurrentRecord 无限重试——请求被永久卡死（实测超时）。
        //
        // time 取 0 使「上次访问时间」远早于当前，首个请求可立即放行；
        // 随后的请求才按配置的间隔/频率进行限制。
        fetchRecord = ConcurrentRecord(rateIndex > 0, 0, 0);
        _concurrentRecordMap[sourceKey] = fetchRecord!;
        // 容量兜底：超出上限时淘汰最久未使用的记录（LinkedHashMap 迭代首元素即最旧）
        while (_concurrentRecordMap.length > maxConcurrentRecords &&
            _concurrentRecordMap.isNotEmpty) {
          _concurrentRecordMap.remove(_concurrentRecordMap.keys.first);
        }
      } else {
        // 访问已有记录，移动到末尾标记为最近使用（LRU）
        _concurrentRecordMap.remove(sourceKey);
        _concurrentRecordMap[sourceKey] = fetchRecord!;
      }
    });

    if (fetchRecord == null) return null;

    // 对应原项目：synchronized(fetchRecord!!)
    final waitTime = lock(fetchRecord!, () {
      return _calculateWaitTime(fetchRecord!, concurrentRate, rateIndex);
    });

    if (waitTime > 0) {
      throw ConcurrentException(
        '根据并发率还需等待$waitTime毫秒才可以访问',
        waitTime: waitTime,
      );
    }

    return fetchRecord;
  }

  /// 计算等待时间
  int _calculateWaitTime(ConcurrentRecord record, String concurrentRate, int rateIndex) {
    try {
      if (!record.isConcurrent) {
        // 固定间隔模式
        if (record.frequency > 0) {
          // 已经有访问线程，直接等待
          return int.parse(concurrentRate);
        }

        // 没有线程访问，判断还剩多少时间可以访问
        final nextTime = record.time + int.parse(concurrentRate);
        final now = DateTime.now().millisecondsSinceEpoch;

        if (now >= nextTime) {
          record.time = now;
          record.frequency = 1;
          return 0;
        }

        return nextTime - now;
      } else {
        // 频率限制模式（次数/毫秒）
        final sj = concurrentRate.substring(rateIndex + 1);
        final nextTime = record.time + int.parse(sj);
        final now = DateTime.now().millisecondsSinceEpoch;

        if (now >= nextTime) {
          // 已经过了限制时间，重置开始时间
          record.time = now;
          record.frequency = 1;
          return 0;
        }

        final cs = concurrentRate.substring(0, rateIndex);
        if (record.frequency > int.parse(cs)) {
          // 超出频率限制，需要等待
          return nextTime - now;
        } else {
          // 未超出限制，增加计数
          record.frequency += 1;
          return 0;
        }
      }
    } catch (_) {
      return 0;
    }
  }

  /// 访问结束 - 对应原项目 synchronized(concurrentRecord)
  void fetchEnd(ConcurrentRecord? concurrentRecord) {
    if (concurrentRecord != null && !concurrentRecord.isConcurrent) {
      lock(concurrentRecord, () {
        concurrentRecord.frequency -= 1;
      });
    }
  }

  /// 获取并发记录，若处于并发限制状态下则会等待
  ///
  /// 对应原项目 suspend fun getConcurrentRecord()
  /// 使用 Future.delayed 异步等待，释放 CPU（对应原项目的 delay()）
  Future<ConcurrentRecord?> getConcurrentRecord() async {
    while (true) {
      try {
        return _fetchStart();
      } on ConcurrentException catch (e) {
        await Future.delayed(Duration(milliseconds: e.waitTime));
      }
    }
  }

  /// 阻塞式获取并发记录
  ///
  /// 对应原项目 fun getConcurrentRecordBlocking()（使用 Thread.sleep 阻塞等待）
  ///
  /// **Dart 平台限制**: Dart 是单线程的，无法像 Android 那样使用 Thread.sleep 真正阻塞。
  /// 原项目使用 Thread.sleep(e.waitTime) 释放 CPU，但 Dart 没有等价的同步阻塞机制。
  ///
  /// 修复方案：尝试获取一次并发记录，若需要等待则直接返回 null（不支持阻塞等待）。
  /// 调用方应优先使用异步版本 [getConcurrentRecord] 或 [withLimit]。
  ConcurrentRecord? getConcurrentRecordBlocking() {
    try {
      return _fetchStart();
    } on ConcurrentException {
      // Dart 不支持阻塞等待，直接返回 null
      // 调用方应使用异步版本 getConcurrentRecord() 或 withLimit()
      return null;
    }
  }

  /// 带限流的异步执行
  Future<T> withLimit<T>(Future<T> Function() block) async {
    final concurrentRecord = await getConcurrentRecord();
    try {
      return await block();
    } finally {
      fetchEnd(concurrentRecord);
    }
  }

  /// 带限流的同步执行
  T withLimitBlocking<T>(T Function() block) {
    final concurrentRecord = getConcurrentRecordBlocking();
    try {
      return block();
    } finally {
      fetchEnd(concurrentRecord);
    }
  }
}

/// 模拟 Kotlin 的 synchronized —— 占位实现
///
/// **注意：本函数并不加锁**，只是直接执行 [block]。
///
/// 这在当前用法下是安全的，因为：
/// 1. 本项目运行在单个 isolate 内，事件循环串行执行；
/// 2. [block] 的类型是同步的 `T Function()`，其中不含 `await`，
///    因此执行期间不会被其它任务打断；
/// 3. 现有三处调用（_concurrentRecordMap 读写、_calculateWaitTime、
///    frequency 自减）都是纯同步操作。
///
/// **若将来需要在临界区内 `await`，必须改用真正的异步锁**
/// （如 `synchronized` 包的 `Lock`），否则会产生 check-then-act 竞态。
T lock<T>(Object lockObject, T Function() block) {
  return block();
}
