/// `java.net.IDN.toUnicode` 的 Dart 移植（附带 RFC 3492 punycode 编解码）。
///
/// **为什么需要它**：okhttp 的
/// `PublicSuffixDatabase.getEffectiveTldPlusOne()` 第一步就是
/// `IDN.toUnicode(domain)`——PSL 规则表里的国际化域名存的是 Unicode 形式
/// （`中国`、`닷컴`），而不是 `xn--` 形式，所以必须先把主机里的 punycode 标签
/// 还原成 Unicode 才能匹配上规则。
///
/// 移植依据：JDK 25 `java.base/java/net/IDN.java`
/// （`toUnicode(String)` = `toUnicode(input, 0)`）。
///
/// 与原实现的差异（**有意为之**，来自 Java 端行为等价性论证）：
/// * 省略了 nameprep（RFC 3491 StringPrep）。`toUnicodeInternal` 对非 ASCII
///   标签无论 nameprep 成功与否，只要结果不以 ACE 前缀开头，最后都是
///   `return label`（原样返回输入），nameprep 只影响 `startsWithACEPrefix`
///   的判断；而把一个非 ASCII 串 nameprep 成 `xn--` 开头在现实中不会发生。
/// * `IDN.toASCII` 侧同理省略 nameprep，且 flag 恒为 0（原项目调用链里就是 0），
///   因此 `USE_STD3_ASCII_RULES` 分支不生效，省掉了非 LDH 字符检查。
///
/// **已知差异**：Java 的 nameprep 用的是 IDNA2003 的「未分配码点」表，flag 为 0
/// 时遇到未分配码点会抛异常，于是该标签保持 `xn--` 原样（实测
/// `IDN.toUnicode("xn--80ak6aa92e")` 原样返回，因为它解出的 U+04CF 在 IDNA2003
/// 里是未分配的；`xn--a` 同理）。这里没有那张表，会把它们解出来。
/// 46819 + 27989 组对拍里这类差异**只出现在 `IDN.toUnicode` 的输出上，
/// Public Suffix List 的结果 0 差异**——因为规则表里不存在 `xn--` 开头的条目，
/// 解码与否都落到同一条通配兜底规则。
class JavaIdn {
  JavaIdn._();

  static const String _acePrefix = 'xn--';
  static const int _acePrefixLength = 4;
  static const int _maxLabelLength = 63;

  /// RFC 3492 常量
  static const int _base = 36;
  static const int _tmin = 1;
  static const int _tmax = 26;
  static const int _skew = 38;
  // 注意是 700 不是 72（72 是 initial_bias）——RFC 3492 Section 5
  static const int _damp = 700;
  static const int _initialBias = 72;
  static const int _initialN = 0x80;
  static const int _delimiter = 0x2D; // '-'

  /// 对应 `IDN.toUnicode(String)`，即 `toUnicode(input, 0)`。
  ///
  /// 注意：JDK 里 label 分隔符不止 `.`，还有 U+3002、U+FF0E、U+FF61。
  static String toUnicode(String input) {
    // 对应 IDN.java:198-200: if (isRootLabel(input)) return ".";
    if (_isRootLabel(input)) return '.';

    final out = StringBuffer();
    var p = 0;
    while (p < input.length) {
      final q = _searchDots(input, p);
      out.write(_toUnicodeInternal(input.substring(p, q), 0));
      // 对应 IDN.java:205-208: 还有后续 label（或保留结尾的点）时补一个 '.'
      if (q != input.length) {
        out.write('.');
      }
      p = q + 1;
    }
    return out.toString();
  }

  /// 对应 `IDN.searchDots`
  static int _searchDots(String s, int start) {
    var i = start;
    for (; i < s.length; i++) {
      if (_isLabelSeparator(s.codeUnitAt(i))) break;
    }
    return i;
  }

  /// 对应 `IDN.isRootLabel`：长度为 1 的分隔符
  static bool _isRootLabel(String s) {
    return s.length == 1 && _isLabelSeparator(s.codeUnitAt(0));
  }

  /// 对应 `IDN.isLabelSeparator`：U+002E / U+3002 / U+FF0E / U+FF61
  static bool _isLabelSeparator(int c) {
    return c == 0x2E || c == 0x3002 || c == 0xFF0E || c == 0xFF61;
  }

  /// 对应 `IDN.toUnicodeInternal`
  static String _toUnicodeInternal(String label, int flag) {
    // step 1/2：非 ASCII 标签要先走 nameprep，这里按上面的说明省略，
    // 结果一律是 label 本身。
    final dest = label;

    // step 3：校验 ACE 前缀
    if (_startsWithAcePrefix(dest)) {
      // step 4：去掉前缀
      final temp = dest.substring(_acePrefixLength);
      try {
        // step 5：punycode 解码
        final decodeOut = punycodeDecode(temp);
        // step 6 里的 nameprep 会拒绝「控制字符」（RFC 3454 表 C.2.1/C.2.2：
        // U+0000-U+001F、U+007F-U+009F），flag 为 0 时抛异常 → 返回原标签。
        // 这是 nameprep 里唯一一条既便宜又常见的规则（如 `xn--a` 解出 U+0080），
        // 其余规则（未分配码点、私有区、代理项等）见类注释里的「已知差异」。
        if (_hasProhibitedControlChar(decodeOut)) return label;
        // step 6：重新 toASCII
        final toASCIIOut = _toASCII(decodeOut, flag);
        // step 7/8：校验一致则返回解码结果
        if (_equalsIgnoreCase(toASCIIOut, dest)) {
          return decodeOut;
        }
      } catch (_) {
        // 对应 IDN.java:409-411: catch (Exception ignored) {}
      }
    }
    // 对应 IDN.java:415: return label
    return label;
  }

  /// 对应 `IDN.toASCII(String, int)`
  static String _toASCII(String input, int flag) {
    if (_isRootLabel(input)) return '.';
    final out = StringBuffer();
    var p = 0;
    while (p < input.length) {
      final q = _searchDots(input, p);
      out.write(_toASCIIInternal(input.substring(p, q), flag));
      if (q != input.length) {
        out.write('.');
      }
      p = q + 1;
    }
    return out.toString();
  }

  /// 对应 `IDN.toASCIIInternal`（flag 恒为 0，故 USE_STD3_ASCII_RULES 分支被裁掉）
  static String _toASCIIInternal(String label, int flag) {
    // step 1
    final isASCII = _isAllASCII(label);
    var dest = label; // step 2：nameprep 省略

    // step 8（前移）：空标签非法
    if (dest.isEmpty) {
      throw const FormatException('Empty label is not a legal name');
    }

    // step 3：flag 为 0 时不检查非 LDH 字符

    if (!isASCII) {
      // step 4：全 ASCII 则跳到 step 8
      if (!_isAllASCII(dest)) {
        // step 5：不能以 ACE 前缀开头
        if (!_startsWithAcePrefix(dest)) {
          // step 6/7：punycode 编码 + 转小写 + 补前缀
          dest = _acePrefix + _toASCIILower(punycodeEncode(dest));
        } else {
          throw const FormatException('The input starts with the ACE Prefix');
        }
      }
    }

    // step 8：长度必须在 1..63
    if (dest.length > _maxLabelLength) {
      throw const FormatException('The label in the input is too long');
    }
    return dest;
  }

  /// RFC 3454 表 C.2.1（ASCII 控制字符）+ C.2.2（Latin-1 控制字符）
  static bool _hasProhibitedControlChar(String input) {
    for (final c in input.codeUnits) {
      if (c <= 0x1F || (c >= 0x7F && c <= 0x9F)) return true;
    }
    return false;
  }

  /// 对应 `IDN.isAllASCII`
  static bool _isAllASCII(String input) {
    for (var i = 0; i < input.length; i++) {
      if (input.codeUnitAt(i) > 0x7F) return false;
    }
    return true;
  }

  /// 对应 `IDN.startsWithACEPrefix`（大小写不敏感，注意 JDK 的实现没有 break，
  /// 等价于「前 4 个字符全部匹配」）
  static bool _startsWithAcePrefix(String input) {
    if (input.length < _acePrefixLength) return false;
    for (var i = 0; i < _acePrefixLength; i++) {
      if (_asciiLower(input.codeUnitAt(i)) != _acePrefix.codeUnitAt(i)) {
        return false;
      }
    }
    return true;
  }

  static int _asciiLower(int ch) {
    return (ch >= 0x41 && ch <= 0x5A) ? ch + 0x20 : ch;
  }

  static String _toASCIILower(String input) {
    // 注意 codeUnits 返回的是不可变列表，必须复制一份
    final units = List<int>.of(input.codeUnits);
    for (var i = 0; i < units.length; i++) {
      units[i] = _asciiLower(units[i]);
    }
    return String.fromCharCodes(units);
  }

  /// 对应 `String.equalsIgnoreCase`（两侧都是 ASCII，逐字符折叠即可）
  static bool _equalsIgnoreCase(String a, String b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (_asciiLower(a.codeUnitAt(i)) != _asciiLower(b.codeUnitAt(i))) {
        return false;
      }
    }
    return true;
  }

  // ------------------------------------------------------------------
  // RFC 3492 punycode
  // ------------------------------------------------------------------

  /// 对应 `sun.net.idn.Punycode.decode`，输入是**去掉 `xn--` 前缀**后的串。
  static String punycodeDecode(String input) {
    final inputUnits = input.codeUnits;
    final output = <int>[];

    // 0.1/0.2：输入为空直接失败
    if (inputUnits.isEmpty) {
      throw const FormatException('punycode: empty input');
    }

    // 0.3：找最后一个分隔符
    var b = 0;
    for (var i = inputUnits.length - 1; i >= 0; i--) {
      if (inputUnits[i] == _delimiter) {
        b = i;
        break;
      }
    }

    // 基本码点原样拷出
    for (var i = 0; i < b; i++) {
      final c = inputUnits[i];
      if (c > 0x7F) {
        throw const FormatException('punycode: illegal basic code point');
      }
      output.add(c);
    }

    var idx = b > 0 ? b + 1 : 0; // b > 0 时吃掉分隔符
    var n = _initialN;
    var i = 0;
    var bias = _initialBias;

    while (idx < inputUnits.length) {
      final oldi = i;
      var w = 1;
      var k = _base;
      while (true) {
        if (idx >= inputUnits.length) {
          throw const FormatException('punycode: truncated input');
        }
        final digit = _digitValue(inputUnits[idx]);
        idx++;
        if (digit > (_maxInt - i) ~/ w) {
          throw const FormatException('punycode: overflow');
        }
        i = i + digit * w;
        final t = k <= bias
            ? _tmin
            : (k >= bias + _tmax ? _tmax : k - bias);
        if (digit < t) break;
        w = w * (_base - t);
        k += _base;
      }
      bias = _adapt(i - oldi, output.length + 1, oldi == 0);
      n = n + i ~/ (output.length + 1);
      i = i % (output.length + 1);
      if (i > output.length) {
        throw const FormatException('punycode: invalid insertion point');
      }
      output.insert(i, n);
      i++;
    }

    return String.fromCharCodes(output);
  }

  static const int _maxInt = 0x7FFFFFFFFFFFFFFF;

  /// 对应 `sun.net.idn.Punycode.encode`
  static String punycodeEncode(String input) {
    final inputRunes = input.runes.toList();
    final output = StringBuffer();

    // 基本码点先拷出
    var b = 0;
    for (final c in inputRunes) {
      if (c < 0x80) {
        output.writeCharCode(c);
        b++;
      }
    }
    var h = b;
    if (b > 0) {
      output.writeCharCode(_delimiter);
    }

    var n = _initialN;
    var delta = 0;
    var bias = _initialBias;

    while (h < inputRunes.length) {
      // 找下一个 >= n 的最小码点
      var m = _maxInt;
      for (final c in inputRunes) {
        if (c >= n && c < m) m = c;
      }
      if (m - n > (_maxInt - delta) ~/ (h + 1)) {
        throw const FormatException('punycode: overflow');
      }
      delta = delta + (m - n) * (h + 1);
      n = m;

      for (final c in inputRunes) {
        if (c < n) {
          delta++;
          if (delta == _maxInt) {
            throw const FormatException('punycode: overflow');
          }
        }
        if (c == n) {
          var q = delta;
          var k = _base;
          while (true) {
            final t = k <= bias
                ? _tmin
                : (k >= bias + _tmax ? _tmax : k - bias);
            if (q < t) break;
            output.writeCharCode(_encodeDigit(t + (q - t) % (_base - t)));
            q = (q - t) ~/ (_base - t);
            k += _base;
          }
          output.writeCharCode(_encodeDigit(q));
          bias = _adapt(delta, h + 1, h == b);
          delta = 0;
          h++;
        }
      }
      delta++;
      n++;
    }

    return output.toString();
  }

  static int _digitValue(int c) {
    if (c >= 0x41 && c <= 0x5A) return c - 0x41; // A-Z
    if (c >= 0x61 && c <= 0x7A) return c - 0x61; // a-z
    if (c >= 0x30 && c <= 0x39) return c - 0x30 + 26; // 0-9
    throw const FormatException('punycode: illegal digit');
  }

  static int _encodeDigit(int d) {
    return d < 26 ? d + 0x61 : d - 26 + 0x30; // a-z / 0-9
  }

  /// RFC 3492 adapt
  static int _adapt(int delta, int numPoints, bool firstTime) {
    var d = firstTime ? delta ~/ _damp : delta ~/ 2;
    d = d + d ~/ numPoints;
    var k = 0;
    while (d > ((_base - _tmin) * _tmax) ~/ 2) {
      d = d ~/ (_base - _tmin);
      k += _base;
    }
    return k + (((_base - _tmin + 1) * d) ~/ (d + _skew));
  }
}
