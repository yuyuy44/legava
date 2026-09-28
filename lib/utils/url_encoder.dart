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
/// 三者都输出**大写** `%XX`（hutool 走 `HexUtil.appendHex(sb, b, false)`，
/// 该布尔参数是 `toLowerCase`，传 false 即大写）。
library;

import 'dart:convert';

import 'package:charset/charset.dart';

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
  /// [charset] 走 `Charset.getByName`（与原项目 `Charset.forName` 对齐），
  /// 无法识别的编码名回退 UTF-8。
  static String javaUrlEncode(String str, [String charset = 'UTF-8']) {
    final encoding = Charset.getByName(charset, utf8) ?? utf8;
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
    final encoding = Charset.getByName(charset, utf8) ?? utf8;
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
    final encoding = Charset.getByName(charset, utf8) ?? utf8;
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
  /// 按「整段」而不是按单个 char 编码：对 BMP 字符与原实现（逐 char 写
  /// OutputStreamWriter）结果一致，对代理对（emoji）结果更正确。
  static void _flush(StringBuffer out, StringBuffer pending, Encoding encoding) {
    if (pending.isEmpty) return;
    for (final byte in encoding.encode(pending.toString())) {
      _writeHex(out, byte);
    }
    pending.clear();
  }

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

  /// hutool `queryEncoder` 的安全字符集
  static final Set<int> _querySafe = () {
    const unreserved =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    const extra = r'!$%&()*+,/:;=?@[\]^`{|}';
    return <int>{...unreserved.codeUnits, ...extra.codeUnits};
  }();
}
