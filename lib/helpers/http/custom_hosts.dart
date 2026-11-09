/// 自定义 Hosts 配置校验（可单测的纯函数）
///
/// 对应上游 OtherConfigFragment.showCustomHostsDialog 里的 `isJsonObject()`：
/// 只有 JSON 对象才算有效配置；空串表示清除（回到系统 DNS）。
/// 单条 IP 是否合法不影响格式校验——Rust 解析时会跳过非法条目。
library;

import 'dart:convert';

bool isValidCustomHosts(String value) {
  final text = value.trim();
  if (text.isEmpty) return true;
  try {
    return jsonDecode(text) is Map;
  } catch (_) {
    return false;
  }
}
