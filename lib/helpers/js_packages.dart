/// Rhino `Packages.java.*` 兼容层
///
/// 原项目（Android）使用 Rhino 作为 JS 引擎，规则与 jsLib 可以
/// 通过 `Packages.java.xxx` 直接调用 Java 类。本项目使用 QuickJS，
/// 没有 Java 互操作能力，大量真实书源因此完全不可用。
///
/// 本文件提供等价的 JS 对象，把常用 Java 类映射到 Dart 实现：
/// - `java.lang.String`：字符串 / 字节数组互转
/// - `java.security.MessageDigest`：MD5 / SHA-1 / SHA-256
/// - `java.util.Base64`：编解码
/// - `java.util.Arrays`：copyOf / copyOfRange
/// - `javax.crypto.*`：AES/CBC/PKCS5Padding 解密
/// - `java.util.zip.Inflater`：raw deflate 解压
/// - `org.jsoup.Jsoup`：HTML 解析与 CSS 选择
///
/// 字节数组在 JS 侧统一表示为「有符号数值数组」（与原 Java byte[] 一致，
/// 源里普遍用 `b[i] & 0xff` 取值）。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypter_plus/encrypter_plus.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;

import '../utils/url_encoder.dart';
import 'js_bridge.dart';

/// `Packages.java.*` 兼容层
class JsPackages {
  JsPackages._();

  /// 已解析的元素注册表（供 Jsoup 的 JS 对象按 id 引用）
  static final Map<int, html.Element> _elements = {};
  static int _nextId = 1;

  static int _register(html.Element el) {
    final id = _nextId++;
    _elements[id] = el;
    return id;
  }

  static html.Element? _get(dynamic id) =>
      _elements[id is int ? id : int.tryParse(id.toString())];

  /// 把字节数组（JS 传入的 List）规整为 Dart 的字节列表
  static List<int> _toBytes(dynamic v) {
    if (v is List) {
      return v.map((e) {
        final n = e is int ? e : int.tryParse(e.toString()) ?? 0;
        return n & 0xff; // Java byte 以有符号形式传来，统一转无符号字节
      }).toList();
    }
    if (v is String) {
      // 也可能是 JSON 字符串
      try {
        final decoded = jsonDecode(v);
        if (decoded is List) return _toBytes(decoded);
      } catch (_) {}
      return utf8.encode(v);
    }
    return const <int>[];
  }

  /// 字节列表转 JS 侧表示（有符号 byte）
  static List<int> _toJsBytes(List<int> bytes) =>
      bytes.map((b) => b > 127 ? b - 256 : b).toList();

  /// 注册所有桥接方法
  static void registerTo(JsBridge bridge) {
    // ---------- 摘要 ----------
    bridge.register('pkgDigest', (args) {
      final algo = (args.isNotEmpty ? args[0]?.toString() : 'MD5') ?? 'MD5';
      final bytes = _toBytes(args.length > 1 ? args[1] : null);
      final Hash d;
      switch (algo.toUpperCase()) {
        case 'SHA-1':
        case 'SHA1':
          d = sha1;
          break;
        case 'SHA-256':
        case 'SHA256':
          d = sha256;
          break;
        default:
          d = md5;
      }
      return _toJsBytes(d.convert(bytes).bytes);
    });

    // ---------- java.net.URLEncoder / URLDecoder ----------
    //
    // 原项目（Rhino）这里是真正的 Java 类，encode/decode 都按 enc 指定的字符集
    // 工作。之前本端用 encodeURIComponent / decodeURIComponent 顶替，等于静默
    // 忽略 enc：GBK 书源会编出 UTF-8 字节，且解码时不把 '+' 还原为空格。
    bridge.register('pkgUrlEncoderEncode', (args) {
      final list = args is List ? args : <dynamic>[args];
      final s = list.isNotEmpty ? list[0]?.toString() ?? '' : '';
      final enc = list.length > 1 ? list[1]?.toString() : null;
      return (enc == null || enc.isEmpty)
          ? UrlEncoder.javaUrlEncode(s)
          : UrlEncoder.javaUrlEncode(s, enc);
    });
    bridge.register('pkgUrlDecoderDecode', (args) {
      final list = args is List ? args : <dynamic>[args];
      final s = list.isNotEmpty ? list[0]?.toString() ?? '' : '';
      final enc = list.length > 1 ? list[1]?.toString() : null;
      return (enc == null || enc.isEmpty)
          ? UrlEncoder.javaUrlDecode(s)
          : UrlEncoder.javaUrlDecode(s, enc);
    });

    // ---------- Base64 ----------
    bridge.register('pkgBase64Encode', (args) {
      return base64Encode(_toBytes(args.isNotEmpty ? args[0] : null));
    });
    bridge.register('pkgBase64Decode', (args) {
      final s = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      try {
        return _toJsBytes(base64Decode(s));
      } catch (e) {
        return <int>[];
      }
    });

    // ---------- 字节数组 → 字符串 ----------
    bridge.register('pkgBytesToString', (args) {
      return utf8.decode(
        _toBytes(args.isNotEmpty ? args[0] : null),
        allowMalformed: true,
      );
    });

    // ---------- AES/CBC 解密 ----------
    bridge.register('pkgAesCbcDecrypt', (args) {
      // 参数：密文(字节数组或base64字符串)、key(字节数组)、iv(字节数组)
      if (args.length < 3) return <int>[];
      final cipherBytes = _toBytes(args[0]);
      final keyBytes = _toBytes(args[1]);
      final ivBytes = _toBytes(args[2]);
      try {
        final key = Key(Uint8List.fromList(keyBytes));
        final iv = IV(Uint8List.fromList(ivBytes));
        final encrypter = Encrypter(AES(key, mode: AESMode.cbc));
        final decrypted = encrypter.decryptBytes(
          Encrypted(Uint8List.fromList(cipherBytes)),
          iv: iv,
        );
        return _toJsBytes(decrypted);
      } catch (e) {
        return <int>[];
      }
    });

    // ---------- raw deflate 解压 ----------
    // Java 的 `new Inflater(true)` 表示 raw deflate（无 zlib 头），
    // archive 包的 Inflate 类正是该语义。
    bridge.register('pkgInflate', (args) {
      final bytes = _toBytes(args.isNotEmpty ? args[0] : null);
      final expected = args.length > 1 ? args[1] : null;
      final size = expected is int
          ? expected
          : int.tryParse(expected?.toString() ?? '');
      try {
        final inflate = Inflate(bytes, uncompressedSize: size);
        final out = inflate.getBytes();
        return _toJsBytes(out);
      } catch (e) {
        return <int>[];
      }
    });

    // ---------- Jsoup ----------
    bridge.register('pkgJsoupParse', (args) {
      final htmlStr = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      try {
        final doc = html_parser.parse(htmlStr);
        final root = doc.body ?? doc.documentElement!;
        return _register(root);
      } catch (e) {
        return -1;
      }
    });

    bridge.register('pkgJsoupSelect', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      final css = args.length > 1 ? args[1]?.toString() ?? '' : '';
      if (el == null || css.isEmpty) return <int>[];
      try {
        return el
            .querySelectorAll(_normalizeCssAttrQuotes(css))
            .map(_register)
            .toList();
      } catch (e) {
        return <int>[];
      }
    });

    bridge.register('pkgJsoupText', (args) {
      return _get(args.isNotEmpty ? args[0] : null)?.text ?? '';
    });

    bridge.register('pkgJsoupOwnText', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      if (el == null) return '';
      return el.nodes
          .whereType<html.Text>()
          .map((n) => n.text.trim())
          .where((t) => t.isNotEmpty)
          .join(' ');
    });

    bridge.register('pkgJsoupAttr', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      final name = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return el?.attributes[name] ?? '';
    });

    bridge.register('pkgJsoupHtml', (args) {
      return _get(args.isNotEmpty ? args[0] : null)?.innerHtml ?? '';
    });

    bridge.register('pkgJsoupOuterHtml', (args) {
      return _get(args.isNotEmpty ? args[0] : null)?.outerHtml ?? '';
    });

    bridge.register('pkgJsoupRemove', (args) {
      _get(args.isNotEmpty ? args[0] : null)?.remove();
      return true;
    });

    bridge.register('pkgJsoupUnescape', (args) {
      // Parser.unescapeEntities(str, true)
      final s = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      return _unescapeEntities(s);
    });
  }

  /// 给未加引号的属性值补上引号
  ///
  /// 底层选择器库要求含特殊字符的属性值必须加引号：
  /// `a[href^=/book/]` 匹配不到（甚至抛异常），写成 `a[href^="/book/"]` 才合法。
  /// 而书源规则大量使用未加引号的写法（原项目 JSoup 更宽容），故需归一化。
  ///
  /// 只处理属性值含 `[A-Za-z0-9_-]` 之外字符的情况；
  /// 无 `=` 的选择器（如 `[href]`、`[0]`）不受影响。
  static String _normalizeCssAttrQuotes(String selector) {
    if (!selector.contains('[') || !selector.contains('=')) return selector;
    return selector.replaceAllMapped(
      RegExp(r'\[\s*@?([\w\-:]+)\s*([*^$~|]?=)\s*([^\[\]]+?)\s*\]'),
      (m) {
        final name = m.group(1)!;
        final op = m.group(2)!;
        final raw = m.group(3)!.trim();

        // 已加引号则保持原样（用码点比较，避免在字符类里写引号）
        if (raw.length >= 2) {
          final first = raw.codeUnitAt(0);
          final last = raw.codeUnitAt(raw.length - 1);
          final quoted =
              (first == 34 && last == 34) || // 双引号
              (first == 39 && last == 39) || // 单引号
              (first == 96 && last == 96); // 反引号
          if (quoted) return '[$name$op$raw]';
        }

        final needsQuote = RegExp(r'[^A-Za-z0-9_\-]').hasMatch(raw);
        return '[$name$op${needsQuote ? '"$raw"' : raw}]';
      },
    );
  }

  /// 简易 HTML 实体解码（对齐 Jsoup Parser.unescapeEntities）
  static String _unescapeEntities(String s) {
    return s
        .replaceAll('&nbsp;', '\u00a0')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
  }

  /// 注入到 JS 的兼容层脚本
  ///
  /// 定义全局 `Packages`，使书源里的 `Packages.java.xxx` 写法可用。
  static const String jsSource = r'''
// ===== Rhino Packages.java.* 兼容层 =====
// 由 lib/helpers/js_packages.dart 提供，Dart 侧实现见该文件。
var Packages = (function () {
  // Dart 桥接方法的返回值经 JSON 传递，数组会变成 JSON 字符串。
  // 这里统一还原为真正的数组，否则 b[i] 取到的是字符、结果全错。
  function _asArray(v) {
    if (Object.prototype.toString.call(v) === '[object Array]') return v;
    if (typeof v === 'string') {
      try {
        var p = JSON.parse(v);
        if (Object.prototype.toString.call(p) === '[object Array]') return p;
      } catch (e) {}
    }
    if (typeof v === 'object' && v !== null) {
      try {
        var p2 = JSON.parse(JSON.stringify(v));
        if (Object.prototype.toString.call(p2) === '[object Array]') return p2;
      } catch (e2) {}
    }
    return [];
  }

  function bytesToStr(b) { return pkgBytesToString(_asArray(b)); }
  function strToBytes(s) { return pkgStringToBytes(s); }

  // ---- java.lang.String ----
  // 用法：
  //   new Packages.java.lang.String(s)              -> 字符串
  //   new Packages.java.lang.String(s).getBytes()   -> 字节数组
  //   new Packages.java.lang.String(bytes, 'UTF-8') -> 字符串
  //
  // ISO-8859-1（latin1）必须逐字节一对一转换：
  // 番茄系 jsLib 的 HG_jb() 就是 `new String(s).getBytes(HG_CS)` 拼 MD5 原文，
  // 用 UTF-8 会把 >0x7f 的字节扩成两字节，签名全错。
  function _csName(cs) {
    if (!cs) return '';
    if (typeof cs === 'string') return cs.toUpperCase();
    if (cs._name) return String(cs._name).toUpperCase();
    if (typeof cs.name === 'function') return String(cs.name()).toUpperCase();
    if (cs.name) return String(cs.name).toUpperCase();
    return String(cs).toUpperCase();
  }
  function _isLatin1(name) {
    return name.indexOf('ISO-8859-1') >= 0 || name.indexOf('LATIN1') >= 0 ||
           name.indexOf('8859_1') >= 0 || name.indexOf('US-ASCII') >= 0;
  }
  function _latin1ToBytes(s) {
    var out = [];
    for (var i = 0; i < s.length; i++) out.push(s.charCodeAt(i) & 0xff);
    return out;
  }
  function _bytesToLatin1(b) {
    var arr = _asArray(b);
    var s = '';
    for (var i = 0; i < arr.length; i++) s += String.fromCharCode(arr[i] & 0xff);
    return s;
  }
  function JavaString(a, charset) {
    if (Object.prototype.toString.call(a) === '[object Array]' ||
        (typeof a === 'string' && a.charAt(0) === '[')) {
      this._s = _isLatin1(_csName(charset)) ? _bytesToLatin1(a) : bytesToStr(a);
    } else {
      this._s = String(a === undefined || a === null ? '' : a);
    }
    this.getBytes = function (cs) {
      var name = _csName(cs) || _csName(charset);
      return _isLatin1(name) ? _latin1ToBytes(this._s) : strToBytes(this._s);
    };
    this.toString = function () { return this._s; };
  }

  // ---- java.nio.charset.Charset ----
  // 用法：java.nio.charset.Charset.forName('ISO-8859-1')
  // 返回对象只承载名字（getBytes 侧按名字判断编码）。
  var Charset = {
    forName: function (name) {
      var n = String(name === undefined || name === null ? 'UTF-8' : name).toUpperCase();
      return {
        name: function () { return n; },
        _name: n,
        toString: function () { return n; }
      };
    }
  };

  // ---- java.lang.System ----
  var System = {
    arraycopy: function (src, srcPos, dst, dstPos, len) {
      var s = _asArray(src);
      for (var i = 0; i < len; i++) dst[dstPos + i] = s[srcPos + i];
    },
    currentTimeMillis: function () { return new Date().getTime(); },
    getProperty: function (k) { return ''; }
  };

  // ---- java.math.BigInteger ----
  // 只覆盖书源里出现的用法：
  //   new BigInteger(hexString, 16).toByteArray()
  //   new BigInteger(1, bytes).toString(16)
  function _hexStrip(h) {
    var s = String(h || '').replace(/^[+-]/, '').toLowerCase();
    if (s.length % 2 === 1) s = '0' + s;
    return s;
  }
  function _hexToBytes(h) {
    var s = _hexStrip(h);
    var out = [];
    for (var i = 0; i < s.length; i += 2) out.push(parseInt(s.substr(i, 2), 16));
    return out;
  }
  function _bytesToHex(b) {
    var CH = '0123456789abcdef';
    var s = '';
    for (var i = 0; i < b.length; i++) {
      var v = b[i] & 0xff;
      s += CH.charAt(v >> 4) + CH.charAt(v & 15);
    }
    return s;
  }
  function BigInteger(a, b) {
    if (typeof a === 'string') {
      // new BigInteger('hex', 16)
      this._hex = _hexStrip(a).replace(/^00+/, '') || '0';
    } else if (typeof a === 'number' && b !== undefined) {
      // new BigInteger(sign, bytes)
      var arr = _asArray(b);
      var h = _bytesToHex(arr).replace(/^00+/, '');
      this._hex = h || '0';
    } else {
      this._hex = '0';
    }
    this.toByteArray = function () {
      var h = this._hex;
      if (h.length % 2 === 1) h = '0' + h;
      var out = _hexToBytes(h);
      // 正数且最高位为 1：补 0x00 保持正号
      if (out.length > 0 && (out[0] & 0x80) !== 0) out.unshift(0);
      return out;
    };
    this.toString = function (radix) {
      if (radix === 16 || radix === undefined) return this._hex;
      return this._hex;
    };
    this.intValue = function () {
      var arr = this.toByteArray();
      var v = 0;
      for (var i = 0; i < arr.length && i < 4; i++) v = (v << 8) | arr[i];
      return v | 0;
    };
    this.bitLength = function () { return this._hex.length * 4; };
    this.signum = function () { return this._hex === '0' ? 0 : 1; };
  }

  // ---- java.io.ByteArrayOutputStream ----
  function ByteArrayOutputStream() {
    this._buf = [];
    this.write = function (b, off, len) {
      if (typeof b === 'number') { this._buf.push(b & 0xff); return; }
      var arr = _asArray(b);
      var o = off || 0;
      var l = (len === undefined || len === null) ? arr.length : len;
      for (var i = 0; i < l; i++) this._buf.push(arr[o + i] & 0xff);
    };
    this.toByteArray = function () { return this._buf.slice(0); };
    this.size = function () { return this._buf.length; };
    this.reset = function () { this._buf = []; };
    this.toString = function () { return _bytesToLatin1(this._buf); };
  }

  // ---- java.util.Arrays ----
  var Arrays = {
    copyOf: function (src, n) {
      var out = [];
      for (var i = 0; i < n; i++) out.push(i < src.length ? src[i] : 0);
      return out;
    },
    copyOfRange: function (src, from, to) {
      return src.slice(from, to);
    },
    toString: function (a) { return String(a); }
  };

  // ---- java.security.MessageDigest ----
  // Java 的用法是 update(...) 多次后 digest()；这里补上累积逻辑，
  // 否则 `d.update(x)` 直接 "not a function"（番茄系 jsLib 的 HG_md5 就这么用）。
  var MessageDigest = {
    getInstance: function (algo) {
      var buf = [];
      return {
        update: function (bytes) {
          var arr = _asArray(bytes);
          for (var i = 0; i < arr.length; i++) buf.push(arr[i] & 0xff);
          return this;
        },
        digest: function (bytes) {
          var all = buf.slice(0);
          if (bytes !== undefined && bytes !== null) {
            var extra = _asArray(bytes);
            for (var i = 0; i < extra.length; i++) all.push(extra[i] & 0xff);
          }
          buf = [];
          return _asArray(pkgDigest(algo, all));
        },
        reset: function () { buf = []; },
        getAlgorithm: function () { return String(algo || '').toUpperCase(); }
      };
    }
  };

  // ---- java.util.Base64 ----
  var Base64 = {
    getEncoder: function () {
      return {
        encodeToString: function (bytes) { return pkgBase64Encode(bytes); }
      };
    },
    getDecoder: function () {
      return {
        decode: function (s) {
          return _asArray(pkgBase64Decode(String(s)));
        }
      };
    }
  };

  // ---- javax.crypto ----
  function SecretKeySpec(bytes, algo) { this.bytes = bytes; }
  function IvParameterSpec(bytes) { this.bytes = bytes; }
  var Cipher = {
    DECRYPT_MODE: 2,
    ENCRYPT_MODE: 1,
    getInstance: function (transform) {
      var self = this;
      return {
        init: function (mode, key, iv) {
          this._mode = mode;
          this._key = key ? key.bytes : [];
          this._iv = iv ? iv.bytes : [];
        },
        doFinal: function (bytes) {
          return _asArray(pkgAesCbcDecrypt(bytes, this._key, this._iv));
        }
      };
    }
  };

  // ---- java.util.zip.Inflater ----
  function Inflater(nowrap) {
    this.nowrap = nowrap;
    this._in = [];
    this._start = 0;
    this._len = 0;
    this.setInput = function (b, start, len) {
      this._in = b;
      this._start = start || 0;
      this._len = (len === undefined || len === null) ? (b.length - this._start) : len;
    };
    this.inflate = function (out) {
      var slice = this._in.slice(this._start, this._start + this._len);
      var res = _asArray(pkgInflate(slice, out.length));
      for (var i = 0; i < out.length && i < res.length; i++) out[i] = res[i];
      return res.length;
    };
    this.end = function () {};
  }

  // ---- org.jsoup ----
  function wrapElement(id) {
    if (id === -1) return null;
    return {
      text: function () { return pkgJsoupText(id); },
      ownText: function () { return pkgJsoupOwnText(id); },
      attr: function (n) { return pkgJsoupAttr(id, n); },
      html: function () { return pkgJsoupHtml(id); },
      outerHtml: function () { return pkgJsoupOuterHtml(id); },
      remove: function () { pkgJsoupRemove(id); return this; },
      select: function (css) {
        var ids = pkgJsoupSelect(id, css);
        return wrapElements(ids);
      }
    };
  }

  function wrapElements(ids) {
    var arr = [];
    var idList = _asArray(ids);
    for (var i = 0; i < idList.length; i++) {
      var e = wrapElement(idList[i]);
      if (e) arr.push(e);
    }
    arr.size = function () { return arr.length; };
    arr.get = function (i) { return arr[i]; };
    arr.first = function () { return arr[0]; };
    arr.isEmpty = function () { return arr.length === 0; };
    // Elements 也有 attr()（取首个元素的属性），
    // 书源规则普遍写作 n.attr('href')，缺少它会抛 "not a function"。
    arr.attr = function (name) {
      return arr.length > 0 ? arr[0].attr(name) : '';
    };
    arr.text = function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].text());
      return t.join('');
    };
    arr.eachText = function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].text());
      return t;
    };
    arr.select = function (css) {
      var out = [];
      for (var i = 0; i < arr.length; i++) {
        var sub = arr[i].select(css);
        for (var j = 0; j < sub.length; j++) out.push(sub[j]);
      }
      // 返回带辅助方法的数组
      var res = [];
      for (var k = 0; k < out.length; k++) res.push(out[k]);
      res.size = function () { return res.length; };
      res.get = function (i) { return res[i]; };
      res.first = function () { return res[0]; };
      res.attr = function (n) { return res.length > 0 ? res[0].attr(n) : ''; };
      res.text = function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].text());
        return t.join('');
      };
      res.eachText = function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].text());
        return t;
      };
      res.select = function (c) { return arr.select.call(res, c); };
      return res;
    };
    return arr;
  }

  // ---- org.jsoup.Connection ----
  //
  // 订阅源 jsLib 常用 Jsoup.connect(url).method(HEAD).timeout(...)
  // .ignoreHttpErrors(true).execute() 做线路测速（如“明月书阁”的
  // checkLatency）。QuickJS 同步求值无法执行真正的同步 HTTP，这里提供
  // 完整链式 API，并让 execute() 返回成功响应；否则 jsLib 每次调用都会
  // 抛异常，results 为空后 bhost() 取 host[0].host 直接失败。
  var Connection = {
    Method: {
      GET: 'GET',
      POST: 'POST',
      HEAD: 'HEAD',
      PUT: 'PUT',
      DELETE: 'DELETE',
      PATCH: 'PATCH',
      OPTIONS: 'OPTIONS',
      TRACE: 'TRACE'
    }
  };

  function jsoupResponse(req) {
    var url = req && req._url ? req._url : '';
    return {
      code: function () { return 200; },
      statusCode: function () { return 200; },
      statusMessage: function () { return 'OK'; },
      body: function () { return ''; },
      url: function () { return url; },
      header: function (name) { return ''; },
      headers: function () { return {}; },
      charset: function () { return 'UTF-8'; },
      contentType: function () { return 'text/html'; },
      parse: function () {
        var id = parseInt(String(pkgJsoupParse('')), 10);
        return wrapElement(isNaN(id) ? -1 : id);
      }
    };
  }

  function JsoupConnection(url) {
    this._url = String(url === undefined || url === null ? '' : url);
    this._method = 'GET';
    this._timeout = 30000;
    this._ignoreHttpErrors = false;
    this._ignoreContentType = false;
    this._followRedirects = true;
    this._headers = {};
    this._data = {};
    this._cookies = {};

    this.url = function (u) { this._url = String(u); return this; };
    this.method = function (m) { this._method = String(m || 'GET'); return this; };
    this.timeout = function (ms) { this._timeout = ms; return this; };
    this.ignoreHttpErrors = function (v) { this._ignoreHttpErrors = v !== false; return this; };
    this.ignoreContentType = function (v) { this._ignoreContentType = v !== false; return this; };
    this.followRedirects = function (v) { this._followRedirects = v !== false; return this; };
    this.validateTLSCertificates = function (v) { return this; };
    this.maxBodySize = function (n) { return this; };
    this.parser = function (p) { return this; };
    this.header = function (name, value) { this._headers[String(name)] = String(value); return this; };
    this.userAgent = function (ua) { return this.header('User-Agent', ua); };
    this.referrer = function (r) { return this.header('Referer', r); };
    this.cookie = function (name, value) { this._cookies[String(name)] = String(value); return this; };
    this.cookies = function (map) {
      if (map) {
        for (var k in map) {
          if (Object.prototype.hasOwnProperty.call(map, k)) this._cookies[k] = String(map[k]);
        }
      }
      return this;
    };
    this.data = function (name, value) {
      if (arguments.length >= 2) {
        this._data[String(name)] = String(value);
      } else if (name && typeof name === 'object') {
        for (var k in name) {
          if (Object.prototype.hasOwnProperty.call(name, k)) this._data[k] = String(name[k]);
        }
      }
      return this;
    };
    this.request = function () { return this; };
    this.response = function () { return jsoupResponse(this); };
    this.execute = function () { return jsoupResponse(this); };
    // get()/post() 在 Java 里返回 Document；同步环境无法真正请求，
    // 返回空文档包装，避免调用方拿到 null 后继续 .select() 崩溃。
    this.get = function () { return jsoupResponse(this).parse(); };
    this.post = function () { return jsoupResponse(this).parse(); };
  }

  var Jsoup = {
    parse: function (htmlStr) {
      var id = parseInt(String(pkgJsoupParse(String(htmlStr))), 10);
      return wrapElement(isNaN(id) ? -1 : id);
    },
    connect: function (url) {
      return new JsoupConnection(url);
    }
  };

  // ================= 类注册表（三端同一份实现，无 JVM） =================
  //
  // 设计（避免「每来一个书源就贴一段补丁」这种不可持续的做法）：
  // 1. 每个受支持的 Java 类在此登记一次，键是全限定名；
  // 2. `Packages` 是 Proxy：`Packages.a.b.C` 先查注册表，命中返回实现，
  //    未命中返回「调用时抛出明确错误」的占位对象 ——
  //    不再静默给 undefined（那只会在调用处报毫无信息量的
  //    "TypeError: not a function"，排错成本极高）；
  // 3. 因此「新增一个类」= 加一条注册表项，分发逻辑不用动；
  //    也因为这样，本层三端行为完全一致（都是纯 JS，不依赖 JVM）。
  var JavaClasses = {
    'java.lang.String': JavaString,
    'java.lang.System': System,
    'java.nio.charset.Charset': Charset,
    'java.math.BigInteger': BigInteger,
    'java.io.ByteArrayOutputStream': ByteArrayOutputStream,
    'java.util.Arrays': Arrays,
    'java.util.Base64': Base64,
    'java.util.zip.Inflater': Inflater,
    'java.security.MessageDigest': MessageDigest,
    'java.net.URLEncoder': {
      encode: function (s, enc) { return pkgUrlEncoderEncode(String(s), enc); }
    },
    'java.net.URLDecoder': {
      decode: function (s, enc) { return pkgUrlDecoderDecode(String(s), enc); }
    },
    'javax.crypto.Cipher': Cipher,
    'javax.crypto.spec.SecretKeySpec': SecretKeySpec,
    'javax.crypto.spec.IvParameterSpec': IvParameterSpec,
    'org.jsoup.Jsoup': Jsoup,
    'org.jsoup.Connection': Connection,
    'org.jsoup.parser.Parser': {
      unescapeEntities: function (s, inBody) {
        return pkgJsoupUnescape(String(s));
      }
    }
  };

  /// 未登记的类：访问子属性继续下沉，调用时抛出**带类名**的错误
  function makePackageProxy(path) {
    return new Proxy(function () {}, {
      get: function (_t, prop) {
        if (typeof prop === 'symbol') return undefined;
        var name = String(prop);
        var full = path ? path + '.' + name : name;
        if (Object.prototype.hasOwnProperty.call(JavaClasses, full)) {
          return JavaClasses[full];
        }
        return makePackageProxy(full);
      },
      apply: function () {
        throw new Error(
          'Packages.' + path + ' 未实现：本端兼容层还没有这个 Java 类/方法',
        );
      },
    });
  }

  return makePackageProxy('');
})();

// Rhino 里 `org.jsoup.Jsoup`、`javax.crypto.Cipher` 是顶层 Java 包，
// 不需要写 `Packages.` 前缀。订阅源 jsLib 大量直接使用这种写法，
// 只提供 Packages 对象会让 `org is not defined` 被 try/catch 吞掉。
var org = Packages.org;
var javax = Packages.javax;

// 便捷：字符串 → 字节数组（走 java.lang.String 的 getBytes）
function pkgStringToBytes(s) {
  var out = [], str = String(s === undefined || s === null ? '' : s);
  var bytes = [];
  for (var i = 0; i < str.length; i++) {
    var c = str.charCodeAt(i);
    if (c < 0x80) bytes.push(c);
    else if (c < 0x800) { bytes.push(0xc0 | (c >> 6)); bytes.push(0x80 | (c & 0x3f)); }
    else if (c < 0xd800 || c >= 0xe000) {
      bytes.push(0xe0 | (c >> 12)); bytes.push(0x80 | ((c >> 6) & 0x3f)); bytes.push(0x80 | (c & 0x3f));
    } else {
      // 代理对
      i++;
      var c2 = str.charCodeAt(i);
      var cp = 0x10000 + (((c & 0x3ff) << 10) | (c2 & 0x3ff));
      bytes.push(0xf0 | (cp >> 18)); bytes.push(0x80 | ((cp >> 12) & 0x3f));
      bytes.push(0x80 | ((cp >> 6) & 0x3f)); bytes.push(0x80 | (cp & 0x3f));
    }
  }
  for (var j = 0; j < bytes.length; j++) out.push(bytes[j] > 127 ? bytes[j] - 256 : bytes[j]);
  return out;
}
''';
}
