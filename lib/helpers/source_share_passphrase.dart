/// 源分享口令编解码 - 对应原项目 help/SourceSharePassphrase.kt
///
/// 口令格式：`复制口令到阅读导入` + 混淆 URL + `！` + 类型码 + `©` + 有效期
/// + `¥Legado^`。URL 经固定字符映射混淆（种子为分享时刻，解码端无需种子），
/// 有效期 7 位（秒/毫秒）或 0 表示永久。
library;

import 'dart:math';

/// 口令类型
enum SharePassphraseType {
  bookSource('sy'),
  rssSource('dy'),
  dictRule('zd'),
  replaceRule('jh'),
  tocRule('ml'),
  ttsRule('ld'),
  autoTask('rw');

  final String code;
  const SharePassphraseType(this.code);

  static SharePassphraseType? fromCode(String code) {
    for (final type in SharePassphraseType.values) {
      if (type.code == code) return type;
    }
    return null;
  }
}

/// 口令解码结果
sealed class PassphraseDecodeResult {
  const PassphraseDecodeResult();
}

class PassphraseSuccess extends PassphraseDecodeResult {
  final String url;
  final SharePassphraseType type;
  final int expiresAt;
  final String customWord;

  const PassphraseSuccess({
    required this.url,
    required this.type,
    required this.expiresAt,
    required this.customWord,
  });
}

class PassphraseNotFound extends PassphraseDecodeResult {
  const PassphraseNotFound();
}

class PassphraseInvalid extends PassphraseDecodeResult {
  const PassphraseInvalid();
}

class PassphraseExpired extends PassphraseDecodeResult {
  final int expiresAt;
  const PassphraseExpired(this.expiresAt);
}

/// 分享口令编解码
class SourceSharePassphrase {
  const SourceSharePassphrase._();

  /// 最大有效期（天）（对应上游 MAX_EXPIRY_DAYS）
  static const int maxExpiryDays = 36500;

  static const int _millisPerDay = 24 * 60 * 60 * 1000;

  /// 有效期精度（对应上游 EXPIRY_PRECISION）
  static const int _expiryPrecision = 1000000;

  static const String _httpsMarker = '#L:';
  static const String _httpMarker = '#L0:';
  static const String _prefix = '复制口令到阅读导入';
  static const String _customWord = 'Legado';

  /// 字符映射表（对应上游 mappings；LinkedHashMap 保序）
  static const Map<String, List<String>> _mappings = {
    'https://': ['#L:'],
    'http://': ['#L0:'],
    '.': ['电', '店', '垫', '殿', '。'],
    '%': ['白', '百', '拜', '摆', '💯'],
    '/': ['杠', '刚', '钢', '岗', '🎹'],
    'zip': ['压', '亚', '呀', '牙', '🦆'],
    'json': ['串', '穿', '船', '传', '🚢'],
    '4': ['四', '是', '时', '丝', '🕓'],
    '5': ['五', '武', '误', '勿', '🕔'],
    '6': ['六', '刘', '留', '陆', '🕕'],
    '0': ['零', '另', '玲', '灵', '⏰'],
    'com': ['🛜1', '🌐1', '🌏1'],
    'cn': ['🛜2', '🌐2', '🌏2'],
    'net': ['🛜3', '🌐3', '🌏3'],
    'org': ['🛜7', '🌐7', '🌏7'],
    'xyz': ['🛜8', '🌐8', '🌏8'],
    'me': ['🛜9', '🌐9', '🌏9'],
  };

  /// 编码键（按长度降序，保证最长匹配）
  static final List<String> _encodeKeys =
      _mappings.keys.toList()..sort((a, b) => b.length.compareTo(a.length));

  /// 反向映射（按长度降序）
  static final List<MapEntry<String, String>> _reverseMappings = () {
    final entries = <MapEntry<String, String>>[];
    _mappings.forEach((original, replacements) {
      for (final replacement in replacements) {
        entries.add(MapEntry(replacement, original));
      }
    });
    entries.sort((a, b) => b.key.length.compareTo(a.key.length));
    return entries;
  }();

  /// URL 中无法安全编码的 token（对应上游 unsafeUrlTokens）
  static final List<String> _unsafeUrlTokens = [
    ..._mappings.values.expand((list) => list),
    '！',
    '©',
    '¥',
    '^',
  ];

  /// URL 是否可编码为口令（对应上游 canEncode）
  static bool canEncode(String url) {
    if (!isSupportedUrl(url)) return false;
    return _unsafeUrlTokens.every((token) => !url.contains(token));
  }

  /// 生成口令（对应上游 encode）
  static String encode(
    String url,
    SharePassphraseType type,
    int expiryDays, {
    int? time,
  }) {
    if (!canEncode(url)) {
      throw ArgumentError('URL cannot be safely shared as a passphrase');
    }
    final now = time ?? DateTime.now().millisecondsSinceEpoch;
    final random = Random(now);
    final buffer = StringBuffer();
    var index = 0;
    while (index < url.length) {
      final key = _encodeKeys.firstWhereOrNull(
        (k) => url.startsWith(k, index),
      );
      if (key == null) {
        buffer.write(url[index]);
        index++;
      } else {
        final replacements = _mappings[key]!;
        buffer.write(replacements[random.nextInt(replacements.length)]);
        index += key.length;
      }
    }
    final safeDays = expiryDays.clamp(0, maxExpiryDays);
    final expiresAt = safeDays == 0
        ? 0
        : now + safeDays * _millisPerDay;
    final expiryToken = expiresAt.toString().substring(0, min(7, expiresAt.toString().length));
    return '$_prefix$buffer！${type.code}©$expiryToken¥$_customWord^';
  }

  /// 解析口令（对应上游 decode）
  static PassphraseDecodeResult decode(String text, {int? time}) {
    final now = time ?? DateTime.now().millisecondsSinceEpoch;
    final prefixIndex = text.indexOf(_prefix);
    if (prefixIndex < 0) return const PassphraseNotFound();
    final markerSearchStart = prefixIndex + _prefix.length;
    final httpsIndex = text.indexOf(_httpsMarker, markerSearchStart);
    final httpIndex = text.indexOf(_httpMarker, markerSearchStart);
    final candidates = [httpsIndex, httpIndex].where((i) => i >= 0).toList()
      ..sort();
    if (candidates.isEmpty) return const PassphraseInvalid();
    final urlStart = candidates.first;
    final typeSeparator = text.indexOf('！', urlStart);
    if (typeSeparator <= urlStart) return const PassphraseInvalid();
    final metadataSeparator = text.indexOf('©', typeSeparator + 1);
    if (metadataSeparator <= typeSeparator + 1) return const PassphraseInvalid();
    final expirySeparator = text.indexOf('¥', metadataSeparator + 1);
    if (expirySeparator <= metadataSeparator + 1) return const PassphraseInvalid();
    final suffixEnd = text.indexOf('^', expirySeparator + 1);
    if (suffixEnd <= expirySeparator + 1) return const PassphraseInvalid();

    final type = SharePassphraseType.fromCode(
      text.substring(typeSeparator + 1, metadataSeparator),
    );
    if (type == null) return const PassphraseInvalid();
    final expiryToken = text.substring(metadataSeparator + 1, expirySeparator);
    if (expiryToken.split('').any((c) => !RegExp(r'[0-9]').hasMatch(c))) {
      return const PassphraseInvalid();
    }
    final int expiresAt;
    if (expiryToken.length == 1) {
      if (expiryToken != '0') return const PassphraseInvalid();
      expiresAt = 0;
    } else if (expiryToken.length == 7) {
      expiresAt = int.parse(expiryToken) * _expiryPrecision;
    } else if (expiryToken.length == 10) {
      expiresAt = int.parse(expiryToken) * 1000;
    } else if (expiryToken.length == 13) {
      expiresAt = int.parse(expiryToken);
    } else {
      return const PassphraseInvalid();
    }
    if (expiresAt > 0 && expiresAt < now) {
      return PassphraseExpired(expiresAt);
    }

    final url = _decodeUrl(text.substring(urlStart, typeSeparator).trim());
    if (!isSupportedUrl(url)) return const PassphraseInvalid();
    return PassphraseSuccess(
      url: url,
      type: type,
      expiresAt: expiresAt,
      customWord: text.substring(expirySeparator + 1, suffixEnd),
    );
  }

  static String _decodeUrl(String value) {
    final buffer = StringBuffer();
    var index = 0;
    while (index < value.length) {
      final mapping = _reverseMappings.firstWhereOrNull(
        (m) => value.startsWith(m.key, index),
      );
      if (mapping == null) {
        buffer.write(value[index]);
        index++;
      } else {
        buffer.write(mapping.value);
        index += mapping.key.length;
      }
    }
    return buffer.toString();
  }

  /// URL 是否为受支持的 http(s) 链接（对应上游 isSupportedUrl）
  static bool isSupportedUrl(String url) {
    if (!url.startsWith('https://') && !url.startsWith('http://')) return false;
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return uri.host.trim().isNotEmpty;
  }
}

extension _FirstWhereOrNull<T> on List<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final element in this) {
      if (test(element)) return element;
    }
    return null;
  }
}
