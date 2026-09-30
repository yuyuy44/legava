/// java.net.URL 解析与序列化行为的 Dart 移植
///
/// 只移植「解析 + toString」，不涉及任何网络连接。
///
/// 为什么要自己实现，而不直接用 dart:core 的 Uri：
/// java.net.URL 与 RFC 3986（也就是 Dart Uri.resolve 依据的标准）有系统性差异，
/// 这些差异用 Uri 无法表达：
///  1. **不做 remove_dot_segments**：`../` `./` 原样保留在结果里；
///     而且只在「相对路径」分支做部分清理，清理算法本身也与 RFC 3986 不同
///     （例如 `/../../a` 会保持不变、只删 `/./`）；
///  2. **不百分号编码**路径里的非 ASCII 与空格；
///  3. **保留主机原始大小写**（只小写协议名）；
///  4. query-only 相对引用（`?q=1`）的路径取「基准路径去掉最后一段」；
///  5. 协议名不在内置处理器表里时 **抛 MalformedURLException**，而不是宽容解析。
///
/// 逐行对齐依据（JDK 25 src.zip）：
///  - `java.base/java/net/URL.java`
///    - `URL(URL context, String spec, URLStreamHandler)` L664-772
///    - `isValidProtocol(String)` L877-891
///    - `lowerCaseProtocol(String)` L1432-1440
///  - `java.base/java/net/URLStreamHandler.java`
///    - `parseURL(URL, String, int, int)` L141-332
///    - `toExternalForm(URL)` L483-492
library;

/// 对齐 Java 的 java.net.MalformedURLException
class MalformedUrlException implements Exception {
  final String message;

  const MalformedUrlException(this.message);

  @override
  String toString() => 'MalformedUrlException: $message';
}

/// java.net.URL 的解析结果
///
/// 字段名与 java.net.URL 的字段一一对应，只保留序列化（toExternalForm）需要的部分。
class JavaUrl {
  final String protocol;
  final String? authority;
  final String? userInfo;
  final String? host;
  final int port;
  final String? path;
  final String? query;
  final String? ref;

  const JavaUrl._({
    required this.protocol,
    required this.authority,
    required this.userInfo,
    required this.host,
    required this.port,
    required this.path,
    required this.query,
    required this.ref,
  });

  /// 对应 `new URL(String spec)`，即 `URL(null, spec)`
  ///
  /// 解析失败抛 [MalformedUrlException]。
  static JavaUrl parse(String spec) => _resolve(null, spec);

  /// 对应 `new URL(URL context, String spec)`
  ///
  /// 解析失败抛 [MalformedUrlException]。
  static JavaUrl resolve(JavaUrl context, String spec) => _resolve(context, spec);

  /// 对应 `URLStreamHandler.toExternalForm(URL)`
  String toExternalForm() {
    final sb = StringBuffer(protocol);
    sb.write(':');
    final a = authority;
    if (a != null && a.isNotEmpty) {
      sb.write('//');
      sb.write(a);
    }
    final p = path;
    if (p != null) sb.write(p);
    final q = query;
    if (q != null) {
      sb.write('?');
      sb.write(q);
    }
    final r = ref;
    if (r != null) {
      sb.write('#');
      sb.write(r);
    }
    return sb.toString();
  }

  @override
  String toString() => toExternalForm();

  // ---------------------------------------------------------------------------
  // URL(URL context, String spec, URLStreamHandler handler)  L664-772
  // ---------------------------------------------------------------------------

  static JavaUrl _resolve(JavaUrl? context, String spec) {
    var limit = spec.length;
    while ((limit > 0) && (spec.codeUnitAt(limit - 1) <= _space)) {
      limit--; // 去掉尾部空白
    }
    var start = 0;
    while ((start < limit) && (spec.codeUnitAt(start) <= _space)) {
      start++; // 去掉前导空白
    }

    if (_regionMatchesIgnoreCase(spec, start, 'url:', 0, 4)) {
      start += 4;
    }

    var aRef = false;
    // 注意：这里用的是 spec.length 而不是 limit
    if (start < spec.length && spec.codeUnitAt(start) == _hash) {
      aRef = true;
    }

    String? newProtocol;
    for (var i = start; !aRef && (i < limit) && (spec.codeUnitAt(i) != _slash); i++) {
      if (spec.codeUnitAt(i) == _colon) {
        final s = _lowerCaseProtocol(spec.substring(start, i));
        if (_isValidProtocol(s)) {
          newProtocol = s;
          start = i + 1;
        }
        break;
      }
    }

    // 只有协议匹配时才用上 context
    var protocol = newProtocol;
    String? authority;
    String? userInfo;
    String? host;
    var port = -1;
    String? path;
    String? query;
    var isRelative = false;

    if (context != null &&
        (newProtocol == null ||
            _equalsIgnoreCase(newProtocol, context.protocol))) {
      // 若 context 是层次化 URL 且 spec 带了同协议名，按 RFC2396 5.2.3
      // 视为「spec 没有带协议」
      if (context.path != null && context.path!.startsWith('/')) {
        newProtocol = null;
      }
      if (newProtocol == null) {
        protocol = context.protocol;
        authority = context.authority;
        userInfo = context.userInfo;
        host = context.host;
        port = context.port;
        path = context.path;
        isRelative = true;
      }
    }

    if (protocol == null) {
      throw MalformedUrlException('no protocol: $spec');
    }
    if (!_knownProtocols.contains(protocol)) {
      throw MalformedUrlException('unknown protocol: $protocol');
    }

    String? ref;
    final hashIndex = spec.indexOf('#', start);
    if (hashIndex >= 0) {
      ref = spec.substring(hashIndex + 1, limit);
      limit = hashIndex;
    }

    // RFC2396 5.2.2 隐含的 query / fragment 继承
    if (isRelative && start == limit) {
      query = context!.query;
      ref ??= context.ref;
    }

    return _parseURL(
      protocol: protocol,
      host: host,
      port: port,
      authority: authority,
      userInfo: userInfo,
      path: path,
      query: query,
      ref: ref,
      spec: spec,
      start: start,
      limit: limit,
    );
  }

  // ---------------------------------------------------------------------------
  // URLStreamHandler.parseURL(URL, String, int, int)  L141-332
  // ---------------------------------------------------------------------------

  static JavaUrl _parseURL({
    required String protocol,
    required String? host,
    required int port,
    required String? authority,
    required String? userInfo,
    required String? path,
    required String? query,
    required String? ref,
    required String spec,
    required int start,
    required int limit,
  }) {
    var sHost = host;
    var sPort = port;
    var sAuthority = authority;
    var sUserInfo = userInfo;
    var sPath = path;
    var sQuery = query;

    var isRelPath = false;
    var queryOnly = false;
    var sStart = start;
    var sLimit = limit;
    var sSpec = spec;

    // 去掉 query 部分
    if (sStart < sLimit) {
      final queryStart = sSpec.indexOf('?');
      queryOnly = queryStart == sStart;
      if ((queryStart != -1) && (queryStart < sLimit)) {
        sQuery = sSpec.substring(queryStart + 1, sLimit);
        sLimit = queryStart;
        sSpec = sSpec.substring(0, queryStart);
      }
    }

    // 解析 authority 部分
    final isUNCName = (sStart <= sLimit - 4) &&
        (sSpec.codeUnitAt(sStart) == _slash) &&
        (sSpec.codeUnitAt(sStart + 1) == _slash) &&
        (sSpec.codeUnitAt(sStart + 2) == _slash) &&
        (sSpec.codeUnitAt(sStart + 3) == _slash);
    if (!isUNCName &&
        (sStart <= sLimit - 2) &&
        (sSpec.codeUnitAt(sStart) == _slash) &&
        (sSpec.codeUnitAt(sStart + 1) == _slash)) {
      sStart += 2;
      var i = sSpec.indexOf('/', sStart);
      if (i < 0 || i > sLimit) {
        i = sSpec.indexOf('?', sStart);
        if (i < 0 || i > sLimit) {
          i = sLimit;
        }
      }

      sHost = sAuthority = sSpec.substring(sStart, i);

      var ind = sAuthority.indexOf('@');
      if (ind != -1) {
        if (ind != sAuthority.lastIndexOf('@')) {
          // 超过一个 '@'，不是 server-based
          sUserInfo = null;
          sHost = null;
        } else {
          sUserInfo = sAuthority.substring(0, ind);
          sHost = sAuthority.substring(ind + 1);
        }
      } else {
        sUserInfo = null;
      }
      if (sHost != null) {
        // [..] 表示 IPv6 字面量地址（RFC2732）
        if (sHost.isNotEmpty && sHost.codeUnitAt(0) == _lbracket) {
          final close = sHost.indexOf(']');
          if (close > 2) {
            final nhost = sHost;
            sHost = nhost.substring(0, close + 1);
            // 原实现在这里校验 IPv6 字面量，移植版省略校验（只影响非法输入）
            sPort = -1;
            if (nhost.length > close + 1) {
              if (nhost.codeUnitAt(close + 1) == _colon) {
                var idx = close + 1;
                // port 可以为空（RFC2396）
                if (nhost.length > (idx + 1)) {
                  sPort = _parseIntOrThrow(nhost.substring(idx + 1));
                }
              } else {
                throw const MalformedUrlException('Invalid authority field');
              }
            }
          } else {
            throw const MalformedUrlException('Invalid authority field');
          }
        } else {
          ind = sHost.indexOf(':');
          sPort = -1;
          if (ind >= 0) {
            // port 可以为空（RFC2396）
            if (sHost.length > (ind + 1)) {
              sPort = _parseIntOrThrow(sHost.substring(ind + 1));
            }
            sHost = sHost.substring(0, ind);
          }
        }
      } else {
        sHost = '';
      }
      if (sPort < -1) {
        throw MalformedUrlException('Invalid port number :$sPort');
      }
      sStart = i;
      // authority 一旦有定义，path 只由 spec 决定（RFC 2396 5.2.4）
      if (sAuthority.isNotEmpty) {
        sPath = '';
      }
    }

    sHost ??= '';

    // 解析文件路径
    if (sStart < sLimit) {
      final specStr = sSpec.substring(sStart, sLimit);
      if (sSpec.codeUnitAt(sStart) == _slash) {
        sPath = specStr;
      } else if (sPath != null && sPath.isNotEmpty) {
        isRelPath = true;
        final ind = sPath.lastIndexOf('/');
        if (ind == -1 && sAuthority != null) {
          sPath = '/$specStr';
        } else {
          sPath = '${sPath.substring(0, ind + 1)}$specStr';
        }
      } else {
        sPath = (sAuthority != null) ? '/$specStr' : specStr;
      }
    } else if (queryOnly && sPath != null) {
      final ind = sPath.lastIndexOf('/');
      if (ind < 0) {
        sPath = '/';
      } else {
        sPath = sPath.substring(0, ind + 1);
      }
    }
    // 对应 parseURL 末尾的 if (path == null) path = "";
    var resultPath = sPath ?? '';

    if (isRelPath) {
      // 用一个非空局部量做清理——Dart 在被循环赋值的变量上不做空安全提升
      var p = resultPath;

      // 去掉嵌入的 /./
      var i = p.indexOf('/./');
      while (i >= 0) {
        p = '${p.substring(0, i)}${p.substring(i + 2)}';
        i = p.indexOf('/./');
      }
      // 尽量去掉嵌入的 /../
      i = 0;
      while ((i = p.indexOf('/../', i)) >= 0) {
        /*
         * "/../" 会抵消前一段和它自己，除非那一段本身是 "/../"
         * 即 "/a/b/../c" 变成 "/a/c"，但 "/../../a" 保持不变
         */
        final last = _lastIndexOf(p, '/', i - 1);
        if (i > 0 && last >= 0 && (p.indexOf('/../', last) != 0)) {
          p = '${p.substring(0, last)}${p.substring(i + 3)}';
          i = 0;
        } else {
          i = i + 3;
        }
      }
      // 尽量去掉结尾的 ..
      while (p.endsWith('/..')) {
        i = p.indexOf('/..');
        final last = _lastIndexOf(p, '/', i - 1);
        if (last >= 0) {
          p = p.substring(0, last + 1);
        } else {
          break;
        }
      }
      // 去掉开头的 .
      if (p.startsWith('./') && p.length > 2) {
        p = p.substring(2);
      }
      // 去掉结尾的 .
      if (p.endsWith('/.')) {
        p = p.substring(0, p.length - 1);
      }
      resultPath = p;
    }

    // 对应 setURL(...)：只写入序列化需要的字段
    return JavaUrl._(
      protocol: protocol,
      host: sHost,
      port: sPort,
      authority: sAuthority,
      userInfo: sUserInfo,
      path: resultPath,
      query: sQuery,
      ref: ref,
    );
  }

  // ---------------------------------------------------------------------------
  // 辅助：与 JDK 同名私有方法一一对应
  // ---------------------------------------------------------------------------

  /// 内置协议处理器。
  ///
  /// JDK 25 实测（`new URL("<协议>://a/b")` 不抛异常者）：
  /// http / https / ftp / file / jrt / mailto。
  /// data、javascript、tel、magnet、thunder、ed2k 等一律 unknown protocol。
  ///
  /// Android libcore 没有 jrt，这里一并省略——它不会出现在书源 URL 里。
  /// 这个集合只影响「spec 自带协议名且不是 http/https」的分支：
  /// unknown 时 JDK 抛异常，调用方回退为原始字符串。
  static const _knownProtocols = <String>{
    'http',
    'https',
    'ftp',
    'file',
    'mailto',
  };

  /// 对应 URL.java L877-891 isValidProtocol(String)
  ///
  /// JDK 用的是 Unicode 的 Character.isLetter/isLetterOrDigit；
  /// Dart 的 RegExp 不支持 Unicode 属性转义，这里按 ASCII 判断——
  /// 协议名实际只会是 ASCII，行为一致。
  static bool _isValidProtocol(String protocol) {
    final len = protocol.length;
    if (len < 1) return false;
    final c = protocol.codeUnitAt(0);
    if (!_isAsciiLetter(c)) return false;
    for (var i = 1; i < len; i++) {
      final ch = protocol.codeUnitAt(i);
      if (!_isAsciiLetterOrDigit(ch) && ch != _dot && ch != _plus && ch != _minus) {
        return false;
      }
    }
    return true;
  }

  /// 对应 URL.java L1432-1440 lowerCaseProtocol(String)
  static String _lowerCaseProtocol(String protocol) {
    // jrt / file / jar 本身已是小写，走哪个分支结果相同
    return protocol.toLowerCase();
  }

  static int _parseIntOrThrow(String s) {
    final v = int.tryParse(s);
    if (v == null) {
      throw MalformedUrlException('Invalid port number :$s');
    }
    return v;
  }

  /// 对齐 String.regionMatches(ignoreCase, toffset, other, ooffset, len)
  static bool _regionMatchesIgnoreCase(
      String s, int toffset, String other, int ooffset, int len) {
    if (toffset < 0 || ooffset < 0) return false;
    if (toffset + len > s.length) return false;
    if (ooffset + len > other.length) return false;
    for (var i = 0; i < len; i++) {
      final a = s.codeUnitAt(toffset + i);
      final b = other.codeUnitAt(ooffset + i);
      if (a == b) continue;
      final la = _toLowerAscii(a);
      final lb = _toLowerAscii(b);
      if (la != lb) return false;
    }
    return true;
  }

  static bool _equalsIgnoreCase(String a, String b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final ca = a.codeUnitAt(i);
      final cb = b.codeUnitAt(i);
      if (ca == cb) continue;
      if (_toLowerAscii(ca) != _toLowerAscii(cb)) return false;
    }
    return true;
  }

  /// String.lastIndexOf，from 为负时返回 -1（对齐 Java 的行为）
  static int _lastIndexOf(String s, String pattern, int from) {
    if (from < 0) return -1;
    return s.lastIndexOf(pattern, from);
  }

  static int _toLowerAscii(int c) => (c >= 0x41 && c <= 0x5A) ? c + 32 : c;

  static bool _isAsciiLetter(int c) =>
      (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);

  static bool _isAsciiLetterOrDigit(int c) =>
      _isAsciiLetter(c) || (c >= 0x30 && c <= 0x39);

  static const int _space = 0x20;
  static const int _hash = 0x23;
  static const int _slash = 0x2F;
  static const int _colon = 0x3A;
  static const int _lbracket = 0x5B;
  static const int _dot = 0x2E;
  static const int _plus = 0x2B;
  static const int _minus = 0x2D;
}
