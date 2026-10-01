/// URL 编码工具
///
/// 原项目里「URL 编码」其实是三套语义不同的实现，legava 之前统一用
/// `Uri.encodeComponent` 代替，三处结果都不对（不报错，只是静默给错结果）。
/// 这里按原项目逐个还原：
///
/// 1. [jsEncodeUri] —— ECMAScript 的 `encodeURI`。
///    原项目：书源 JS 里**裸写** `encodeURI(x)` 时走 Rhino 标准全局函数
///    （`RhinoScriptEngine.getRuntimeScope`：
///    `bindings.prototype = cx.initStandardObjects()`）。
///    与 `Uri.encodeComponent` 的差别：encodeURI 保留 `;,/?:@&=+$#` 等保留字符。
///
/// 2. [javaUrlEncode] —— `java.net.URLEncoder.encode(str, charset)`。
///    原项目：`JsExtensions.encodeURI(str[, enc])`（JsExtensions.kt:527/535）
///    与 `AnalyzeUrl.appendEncoded`（AnalyzeUrl.kt:341）。
///    与 `Uri.encodeComponent` 的差别：空格 -> '+'，且只保留 `-_.*`，
///    `~ ! ' ( )` 也要编码。
///
/// 3. [queryEncode] —— hutool `RFC3986.UNRESERVED.orNew(PercentCodec.of(...))`。
///    原项目：`AnalyzeUrl` 的 `queryEncoder`（AnalyzeUrl.kt:671）用于 query 串。
///    安全字符集很大（含 `!$%&()*+,/:;=?@[\]^`{|}`），空格 -> `%20`。
///
/// 4. [hutoolEncodeQuery] —— hutool `URLEncodeUtil.encodeQuery(str)`。
///    原项目：`String.encodeURI()`（StringExtensions.kt:142），用于 EPUB 资源路径。
///    安全字符集 = `RFC3986.QUERY`（与上面第 3 条的 `queryEncoder` **不是**同一套）。
///
/// 5. [hutoolDecodeForPath] —— hutool `URLDecoder.decodeForPath(str, charset)`。
///    原项目：webdav 的 `WebDav.kt:191/201`。与 `Uri.decodeComponent` 的差别：
///    遇到不合规的 `%`（如 `%zz`、结尾的 `%4`）**原样跳过**而不是抛异常。
///
/// 三者都输出**大写** `%XX`（hutool 走 `HexUtil.appendHex(sb, b, false)`，
/// 该布尔参数是 `toLowerCase`，传 false 即大写）。
library;

import 'dart:convert';

import 'package:legava/utils/app_charset.dart';

/// URL 编码
class UrlEncoder {
  /// ECMAScript `encodeURI` 语义
  ///
  /// 不编码的字符：A-Za-z0-9 与 `;,/?:@&=+$-_.!~*'()#`
  /// 其余字符按 UTF-8 编码后写成大写 `%XX`。
  static String jsEncodeUri(String str) {
    final out = StringBuffer();
    final pending = StringBuffer();
    for (final unit in str.codeUnits) {
      if (_jsEncodeUriSafe.contains(unit)) {
        _flushUtf8(out, pending);
        out.writeCharCode(unit);
      } else {
        pending.writeCharCode(unit);
      }
    }
    _flushUtf8(out, pending);
    return out.toString();
  }

  /// ECMAScript `decodeURI` 语义
  ///
  /// 与 `Uri.decodeComponent` 的差别：decodeURI **只**解 `encodeURI` 会编码的字符，
  /// 即 [jsEncodeUri] 保留的那些（uriReserved `;/?:@&=+$,`、uriUnescaped
  /// `-_.!~*'()`、字母数字、以及 `#`）**都不解**——`%3B` 保持 `%3B`，`%20` 解成空格。
  /// `Uri.decodeComponent` 对应的是 JS 的 `decodeURIComponent`（全部解）。
  ///
  /// 对应原项目里书源 JS **裸写** `decodeURI(x)` 走 Rhino 标准全局函数的行为：
  /// legava 用 `var decodeURI = function(){}` 覆盖引擎原生函数（与 encodeURI 同理），
  /// 所以必须自己实现 ECMAScript 语义。
  static String jsDecodeUri(String str) {
    final out = StringBuffer();
    final bytes = <int>[];
    var i = 0;
    while (i < str.length) {
      if (str.codeUnitAt(i) == 0x25 && i + 2 < str.length) {
        final value = int.tryParse(str.substring(i + 1, i + 3), radix: 16);
        if (value != null) {
          if (_jsEncodeUriSafe.contains(value)) {
            // encodeURI 不会编码它 -> decodeURI 也不解码，原样保留 %XX
            _writeDecodedUtf8(out, bytes);
            out.write(str.substring(i, i + 3));
            i += 3;
            continue;
          }
          bytes.add(value);
          i += 3;
          continue;
        }
      }
      _writeDecodedUtf8(out, bytes);
      out.writeCharCode(str.codeUnitAt(i));
      i++;
    }
    _writeDecodedUtf8(out, bytes);
    return out.toString();
  }

  /// `java.net.URLEncoder.encode(str, charset)` 语义
  ///
  /// 不编码的字符：A-Za-z0-9 与 `-_.*`；空格 -> '+'；
  /// 其余字符按 [charset] 编码后写成大写 `%XX`。
  ///
  /// [charset] 走 [AppCharset.getByName]（与原项目 `Charset.forName` 对齐），
  /// 无法识别的编码名回退 UTF-8。
  static String javaUrlEncode(String str, [String charset = 'UTF-8']) {
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    final out = StringBuffer();
    final pending = StringBuffer();
    for (final unit in str.codeUnits) {
      if (_javaUrlSafe(unit)) {
        _flush(out, pending, encoding);
        out.writeCharCode(unit);
      } else if (unit == 0x20) {
        // 空格单独处理：application/x-www-form-urlencoded 用 '+' 表示空格
        _flush(out, pending, encoding);
        out.write('+');
      } else {
        pending.writeCharCode(unit);
      }
    }
    _flush(out, pending, encoding);
    return out.toString();
  }

  /// `java.net.URLDecoder.decode(str, charset)` 语义
  ///
  /// 与 `Uri.decodeComponent` 的差别：`+` 解码为空格。
  /// 连续的 `%XX` 作为一段按 [charset] 解码（与原实现一致）。
  static String javaUrlDecode(String str, [String charset = 'UTF-8']) {
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    final out = StringBuffer();
    final bytes = <int>[];
    var i = 0;
    while (i < str.length) {
      final unit = str.codeUnitAt(i);
      if (unit == 0x2B) {
        // '+'
        _flushBytes(out, bytes, encoding);
        out.write(' ');
        i++;
      } else if (unit == 0x25 && i + 2 < str.length) {
        // '%'：原实现要求 i+2 < length（不是 <=），这里保持一致
        final hex = str.substring(i + 1, i + 3);
        final value = int.tryParse(hex, radix: 16);
        if (value == null) {
          // 非法 %XX：原实现抛 IllegalArgumentException，这里退化为原样保留
          _flushBytes(out, bytes, encoding);
          out.writeCharCode(unit);
          i++;
        } else {
          bytes.add(value);
          i += 3;
        }
      } else {
        _flushBytes(out, bytes, encoding);
        out.writeCharCode(unit);
        i++;
      }
    }
    _flushBytes(out, bytes, encoding);
    return out.toString();
  }

  /// 原项目 `AnalyzeUrl.queryEncoder` 语义（hutool PercentCodec）
  ///
  /// 安全字符 = RFC3986 unreserved（A-Za-z0-9 `-` `.` `_` `~`）
  /// 并上 `!$%&()*+,/:;=?@[\]^`{|}`；其余字符按 [charset] 编码成大写 `%XX`
  /// （空格不在安全集内 -> `%20`，因为 `encodeSpaceAsPlus` 默认 false）。
  static String queryEncode(String str, [String charset = 'UTF-8']) {
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    final out = StringBuffer();
    final pending = StringBuffer();
    for (final unit in str.codeUnits) {
      if (_querySafe.contains(unit)) {
        _flush(out, pending, encoding);
        out.writeCharCode(unit);
      } else {
        pending.writeCharCode(unit);
      }
    }
    _flush(out, pending, encoding);
    return out.toString();
  }

  /// hutool `URLEncodeUtil.encodeQuery(str)` 语义（原项目 `String.encodeURI()`）
  ///
  /// 等价于 `RFC3986.QUERY.encode(str, UTF-8)`，安全字符 =
  /// unreserved（`A-Za-z0-9` + `-` `.` `_` `~`）∪ sub-delims（`!$&'()*+,;=`）
  /// ∪ `:@` ∪ `/?`。空格不在安全集里 -> `%20`。
  ///
  /// 注意它和 [queryEncode]（`AnalyzeUrl.queryEncoder` 用的
  /// `PercentCodec.of("!$%&()*+,/:;=?@[\\]^`{|}")`）**不是同一套**：
  /// 本函数保留 `'`，而 `queryEncode` 保留 `%[]^\`{|}`。
  static String hutoolEncodeQuery(String str) {
    final out = StringBuffer();
    final pending = StringBuffer();
    for (final unit in str.codeUnits) {
      if (_hutoolQuerySafe.contains(unit)) {
        _flushUtf8(out, pending);
        out.writeCharCode(unit);
      } else {
        pending.writeCharCode(unit);
      }
    }
    _flushUtf8(out, pending);
    return out.toString();
  }

  /// hutool `URLDecoder.decodeForPath(str, charset)` 语义
  ///
  /// 与 `Uri.decodeComponent` 的关键差别：遇到不合规的 `%`（后面不是两位 16 进制，
  /// 或已到串尾）时**原样输出 `%` 继续**，而 Dart 会抛
  /// `ArgumentError: Invalid percent encoding`。另外 `+` **不**解成空格
  /// （`decodeForPath` 的 `isPlusToSpace` 是 false）。
  static String hutoolDecodeForPath(String str, [String charset = 'UTF-8']) {
    final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
    final length = str.length;
    if (length == 0) return '';

    final result = StringBuffer();
    var begin = 0;
    for (var i = 0; i < length; i++) {
      final c = str.codeUnitAt(i);
      // 对应 URLDecoder.java:91-93：'%' 和 16 进制字符都属于"待处理段"
      if (c == 0x25 || _isHexChar(c)) continue;

      if (i > begin) {
        result.write(_hutoolDecodeSub(str, begin, i, encoding));
      }
      // isPlusToSpace == false，'+' 原样保留
      result.writeCharCode(c);
      begin = i + 1;
    }
    if (begin < length) {
      result.write(_hutoolDecodeSub(str, begin, length, encoding));
    }
    return result.toString();
  }

  /// 对应 `URLDecoder.decodeSub`：子串先按 ISO-8859-1 取字节，解码 %XX 后
  /// 再按目标字符集解释
  static String _hutoolDecodeSub(
    String str,
    int begin,
    int end,
    Encoding encoding,
  ) {
    final bytes = latin1.encode(str.substring(begin, end));
    return _decodeBytes(_hutoolDecodeBytes(bytes), encoding);
  }

  /// 对应 `URLDecoder.decode(byte[], boolean)`（isPlusToSpace = false）
  static List<int> _hutoolDecodeBytes(List<int> bytes) {
    final buffer = <int>[];
    for (var i = 0; i < bytes.length; i++) {
      final b = bytes[i];
      if (b == 0x2B /* + */) {
        buffer.add(b); // isPlusToSpace ? ' ' : b
      } else if (b == 0x25 /* % */) {
        if (i + 1 < bytes.length) {
          final u = _digit16(bytes[i + 1]);
          if (u >= 0 && i + 2 < bytes.length) {
            final l = _digit16(bytes[i + 2]);
            if (l >= 0) {
              buffer.add((u << 4) + l);
              i += 2;
              continue;
            }
          }
        }
        // 跳过不符合规范的%形式
        buffer.add(b);
      } else {
        buffer.add(b);
      }
    }
    return buffer;
  }

  /// 按 [encoding] 解字节；非法序列按 Java `new String(bytes, charset)` 的
  /// REPLACE 语义兜住（Dart 的默认解码器会抛异常）
  ///
  /// **已知偏差**：不合规 UTF-8 的替换**粒度**与 JDK 不同。JDK 是按序列替换
  /// （结构完整的非法序列 `ED A0 BD` 出一个 U+FFFD），Dart 的
  /// `allowMalformed` 是逐字节替换（三个 U+FFFD）。
  /// 只在输入里出现不合规的 `%XX` 时才可能触发（WebDAV 服务端把 GBK 字节直接
  /// 百分号编码这类情况），此时两种实现得到的都是替换字符、文件查找一样失败，
  /// 因此没有去复刻 JDK `sun.nio.cs.UTF_8` 那套 `isMalformedN` 判定表
  /// （试过一版"按序列替换"的猜测，对拍差异从 52 组涨到 256 组，遂回退）。
  static String _decodeBytes(List<int> bytes, Encoding encoding) {
    try {
      return encoding.decode(bytes);
    } catch (_) {
      if (encoding == utf8) return utf8.decode(bytes, allowMalformed: true);
      return latin1.decode(bytes);
    }
  }

  /// 对应 `CharUtil.isHexChar`
  static bool _isHexChar(int c) =>
      (c >= 0x30 && c <= 0x39) ||
      (c >= 0x41 && c <= 0x46) ||
      (c >= 0x61 && c <= 0x66);

  /// 对应 `CharUtil.digit16`（非 16 进制返回 -1）
  static int _digit16(int c) {
    if (c >= 0x30 && c <= 0x39) return c - 0x30;
    if (c >= 0x41 && c <= 0x46) return c - 0x41 + 10;
    if (c >= 0x61 && c <= 0x66) return c - 0x61 + 10;
    return -1;
  }

  /// 把 [pending] 中积攒的待编码片段按 UTF-8 写成 `%XX`
  static void _flushUtf8(StringBuffer out, StringBuffer pending) {
    if (pending.isEmpty) return;
    for (final byte in utf8.encode(pending.toString())) {
      _writeHex(out, byte);
    }
    pending.clear();
  }

  /// 把 [pending] 中积攒的待编码片段按 [encoding] 写成 `%XX`
  ///
  /// 按「整段」编码而不是逐 char：hutool `PercentCodec` 是逐 char 写
  /// `OutputStreamWriter`，但 `StreamEncoder` 会把不成对的代理项暂存到
  /// `leftoverChar`，下一个 char 到达时再拼上，所以对合法的 UTF-16 序列
  /// 逐 char 与整段编码结果**相同**（实测 JDK：emoji -> %F0%9F%98%80）。
  ///
  /// 真正的差异在**不可映射字符**：Java 的 `CharsetEncoder` 默认
  /// `CodingErrorAction.REPLACE`，无法映射的字符被替换成 `?`（0x3F）。
  /// 原项目两条链路都走 JDK 编码器，都产出 `0x3F`：
  ///   - hutool `PercentCodec.encode`（query 串）
  ///   - `java.net.URLEncoder.encode`（表单字段）
  ///
  /// Dart 侧 `charset` 包不走 REPLACE：GBK 把不可映射字符编成 GBK 替换符
  /// `0xA7 0xF6`，代理对还踩到包内 bug 只写出低字节 `0xF6`。
  /// 所以这里显式补上「不可映射 -> 0x3F」这一层，否则 GBK / Shift_JIS
  /// 书源在关键词里出现 emoji、CJK 扩展 B 等字符时会发出错误字节。
  static void _flush(StringBuffer out, StringBuffer pending, Encoding encoding) {
    if (pending.isEmpty) return;
    final text = pending.toString();
    pending.clear();

    final bytes = encoding.encode(text);
    if (_roundTrips(encoding, text, bytes)) {
      // 快路径：所有字符都可映射（绝大多数情况），一次编码即可
      for (final byte in bytes) {
        _writeHex(out, byte);
      }
      return;
    }

    // 慢路径：整段里至少有一个字符不可映射，逐字符判断后按 JDK 语义替换
    final units = text.codeUnits;
    var i = 0;
    while (i < units.length) {
      final unit = units[i];
      String ch;
      if (_isLeadSurrogate(unit) &&
          i + 1 < units.length &&
          _isTailSurrogate(units[i + 1])) {
        ch = String.fromCharCodes([unit, units[i + 1]]);
        i += 2;
      } else {
        ch = String.fromCharCode(unit);
        i += 1;
      }
      if (_isMappable(encoding, ch)) {
        for (final byte in encoding.encode(ch)) {
          _writeHex(out, byte);
        }
      } else {
        // Java CharsetEncoder 的默认 replacement
        _writeHex(out, 0x3F);
      }
    }
  }

  /// [text] 能否被 [encoding] 无损往返（往返成立即所有字符都可映射）
  static bool _roundTrips(Encoding encoding, String text, List<int> bytes) {
    try {
      return encoding.decode(bytes) == text;
    } catch (_) {
      return false;
    }
  }

  /// [ch] 在 [encoding] 中是否有映射
  static bool _isMappable(Encoding encoding, String ch) {
    List<int> bytes;
    try {
      bytes = encoding.encode(ch);
    } catch (_) {
      return false;
    }
    return _roundTrips(encoding, ch, bytes);
  }

  static bool _isLeadSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

  static bool _isTailSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;

  /// 把 [bytes] 按 UTF-8 解出并写入 [out]
  ///
  /// 非法的 UTF-8 序列用 `allowMalformed` 兜住：ECMAScript 的 decodeURI 对此抛
  /// URIError，原项目没有对应的 try/catch，这里退化为替换字符而不是让书源 JS 崩掉。
  static void _writeDecodedUtf8(StringBuffer out, List<int> bytes) {
    if (bytes.isEmpty) return;
    out.write(utf8.decode(bytes, allowMalformed: true));
    bytes.clear();
  }

  static void _flushBytes(StringBuffer out, List<int> bytes, Encoding encoding) {
    if (bytes.isEmpty) return;
    out.write(encoding.decode(bytes));
    bytes.clear();
  }

  static void _writeHex(StringBuffer out, int byte) {
    out.write('%');
    out.write(byte.toRadixString(16).padLeft(2, '0').toUpperCase());
  }

  /// `java.net.URLEncoder` 的不编码字符集：A-Za-z0-9 与 `-` `_` `.` `*`
  static bool _javaUrlSafe(int unit) =>
      (unit >= 0x30 && unit <= 0x39) || // 0-9
      (unit >= 0x41 && unit <= 0x5A) || // A-Z
      (unit >= 0x61 && unit <= 0x7A) || // a-z
      unit == 0x2D || // -
      unit == 0x5F || // _
      unit == 0x2E || // .
      unit == 0x2A; // *

  /// ECMAScript `encodeURI` 的不编码字符集
  /// uriReserved：`;/?:@&=+$,`   uriUnescaped：`-_.!~*'()` 与字母数字
  /// 另加 `#`（encodeURI 不编码 #，encodeURIComponent 才编码）
  static final Set<int> _jsEncodeUriSafe = () {
    const chars = r"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789;,/?:@&=+$-_.!~*'()#";
    return chars.codeUnits.toSet();
  }();

  /// hutool `RFC3986.QUERY` 的安全字符集（unreserved ∪ sub-delims ∪ `:@` ∪ `/?`）
  static final Set<int> _hutoolQuerySafe = () {
    const chars = r"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
        r"0123456789-._~!$&'()*+,;=:@/?";
    return chars.codeUnits.toSet();
  }();

  /// hutool `queryEncoder` 的安全字符集
  static final Set<int> _querySafe = () {
    const unreserved =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    const extra = r'!$%&()*+,/:;=?@[\]^`{|}';
    return <int>{...unreserved.codeUnits, ...extra.codeUnits};
  }();
}
