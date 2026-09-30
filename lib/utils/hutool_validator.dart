/// `cn.hutool.core.lang.Validator.isIpv4` / `isIpv6` 的 Dart 移植。
///
/// 原项目 `NetworkUtils.isIPv4Address()` / `isIPv6Address()` 走的是 hutool 的
/// `Validator`（`NetworkUtils.kt:281`、`NetworkUtils.kt:288`），本质是两条正则，
/// **不是** `InetAddress` 解析。Dart 的 `InternetAddress.tryParse` 语义跟这两条
/// 正则差得挺远（前导零、压缩段、带作用域 ID 的 IPv6、`::ffff:1.2.3.4` 等），
/// 所以这里照搬 hutool 的正则，而不是换成"更标准"的解析器。
///
/// 移植依据：hutool-core 5.8.22（legado `gradle/libs.versions.toml`：
/// `hutool = "5.8.22"`）
/// - `Validator.isIpv4` → `isMatchRegex(IPV4, value)`
/// - `ReUtil.isMatch` → `pattern.matcher(content).matches()`（**全串匹配**）
/// - 正则常量在 `RegexPool.IPV4` / `RegexPool.IPV6`
class HutoolValidator {
  HutoolValidator._();

  /// `RegexPool.IPV4`（已自带 `^...$`）
  ///
  /// 注意第二段是 `[0-1]?\d?\d`，所以 `099`、`04` 这类**带前导零**的段也是合法的
  /// ——`InternetAddress.tryParse` 在部分 Dart 版本里会拒绝，这里以 hutool 为准。
  static final RegExp ipv4 = RegExp(
    r'^(25[0-5]|2[0-4]\d|[0-1]?\d?\d)\.(25[0-5]|2[0-4]\d|[0-1]?\d?\d)'
    r'\.(25[0-5]|2[0-4]\d|[0-1]?\d?\d)\.(25[0-5]|2[0-4]\d|[0-1]?\d?\d)$',
  );

  /// `RegexPool.IPV6`
  ///
  /// hutool 这条正则**没有** `^...$`（`matches()` 本身要求全串匹配），这里补上
  /// `^(?:...)$` 以等价。
  static final RegExp ipv6 = RegExp(
    r'^(?:([0-9a-fA-F]{1,4}:){7}[0-9a-fA-F]{1,4}'
    r'|([0-9a-fA-F]{1,4}:){1,7}:'
    r'|([0-9a-fA-F]{1,4}:){1,6}:[0-9a-fA-F]{1,4}'
    r'|([0-9a-fA-F]{1,4}:){1,5}(:[0-9a-fA-F]{1,4}){1,2}'
    r'|([0-9a-fA-F]{1,4}:){1,4}(:[0-9a-fA-F]{1,4}){1,3}'
    r'|([0-9a-fA-F]{1,4}:){1,3}(:[0-9a-fA-F]{1,4}){1,4}'
    r'|([0-9a-fA-F]{1,4}:){1,2}(:[0-9a-fA-F]{1,4}){1,5}'
    r'|[0-9a-fA-F]{1,4}:((:[0-9a-fA-F]{1,4}){1,6})'
    r'|:((:[0-9a-fA-F]{1,4}){1,7}|:)'
    r'|fe80:(:[0-9a-fA-F]{0,4}){0,4}%[0-9a-zA-Z]+'
    r'|::(ffff(:0{1,4})?:)?((25[0-5]|(2[0-4]|1?[0-9])?[0-9])\.){3}'
    r'(25[0-5]|(2[0-4]|1?[0-9])?[0-9])'
    r'|([0-9a-fA-F]{1,4}:){1,4}:((25[0-5]|(2[0-4]|1?[0-9])?[0-9])\.){3}'
    r'(25[0-5]|(2[0-4]|1?[0-9])?[0-9]))$',
  );

  /// 对应 `Validator.isIpv4`（`IPV4` 全串匹配）
  static bool isIpv4(String? value) {
    if (value == null) return false;
    return ipv4.hasMatch(value);
  }

  /// 对应 `Validator.isIpv6`（`IPV6` 全串匹配）
  static bool isIpv6(String? value) {
    if (value == null) return false;
    return ipv6.hasMatch(value);
  }
}
