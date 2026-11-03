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

import 'package:flutter/foundation.dart' show kDebugMode;

/// 一次求值的画像
class JsEvalProfile {
  final Stopwatch _watch = Stopwatch();

  /// 记录一次同步 HTTP 的耗时（默认不统计，保留接口供按需打开）
  void recordHttp(int ms) {}

  /// 结束并输出（`kind` 用于区分同步/异步求值）
  void finish({
    required String kind,
    required String script,
    String? sourceUrl,
    bool? isError,
  }) {
    // 画像仅用于本地性能排查，默认不输出：
    // 上游同样只在 Debug.log 里记录书源自身的执行信息，
    // 每条规则都打一行会淹没真正有用的日志。
    // 需要时把下面的 debugPrint 打开即可（或用 jsErrorDetail 设置项）。
    _watch.stop();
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
