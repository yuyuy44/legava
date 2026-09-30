import 'java_idn.dart';
import 'public_suffix_list_data.dart';

/// okhttp `okhttp3.internal.publicsuffix.PublicSuffixDatabase` 的 Dart 移植。
///
/// **为什么需要它**：原项目 `NetworkUtils.getSubDomain()` /
/// `getSubDomainOrNull()` 调的是
/// `PublicSuffixDatabase.get().getEffectiveTldPlusOne(host)`，
/// 结果用于 Cookie 的域匹配。移植版此前用一份 150 条左右的硬编码多级后缀列表
/// 近似，对 `*.compute.amazonaws.com` 这类通配规则和
/// `!city.kobe.jp` 这类例外规则完全没有建模，会静默给出错误的域，
/// 因此这里改为完整搬运 okhttp 打包的 PSL 快照 + 原算法。
///
/// 移植依据：okhttp 5.3.2
/// `commonJvmAndroid/okhttp3/internal/publicsuffix/PublicSuffixDatabase.kt`
/// （legado 的 okhttp 版本见 `gradle/libs.versions.toml`：`okhttp = "5.3.2"`）。
///
/// 与原实现的两处等价性简化：
/// 1. okhttp 把规则表存在一个大 ByteString 里做**字节级二分查找**，
///    这里换成 `Set<String>` 成员判断。二分查找在末尾会比较剩余字节数，
///    只有长度完全相等才算命中，因此等价于精确成员判断。
/// 2. 二分查找遇到**空 label** 时会 `labels[i][0]` 越界抛
///    `ArrayIndexOutOfBoundsException`（实测 `a..b` / `.a.b` / `...` 都会抛）。
///    这里在同样的位置显式抛 [StateError]，让调用方的 runCatching 走兜底分支，
///    行为与原项目一致。
class PublicSuffixDatabase {
  PublicSuffixDatabase._();

  static Set<String>? _rules;
  static Set<String>? _exceptionRules;

  /// 对应 `PublicSuffixList.ensureLoaded()`
  static void _ensureLoaded() {
    if (_rules != null) return;
    _rules = publicSuffixRules
        .split('\n')
        .where((s) => s.isNotEmpty)
        .toSet();
    _exceptionRules = publicSuffixExceptions
        .split('\n')
        .where((s) => s.isNotEmpty)
        .toSet();
  }

  /// 返回 eTLD+1；域名本身就是公共后缀、或无法判定（含空 label 等）时抛异常。
  ///
  /// 对应 `PublicSuffixDatabase.getEffectiveTldPlusOne(domain)`：
  /// 返回 null 表示「这个域名本身就是一个公共后缀」（如 `com`、`localhost`）。
  static String? getEffectiveTldPlusOne(String domain) {
    // We use UTF-8 in the list so we need to convert to Unicode.
    final unicodeDomain = JavaIdn.toUnicode(domain);
    final domainLabels = _splitDomain(unicodeDomain);

    final rule = _findMatchingRule(domainLabels);
    if (domainLabels.length == rule.length && rule[0][0] != '!') {
      return null; // The domain is a public suffix.
    }

    final firstLabelOffset = rule[0][0] == '!'
        // Exception rules hold the effective TLD plus one.
        ? domainLabels.length - rule.length
        // Otherwise the rule is for a public suffix, so we must take one more label.
        : domainLabels.length - (rule.length + 1);

    // 注意用的是**原始** domain（未做 IDN 转换）的 label。
    if (firstLabelOffset < 0) {
      // 对应 Kotlin Iterable.drop(n) 的 require(n >= 0)
      throw ArgumentError.value(
        firstLabelOffset,
        'firstLabelOffset',
        'Requested element count is less than zero.',
      );
    }
    return _splitDomain(domain).skip(firstLabelOffset).join('.');
  }

  /// 对应 `splitDomain`：按 '.' 切分，末尾空 label（结尾的点）丢弃
  static List<String> _splitDomain(String domain) {
    final domainLabels = domain.split('.');
    if (domainLabels.last.isEmpty) {
      // allow for domain name trailing dot
      return domainLabels.sublist(0, domainLabels.length - 1);
    }
    return domainLabels;
  }

  static List<String> _findMatchingRule(List<String> domainLabels) {
    _ensureLoaded();

    // Start by looking for exact matches. We start at the leftmost label. For
    // example, foo.bar.com will look like: [foo, bar, com], [bar, com], [com].
    // The longest matching rule wins.
    String? exactMatch;
    for (var i = 0; i < domainLabels.length; i++) {
      // okhttp 在这里是字节级二分查找，遇到空 label 会越界抛异常
      if (domainLabels[i].isEmpty) {
        throw StateError('okhttp binarySearch: empty label at index $i');
      }
      final rule = _lookup(_rules!, domainLabels, i);
      if (rule != null) {
        exactMatch = rule;
        break;
      }
    }

    // In theory, wildcard rules are not restricted to having the wildcard in the
    // leftmost position. In practice, wildcards are always in the leftmost
    // position. For now, this implementation cheats and does not attempt every
    // possible permutation.
    String? wildcardMatch;
    if (domainLabels.length > 1) {
      final labelsWithWildcard = List<String>.of(domainLabels);
      for (var labelIndex = 0;
          labelIndex < labelsWithWildcard.length - 1;
          labelIndex++) {
        labelsWithWildcard[labelIndex] = '*';
        final rule = _lookup(_rules!, labelsWithWildcard, labelIndex);
        if (rule != null) {
          wildcardMatch = rule;
          break;
        }
      }
    }

    // Exception rules only apply to wildcard rules, so only try it if we matched
    // a wildcard.
    String? exception;
    if (wildcardMatch != null) {
      for (var labelIndex = 0;
          labelIndex < domainLabels.length - 1;
          labelIndex++) {
        final rule = _lookup(_exceptionRules!, domainLabels, labelIndex);
        if (rule != null) {
          exception = rule;
          break;
        }
      }
    }

    if (exception != null) {
      // Signal we've identified an exception rule.
      return '!$exception'.split('.');
    } else if (exactMatch == null && wildcardMatch == null) {
      return const ['*']; // PREVAILING_RULE：以最后一个 label 作为公共后缀
    }

    final exactRuleLabels = exactMatch?.split('.') ?? const <String>[];
    final wildcardRuleLabels = wildcardMatch?.split('.') ?? const <String>[];

    return exactRuleLabels.length > wildcardRuleLabels.length
        ? exactRuleLabels
        : wildcardRuleLabels;
  }

  /// 等价于 okhttp 的 `ByteString.binarySearch`：判断
  /// `labels[labelIndex..]` 拼起来是否**恰好**等于表里的某条规则
  static String? _lookup(Set<String> table, List<String> labels, int labelIndex) {
    final key = labels.sublist(labelIndex).join('.');
    return table.contains(key) ? key : null;
  }
}
