/// HTTP 栈选择（单栈化开关）
///
/// 背景：部分站点（如 zzbook.net，`server: 99cache`）把防爬 token 绑在**铸造它的
/// TLS 指纹**上。`java.ajax` 走 Rust/rustls 铸 token，页面请求若走 Dio/dart:io，
/// 指纹不同 → 服务端判无效 → 回 278 字节壳页 → 列表恒为 0，且没有任何日志线索。
///
/// 所以书源规则路径（`AnalyzeUrl`）默认改走 Rust（与 `java.ajax` 同栈）。
/// 详细评估见 `docs/http-single-stack.md`。
///
/// 这里保留一个**逃生开关**：万一某个源在 Rust 栈上出现回归（Dio 有而 Rust 没有
/// 的行为），把它关掉即可整体退回 Dio，不需要改代码重新发版。
library;

import '../../utils/rust_lib.dart';

class HttpStackConfig {
  HttpStackConfig._();

  /// 书源规则请求是否走 Rust 单栈（默认开）
  ///
  /// 关掉后 `AnalyzeUrl` 回到 Dio，与 `java.ajax` 重新分裂成两个栈。
  static bool useRustForRules = true;

  /// 原生库是否可用（Android/iOS 没构建 .so/.a 时不可用）
  static bool get rustAvailable => RustLib.isAvailable;

  /// 实际生效的选择：开关打开**且**原生库可用
  static bool get rulesUseRust => useRustForRules && rustAvailable;
}
