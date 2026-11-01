/// 规则 JS 求值耗时画像（仅 debug 输出）
///
/// 背景：部分书源的规则 JS 会做**同步 HTTP**（`Packages.java.net.URL` /
/// `java.ajax` 走 `pkgSyncAjax`），而 JS 求值跑在 UI isolate 上，
/// 期间界面是冻结的。用户反馈「有时要等很久」，但看不出时间花在哪。
///
/// 这里在一次求值的前后打点，把「总耗时 / 其中同步 HTTP 次数与总耗时」
/// 一起打出来，用来区分：
/// - HTTP 慢（服务端 / 链路）→ 总耗时 ≈ HTTP 耗时
/// - 引擎本身慢（jsLib 解析、大脚本）→ 总耗时远大于 HTTP
/// - 设备池失效导致重复注册 → HTTP 次数明显变多
///
/// 只在 `kDebugMode` 下生效，release 里全部是空操作。
library;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

/// 一次求值的画像
class JsEvalProfile {
  final Stopwatch _watch = Stopwatch();
  int _httpCount = 0;
  int _httpMs = 0;

  /// 记录一次同步 HTTP 的耗时
  void recordHttp(int ms) {
    _httpCount++;
    _httpMs += ms;
  }

  /// 结束并输出（`kind` 用于区分同步/异步求值）
  void finish({
    required String kind,
    required String script,
    String? sourceUrl,
    bool? isError,
  }) {
    if (!kDebugMode) return;
    _watch.stop();
    final total = _watch.elapsedMilliseconds;
    // 太快的规则不值得刷屏（阈值 300ms）
    if (total < 300 && _httpCount == 0) return;
    debugPrint(
      '[js-eval] $kind 总耗时 $total ms | HTTP $_httpCount 次 共 $_httpMs ms '
      '| err=${isError ?? '-'} | 源=${sourceUrl ?? '-'} | 脚本=${_excerpt(script)}',
    );
  }

  static String _excerpt(String script) {
    final oneLine = script.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (oneLine.length <= 60) return oneLine;
    return '${oneLine.substring(0, 60)}…';
  }

  JsEvalProfile() {
    if (kDebugMode) _watch.start();
  }
}

/// 当前正在进行的求值（同步求值天然串行，异步求值并发时取最后一个，
/// 只用于诊断，够用）
JsEvalProfile? _current;

/// 开始一次求值画像
JsEvalProfile beginJsEvalProfile() {
  final profile = JsEvalProfile();
  if (kDebugMode) _current = profile;
  return profile;
}

/// 记录一次同步 HTTP（供 `pkgSyncAjax` 调用）
void recordJsEvalHttp(int ms) {
  if (!kDebugMode) return;
  _current?.recordHttp(ms);
}

/// 结束求值画像并输出
void finishJsEvalProfile(
  JsEvalProfile profile, {
  required String kind,
  required String script,
  String? sourceUrl,
  bool? isError,
}) {
  profile.finish(
    kind: kind,
    script: script,
    sourceUrl: sourceUrl,
    isError: isError,
  );
}
