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

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:brotli/brotli.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypter_plus/encrypter_plus.dart';
import 'package:html/dom.dart' as html;
import 'package:html/parser.dart' as html_parser;
import 'package:image/image.dart' as img;

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;

import 'package:legava/constants/app_log.dart';

import '../models/debug.dart'; // Debug.log
import '../services/missing_package_collector.dart'; // 缺包上报（选择器错误写调试面板）
import '../utils/app_charset.dart';
import '../utils/compress_rust.dart';
import '../utils/sync_http_rust.dart';
import '../utils/url_encoder.dart';
import 'config/app_config.dart';
import 'crypto/symmetric_crypto.dart';
import 'js_bridge.dart';
import 'jsoup_selector.dart';
import 'jsoup_url.dart';

import 'package:legava/models/analyze_rule/js_eval_profiler.dart';
import 'package:legava/utils/html_entities.dart';

/// `Packages.java.*` 兼容层
class JsPackages {
  JsPackages._();

  /// 已解析的元素注册表（供 Jsoup 的 JS 对象按 id 引用）
  ///
  /// 注册表是全局共享的：JS 引擎可能并发求值，某个引擎销毁时不能整体清空，
  /// 否则会打断其它引擎仍持有的 id。这里改用有上限的 LRU，防止长会话无限增长。
  static final LinkedHashMap<int, html.Element> _elements =
      LinkedHashMap<int, html.Element>();
  static const int _maxRegisteredElements = 4096;
  static int _nextId = 1;

  /// 元素所属文档的 baseUri（供 `attr("abs:href")` / `absUrl()` 解析相对地址）
  ///
  /// Jsoup 的 `Element` 自带 baseUri，而 `package:html` 的元素没有这个概念，
  /// 这里按 id 平行存一份；选择出来的元素继承来源元素的 base。
  static final Map<int, String> _elementBase = {};

  static int _register(html.Element el, {String base = ''}) {
    final id = _nextId++;
    _elements[id] = el;
    if (base.isNotEmpty) _elementBase[id] = base;
    while (_elements.length > _maxRegisteredElements) {
      final oldest = _elements.keys.first;
      _elements.remove(oldest);
      _elementBase.remove(oldest);
    }
    return id;
  }

  static html.Element? _get(dynamic id) {
    final key = id is int ? id : int.tryParse(id.toString());
    if (key == null) return null;
    final element = _elements[key];
    if (element == null) return null;
    // LinkedHashMap 读取不会改变顺序，删除后重插以刷新 LRU。
    _elements.remove(key);
    _elements[key] = element;
    return element;
  }

  /// 取元素对应的 baseUri（没登记过则为空）
  static String _baseOf(dynamic id) {
    final key = id is int ? id : int.tryParse(id.toString());
    if (key == null) return '';
    return _elementBase[key] ?? '';
  }

  /// 位图注册表（供 Android Bitmap 兼容对象按 id 引用）
  ///
  /// 用纯 Dart 的 `image` 包做同步解码/裁剪/合成/编码，避免依赖平台通道。
  static final LinkedHashMap<int, img.Image> _bitmaps =
      LinkedHashMap<int, img.Image>();
  static const int _maxRegisteredBitmaps = 512;
  static int _nextBitmapId = 1;

  static int _registerBitmap(img.Image image) {
    final id = _nextBitmapId++;
    _bitmaps[id] = image;
    while (_bitmaps.length > _maxRegisteredBitmaps) {
      _bitmaps.remove(_bitmaps.keys.first);
    }
    return id;
  }

  static img.Image? _bitmap(dynamic id) {
    final key = id is int ? id : int.tryParse(id.toString());
    if (key == null) return null;
    final image = _bitmaps[key];
    if (image == null) return null;
    _bitmaps.remove(key);
    _bitmaps[key] = image;
    return image;
  }

  static List<int> _bytesOf(dynamic value) {
    if (value is List) {
      return value
          .map((e) => (e is num ? e.toInt() : int.tryParse('$e') ?? 0) & 0xff)
          .toList();
    }
    return const <int>[];
  }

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

  /// 十进制字符串 →（未缩放整数, 小数位数）
  ///
  /// 只支持普通十进制与可选的指数形式（`1.5e3`），书源用不到更复杂的写法。
  static (BigInt, int) _parseDecimal(String input) {
    var s = input.trim();
    if (s.isEmpty) return (BigInt.zero, 0);

    // 指数：1.5e3 / 1.5E-2
    var exp = 0;
    final eIdx = s.indexOf(RegExp(r'[eE]'));
    if (eIdx >= 0) {
      exp = int.tryParse(s.substring(eIdx + 1)) ?? 0;
      s = s.substring(0, eIdx);
    }

    var neg = false;
    if (s.startsWith('-')) {
      neg = true;
      s = s.substring(1);
    } else if (s.startsWith('+')) {
      s = s.substring(1);
    }

    var scale = 0;
    final dot = s.indexOf('.');
    var digits = s;
    if (dot >= 0) {
      digits = s.substring(0, dot) + s.substring(dot + 1);
      scale = s.length - dot - 1;
    }
    if (digits.isEmpty) digits = '0';
    final v = BigInt.tryParse(digits) ?? BigInt.zero;

    // 指数调整：正指数减少小数位，负指数增加
    scale -= exp;
    if (scale < 0) {
      return (
        neg
            ? -(v * BigInt.from(10).pow(-scale))
            : v * BigInt.from(10).pow(-scale),
        0,
      );
    }
    return (neg ? -v : v, scale);
  }

  /// （未缩放整数, 小数位数）→ 十进制字符串
  static String _formatDecimal(BigInt v, int scale) {
    if (scale <= 0) return v.toString();
    final neg = v < BigInt.zero;
    final abs = neg ? -v : v;
    final digits = abs.toString().padLeft(scale + 1, '0');
    final i = digits.length - scale;
    final out = '${digits.substring(0, i)}.${digits.substring(i)}';
    return neg ? '-$out' : out;
  }

  /// 对齐小数位
  static BigInt _rescale(BigInt v, int from, int to) {
    if (to >= from) return v * BigInt.from(10).pow(to - from);
    return v ~/ BigInt.from(10).pow(from - to);
  }

  /// BigDecimal 四则运算（BigInt 定点，结果保持 Java 的 scale 语义）
  static String _decimalOp(String op, String a, String b, int scale) {
    // 注意：`as` 是 Dart 关键字，不能用作变量名
    final (av, aScale) = _parseDecimal(a);
    final (bv, bScale) = _parseDecimal(b);
    switch (op) {
      case 'add':
        final s = aScale > bScale ? aScale : bScale;
        return _formatDecimal(
          _rescale(av, aScale, s) + _rescale(bv, bScale, s),
          s,
        );
      case 'sub':
        final s = aScale > bScale ? aScale : bScale;
        return _formatDecimal(
          _rescale(av, aScale, s) - _rescale(bv, bScale, s),
          s,
        );
      case 'mul':
        return _formatDecimal(av * bv, aScale + bScale);
      case 'div':
        if (bv == BigInt.zero) throw StateError('divide by zero');
        // a/b 保留 scale 位小数
        final num = av * BigInt.from(10).pow(bScale + scale);
        final den = bv * BigInt.from(10).pow(aScale);
        return _formatDecimal(num ~/ den, scale);
      case 'scale':
        return _formatDecimal(_rescale(av, aScale, scale), scale);
      case 'cmp':
        final s = aScale > bScale ? aScale : bScale;
        final x = _rescale(av, aScale, s);
        final y = _rescale(bv, bScale, s);
        return x < y ? '-1' : (x > y ? '1' : '0');
      default:
        return a;
    }
  }

  /// 按 Java `SimpleDateFormat` 的 pattern 格式化时间
  ///
  /// 只覆盖书源常用的 token；不认识的 token（如 `EEE`、`Z`、分隔符）原样输出，
  /// 不会因为格式串里有陌生片段就整体失败。
  static String _javaDateFormat(DateTime dt, String pattern) {
    final out = StringBuffer();
    var i = 0;
    while (i < pattern.length) {
      final c = pattern[i];
      var count = 1;
      while (i + count < pattern.length && pattern[i + count] == c) {
        count++;
      }
      final token = pattern.substring(i, i + count);
      i += count;
      switch (token) {
        case 'yyyy':
          out.write(dt.year.toString().padLeft(4, '0'));
        case 'yy':
          out.write((dt.year % 100).toString().padLeft(2, '0'));
        case 'MM':
          out.write(dt.month.toString().padLeft(2, '0'));
        case 'M':
          out.write(dt.month);
        case 'dd':
          out.write(dt.day.toString().padLeft(2, '0'));
        case 'd':
          out.write(dt.day);
        case 'HH':
          out.write(dt.hour.toString().padLeft(2, '0'));
        case 'H':
          out.write(dt.hour);
        case 'hh':
          final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
          out.write(h.toString().padLeft(2, '0'));
        case 'mm':
          out.write(dt.minute.toString().padLeft(2, '0'));
        case 'm':
          out.write(dt.minute);
        case 'ss':
          out.write(dt.second.toString().padLeft(2, '0'));
        case 's':
          out.write(dt.second);
        case 'SSS':
          out.write(dt.millisecond.toString().padLeft(3, '0'));
        case 'EEE':
        case 'EE':
        case 'E':
          out.write(_zhWeekday(dt.weekday));
        case 'MMM':
          out.write('${dt.month}月');
        case 'MMMM':
          out.write(_zhMonth(dt.month));
        case 'Z':
          out.write(_tzOffset(dt));
        case 'a':
          out.write(dt.hour < 12 ? '上午' : '下午');
        default:
          // 不认识的 token 原样输出，避免整段格式化失败
          out.write(token);
      }
    }
    return out.toString();
  }

  /// 中文星期（DateTime.weekday：1=周一 … 7=周日）
  static String _zhWeekday(int w) => switch (w) {
    1 => '周一',
    2 => '周二',
    3 => '周三',
    4 => '周四',
    5 => '周五',
    6 => '周六',
    _ => '周日',
  };

  /// 中文月份名
  static String _zhMonth(int m) => switch (m) {
    1 => '一月',
    2 => '二月',
    3 => '三月',
    4 => '四月',
    5 => '五月',
    6 => '六月',
    7 => '七月',
    8 => '八月',
    9 => '九月',
    10 => '十月',
    11 => '十一月',
    12 => '十二月',
    _ => '$m月',
  };

  /// 时区偏移，形如 `+0800` / `-0500`
  static String _tzOffset(DateTime dt) {
    final total = dt.timeZoneOffset.inMinutes;
    final sign = total < 0 ? '-' : '+';
    final abs = total.abs();
    final h = (abs ~/ 60).toString().padLeft(2, '0');
    final m = (abs % 60).toString().padLeft(2, '0');
    return '$sign$h$m';
  }

  /// 按 Java `SimpleDateFormat` 的 pattern 解析时间，返回毫秒时间戳
  ///
  /// 从文本里按出现顺序取数字，再按 pattern 的 token 顺序回填；
  /// 书源的日期格式基本都是纯数字型，这个简化实现足够。
  static int _javaDateParse(String text, String pattern) {
    final nums = RegExp(r'\d+')
        .allMatches(text)
        .map((m) => int.tryParse(m.group(0) ?? '') ?? 0)
        .toList();
    var idx = 0;
    var year = 1970, month = 1, day = 1;
    var hour = 0, minute = 0, second = 0, ms = 0;
    var i = 0;
    while (i < pattern.length && idx < nums.length) {
      final c = pattern[i];
      var count = 1;
      while (i + count < pattern.length && pattern[i + count] == c) {
        count++;
      }
      final token = pattern.substring(i, i + count);
      i += count;
      if (!'yMdHhmsS'.contains(c)) continue;
      final v = nums[idx++];
      switch (token) {
        case 'yyyy':
          year = v;
        case 'yy':
          year = v < 70 ? 2000 + v : 1900 + v;
        case 'MM':
        case 'M':
          month = v;
        case 'dd':
        case 'd':
          day = v;
        case 'HH':
        case 'H':
        case 'hh':
          hour = v;
        case 'mm':
        case 'm':
          minute = v;
        case 'ss':
        case 's':
          second = v;
        case 'SSS':
          ms = v;
      }
    }
    return DateTime(
      year,
      month,
      day,
      hour,
      minute,
      second,
      ms,
    ).millisecondsSinceEpoch;
  }

  /// 给当前 runtime 绑定缺包归属书源 URL。
  ///
  /// 每个 JS runtime 都要显式注入，避免并发校验时全局槽位串源。
  static void injectMissingOwner(dynamic engine, String? sourceUrl) {
    try {
      engine.evaluate(
        'globalThis.__legavaCurrentSourceUrl = ${jsonEncode(sourceUrl ?? '')};',
      );
    } catch (_) {
      // 注入失败只影响兼容缺口归属，不影响书源规则执行。
    }
  }

  /// 注册所有桥接方法
  static void registerTo(JsBridge bridge) {
    // 缺包同步上报：JS 兼容层检测到未实现的 Packages 路径时调用。
    // 主 isolate 与 worker 共用同一桥；当前书源由 CheckSourceService 设置。
    bridge.register('pkgMissingNotify', (args) {
      final path = args.isNotEmpty ? args[0]?.toString() : null;
      final url = args.length > 1 ? args[1]?.toString() : null;
      if (path != null && path.isNotEmpty) {
        MissingPackageCollector.record(path, url: url);
      }
      return null;
    });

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
        case 'SHA-224':
        case 'SHA224':
          d = sha224;
          break;
        case 'SHA-256':
        case 'SHA256':
          d = sha256;
          break;
        case 'SHA-384':
        case 'SHA384':
          d = sha384;
          break;
        // 番茄系 FQ_ttEnc 用 SHA-512 派生 AES 的 key/iv；退化成 MD5 会让
        // 密钥错、服务端直接拒绝，表现为"设备池为空"。
        case 'SHA-512':
        case 'SHA512':
          d = sha512;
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
    // LockSupport.parkNanos / parkUntil：上游是阻塞 JS 线程，这里同步 sleep
    bridge.register('pkgSleepMs', (args) {
      final list = args is List ? args : <dynamic>[args];
      final ms = list.isNotEmpty ? int.tryParse('${list[0]}') ?? 0 : 0;
      if (ms <= 0) return null;
      // 对齐上游 JVM Thread.sleep：不设上限，真阻塞调用方 isolate。
      // 此前 clamp 到 10 秒会让长 sleep 的书源被截断，与上游不等价；
      // 延迟大小由书源自己负责。
      sleep(Duration(milliseconds: ms));
      return null;
    });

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

    // ---------- javax.crypto.Cipher 通用 ----------
    // 委托 SymmetricCrypto 完成完整的 JCE transformation 解析与填充处理；
    // 旧实现只映射到 AES/CBC 解密，ENCRYPT_MODE 与 ECB 都会走错分支。
    bridge.register('pkgCipherRun', (args) {
      final transform = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final keyBytes = _toBytes(args.length > 1 ? args[1] : null);
      final ivBytes = _toBytes(args.length > 2 ? args[2] : null);
      final data = _toBytes(args.length > 3 ? args[3] : null);
      final encrypt = args.length > 4 && (args[4] == true || args[4] == 1);
      if (transform.isEmpty || keyBytes.isEmpty) return <int>[];
      try {
        final cipher = SymmetricCrypto(
          transform,
          Uint8List.fromList(keyBytes),
          ivBytes.isEmpty ? null : Uint8List.fromList(ivBytes),
        );
        final out = encrypt
            ? cipher.encryptBytes(Uint8List.fromList(data))
            : cipher.decryptBytes(Uint8List.fromList(data));
        return _toJsBytes(out);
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

    // ---------- gzip ----------
    bridge.register('pkgGunzip', (args) {
      final bytes = _toBytes(args.isNotEmpty ? args[0] : null);
      try {
        return _toJsBytes(const GZipDecoder().decodeBytes(bytes));
      } catch (e) {
        return <int>[];
      }
    });
    bridge.register('pkgGzip', (args) {
      final bytes = _toBytes(args.isNotEmpty ? args[0] : null);
      try {
        return _toJsBytes(const GZipEncoder().encode(bytes));
      } catch (e) {
        return <int>[];
      }
    });

    // ---------- Zip（cn.hutool.ZipUtil / java.util.zip.* 依赖） ----------
    // JS 没有内置 zip，交给 Dart 的 archive 包；JS 侧只做流语义封装。
    bridge.register('pkgZipDecode', (args) {
      final bytes = _toBytes(args.isNotEmpty ? args[0] : null);
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        final list = <Map<String, dynamic>>[];
        for (final file in archive) {
          if (!file.isFile) continue;
          list.add({'name': file.name, 'b64': base64Encode(file.content)});
        }
        return jsonEncode(list);
      } catch (e) {
        return '[]';
      }
    });
    bridge.register('pkgZipEncode', (args) {
      // 入参：JSON 字符串 [{"name":..., "b64":...}]
      try {
        final raw = args.isNotEmpty ? args[0]?.toString() ?? '[]' : '[]';
        final decoded = jsonDecode(raw);
        final archive = Archive();
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final name = item['name']?.toString() ?? 'file';
              final content = base64Decode(item['b64']?.toString() ?? '');
              archive.addFile(ArchiveFile(name, content.length, content));
            }
          }
        }
        return _toJsBytes(ZipEncoder().encode(archive));
      } catch (e) {
        return <int>[];
      }
    });

    // ---------- HMAC（javax.crypto.Mac） ----------
    bridge.register('pkgHmac', (args) {
      final algo = (args.isNotEmpty ? args[0]?.toString() : '') ?? '';
      final key = _toBytes(args.length > 1 ? args[1] : null);
      final data = _toBytes(args.length > 2 ? args[2] : null);
      final Hash h;
      switch (algo.toUpperCase().replaceAll('-', '')) {
        case 'HMACSHA1':
          h = sha1;
          break;
        case 'HMACSHA224':
          h = sha224;
          break;
        case 'HMACSHA256':
          h = sha256;
          break;
        case 'HMACSHA384':
          h = sha384;
          break;
        case 'HMACSHA512':
          h = sha512;
          break;
        default:
          h = md5;
      }
      return _toJsBytes(Hmac(h, key).convert(data).bytes);
    });

    // ---------- java.math.BigDecimal ----------
    // 用 BigInt 做定点运算（unscaled + scale），避免双精度在大数/高精度小数
    // 上的误差。JS 侧只保存字符串表示，运算全部走这里。
    bridge.register('pkgDecimal', (args) {
      final op = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final a = args.length > 1 ? args[1]?.toString() ?? '0' : '0';
      final b = args.length > 2 ? args[2]?.toString() ?? '0' : '0';
      final scale = args.length > 3
          ? int.tryParse(args[3]?.toString() ?? '') ?? 0
          : 0;
      try {
        return _decimalOp(op, a, b, scale);
      } catch (e) {
        return '0';
      }
    });

    // ---------- java.text.SimpleDateFormat ----------
    // 日期语义交给 Dart 的 DateTime，避免 JS Date 在时区/补零上的差异。
    bridge.register('pkgDateFormat', (args) {
      final millis = args.isNotEmpty
          ? int.tryParse(args[0]?.toString() ?? '') ?? 0
          : 0;
      final pattern = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return _javaDateFormat(
        DateTime.fromMillisecondsSinceEpoch(millis),
        pattern,
      );
    });
    bridge.register('pkgDateParse', (args) {
      final text = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final pattern = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return _javaDateParse(text, pattern);
    });

    // ---------- 同步 HTTP（openConnection 语义） ----------
    // JS 侧一路同步调用：建连 → 设 method/header → 写 body →
    // getResponseCode()/getInputStream()。QuickJS 与 Dart 不在同一条
    // isolate 上，同步通道里做阻塞 IO 不会死锁（见 sync_bridge_winhttp_test）。
    //
    // 走 Rust 实现（ureq + rustls），一份代码三端通用；
    // 不再限定 Windows，也不依赖各平台的原生 HTTP API。
    {
      bridge.register('pkgSyncHttp', (args) {
        final list = args is List ? args : <dynamic>[args];
        final url = list.isNotEmpty ? list[0]?.toString() ?? '' : '';
        if (url.isEmpty) {
          return jsonEncode({'code': -1, 'body': '', 'error': 'empty url'});
        }
        final method = list.length > 1 && list[1] != null
            ? list[1].toString()
            : 'GET';
        try {
          final headers = <String, String>{};
          if (list.length > 2 && list[2] != null) {
            final raw = list[2].toString();
            if (raw.isNotEmpty) {
              final decoded = jsonDecode(raw);
              if (decoded is Map) {
                decoded.forEach((k, v) {
                  headers[k.toString()] = v?.toString() ?? '';
                });
              }
            }
          }
          List<int>? body;
          if (list.length > 3 && list[3] != null) {
            final b64 = list[3].toString();
            if (b64.isNotEmpty) body = base64Decode(b64);
          }
          // 第 5 个参数：JS 侧 setConnectTimeout / setReadTimeout /
          // setRequestProperty('proxy', ...) 汇总出来的选项
          var timeout = const Duration(seconds: 30);
          String? proxy;
          if (list.length > 4 && list[4] != null) {
            final raw = list[4].toString();
            if (raw.isNotEmpty) {
              try {
                final opt = jsonDecode(raw);
                if (opt is Map) {
                  final timeoutMs = int.tryParse('${opt['timeoutMs'] ?? ''}');
                  if (timeoutMs != null && timeoutMs > 0) {
                    timeout = Duration(milliseconds: timeoutMs);
                  }
                  final p = opt['proxy']?.toString();
                  if (p != null && p.isNotEmpty) proxy = p;
                }
              } catch (_) {
                // 选项解析失败按默认值处理
              }
            }
          }
          // 上游 AnalyzeUrl 会把 proxy 从 headerMap 里摘掉单独处理
          proxy ??= headers.remove('proxy') ?? headers.remove('Proxy');
          final r = RustSyncHttp.request(
            url,
            method: method,
            headers: headers.isEmpty ? null : headers,
            body: body,
            timeout: timeout,
            proxy: proxy,
            userAgent: _syncUserAgent(),
          );
          if (r == null) {
            return jsonEncode({
              'code': -1,
              'body': '',
              'b64': '',
              'headers': <String, String>{},
              'error': RustSyncHttp.lastError ?? 'rust sync http unavailable',
            });
          }
          // 必须回传原始字节的 base64：书源要按 Content-Encoding 自己解 gzip，
          // 只给 UTF-8 解码后的字符串会把二进制烧掉。
          return jsonEncode({
            'code': r.code,
            'body': r.body,
            'b64': base64Encode(r.bodyBytes),
            'headers': r.headers,
          });
        } catch (e) {
          return jsonEncode({
            'code': -1,
            'body': '',
            'b64': '',
            'headers': <String, String>{},
            'error': e.toString(),
          });
        }
      });
    }

    // ---------- 同步 ajax ----------
    // 书源里存在 `jv.ajax(...)` 这种**间接调用**（番茄 FQ_api 把 java 作为
    // 参数传进函数）。`_preprocessJsForAsync` 只能匹配字面量 `java.ajax(`，
    // 间接调用拿到的是 Promise，`String(Promise)` 变成 "[object Promise]"，
    // 随后 JSON.parse 直接炸。
    // 因此让 java.ajax 走同步 HTTP，与上游 Rhino 语义一致；
    // 原生库不可用时回落到异步桥（调用点由预处理补 await）。
    {
      bridge.register('pkgSyncAjax', (args) {
        final list = args is List ? args : <dynamic>[args];
        if (list.isEmpty) return null;
        final raw = list[0]?.toString() ?? '';
        if (raw.isEmpty) return null;

        // legado 的 URL option 语法：`url,{"headers":{...},"method":"POST"}`
        var url = raw;
        var option = <String, dynamic>{};
        final optIndex = raw.indexOf(',{');
        if (optIndex > 0) {
          url = raw.substring(0, optIndex);
          try {
            final decoded = jsonDecode(raw.substring(optIndex + 1));
            if (decoded is Map) option = Map<String, dynamic>.from(decoded);
          } catch (_) {
            // option 解析失败按纯 URL 处理
          }
        }
        if (url.isEmpty) return null;

        // 回环地址回落异步桥：同进程/同 isolate 的本地 server 在同步阻塞
        // 期间无法响应，会自锁（测试里就是这个场景）。
        // 用显式标记对象而不是 null —— 桥接层会把 null 写成空串，
        // JS 侧无法区分"空响应"和"请回落"。
        final parsed = Uri.tryParse(url);
        final host = parsed?.host ?? '';
        if (host == '127.0.0.1' || host == 'localhost' || host == '::1') {
          return <String, dynamic>{'__async': true};
        }

        final headers = <String, String>{};
        final rawHeaders = option['headers'];
        if (rawHeaders is Map) {
          rawHeaders.forEach((k, v) {
            headers[k.toString()] = v?.toString() ?? '';
          });
        }
        final method = (option['method']?.toString() ?? 'GET').toUpperCase();
        List<int>? body;
        final rawBody = option['body'];
        if (rawBody != null && rawBody.toString().isNotEmpty) {
          body = utf8.encode(rawBody.toString());
        }
        try {
          // 同步阻塞调用方 isolate（书源要求 `String(jv.ajax(...))` 立即返回），
          // 所以这里「只有 → 没有 ←」就是整个 UI 卡住的直接证据。
          final sw = Stopwatch()..start();
          if (kDebugMode) {
            debugPrint(
              '[pkgSyncAjax] → $method ${Uri.tryParse(url)?.host ?? url}',
            );
          }
          final r = RustSyncHttp.request(
            url,
            method: method,
            headers: headers.isEmpty ? null : headers,
            body: body,
            // 上游 AnalyzeUrl 的 proxy 就在 URL option 里，不放进请求头
            proxy: option['proxy']?.toString(),
            timeout: Duration(
              milliseconds: int.tryParse('${option['timeout'] ?? ''}') ?? 30000,
            ),
            userAgent: _syncUserAgent(),
          );
          // 原生库不可用：返回 null 让 JS 侧回落到异步桥
          if (r == null) {
            AppLog().put(
              '[pkgSyncAjax] $method $url 同步通道不可用: '
              '${RustSyncHttp.lastError ?? "未知原因"}',
            );
            return null;
          }
          final text = _decodeSyncBody(r);
          // 只保留一行摘要：调书源时日志太吵
          if (kDebugMode) {
            debugPrint(
              '[pkgSyncAjax] ← $method ${Uri.tryParse(url)?.host ?? url} '
              '-> ${r.code} ${text.length}B ${sw.elapsedMilliseconds}ms',
            );
          }
          // 记进当前求值的画像，便于定位「卡住很久」花在哪
          recordJsEvalHttp(sw.elapsedMilliseconds);
          if (r.code != 200 || text.length < 800) {
            AppLog().put(
              '[pkgSyncAjax] $method $url -> ${r.code}\n'
              '${text.length > 400 ? text.substring(0, 400) : text}',
            );
          }
          // 空 body 不能当成功结果交给书源（常见 JSON.parse 会抛
          // Unexpected end of JSON input）。返回 null 让 java.ajax
          // 回落到异步桥，后者带书源 headers / Cookie，更可能拿到内容。
          if (text.trim().isEmpty) {
            AppLog().put('[pkgSyncAjax] $method $url -> ${r.code} 空响应，回落异步桥');
            return null;
          }
          return text;
        } catch (e) {
          AppLog().put('[pkgSyncAjax] $method $url 失败: $e');
          return null;
        }
      });
    }

    // ---------- Jsoup ----------
    bridge.register('pkgJsoupParse', (args) {
      final htmlStr = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      // 第二个参数是 baseUri（对应 Jsoup.parse(html, baseUri)）；
      // 书源大多不传，此时由 JS 侧补当前页面 URL
      final base = args.length > 1 ? args[1]?.toString() ?? '' : '';
      try {
        final doc = html_parser.parse(htmlStr);
        // 必须以 <html> 为根，不能用 body：
        // 上游 Jsoup.parse 返回的是 Document，select 覆盖 head 里的 meta。
        // 取 body 作根会让 `meta[property=og:title]` 永远选不到 ——
        // 大量书源的书名/封面都靠它，表现为「书名空白、封面空白」。
        final root = doc.documentElement ?? doc.body!;
        return _register(root, base: _effectiveBase(doc, base));
      } catch (e) {
        return -1;
      }
    });

    bridge.register('pkgJsoupSelect', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      final css = args.length > 1 ? args[1]?.toString() ?? '' : '';
      if (el == null || css.isEmpty) return <int>[];
      // Jsoup 的扩展伪类（:contains / :has / :eq …）csslib 不认且会抛异常，
      // 由 jsoupSelect 先剥离再用标准选择器求值。
      // 选择器本身写错时记到调试面板：静默返回空会让「选择器写错」
      // 看起来像「页面里没有这个元素」，是最难查的一类书源问题。
      final base = _baseOf(args.isNotEmpty ? args[0] : null);
      return jsoupSelect(
        el,
        css,
        onError: (selector, error) {
          Debug.log(
            sourceUrl: bridge.jsExt.source?.bookSourceUrl ?? '',
            msg: '≡选择器无效: $selector ($error)',
          );
        },
      ).map((e) => _register(e, base: base)).toList();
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
      if (el == null || name.isEmpty) return '';
      // Jsoup 的 `abs:` 前缀：把属性值解析成绝对地址。
      // 书源里 `attr("abs:href")` / `absUrl("href")` 很常见，
      // 拿不到绝对地址就会拼出错误的章节链接。
      if (name.startsWith('abs:')) {
        final attr = name.substring(4);
        final raw = el.attributes[attr] ?? '';
        return jsoupAbsUrl(raw, _baseOf(args.isNotEmpty ? args[0] : null));
      }
      return el.attributes[name] ?? '';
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

    // ---- DOM 导航 / 元素属性 ----
    //
    // 书源脚本常写 `el.parent().select(...)`、`el.children()`、
    // `el.nextElementSibling()` 等；缺这些桥时整段规则报
    // "... is not a function"。parent/children/兄弟都会返回**新 id**，
    // 由 JS 侧 wrapElement / wrapElements 重新包装。
    html.Element? elementOf(dynamic args) =>
        _get(args.isNotEmpty ? args[0] : null);
    String baseOf(dynamic args) => args.isNotEmpty ? _baseOf(args[0]) : '';

    int registerOrMinusOne(html.Element? el, String base) =>
        el == null ? -1 : _register(el, base: base);

    bridge.register('pkgJsoupParent', (args) {
      final el = elementOf(args);
      final parent = el?.parent;
      return registerOrMinusOne(
        parent is html.Element ? parent : null,
        baseOf(args),
      );
    });
    bridge.register('pkgJsoupChildren', (args) {
      final el = elementOf(args);
      if (el == null) return <int>[];
      final base = baseOf(args);
      return el.children.map((c) => _register(c, base: base)).toList();
    });
    bridge.register('pkgJsoupNextSibling', (args) {
      final el = elementOf(args);
      return registerOrMinusOne(_sibling(el, 1), baseOf(args));
    });
    bridge.register('pkgJsoupPrevSibling', (args) {
      final el = elementOf(args);
      return registerOrMinusOne(_sibling(el, -1), baseOf(args));
    });
    bridge.register('pkgJsoupHasAttr', (args) {
      final el = elementOf(args);
      final name = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return el != null && name.isNotEmpty && el.attributes.containsKey(name);
    });
    bridge.register('pkgJsoupId', (args) => elementOf(args)?.id ?? '');
    bridge.register(
      'pkgJsoupClassName',
      (args) => elementOf(args)?.className ?? '',
    );
    bridge.register(
      'pkgJsoupTagName',
      (args) => elementOf(args)?.localName ?? '',
    );
    bridge.register('pkgJsoupData', (args) => elementOf(args)?.text ?? '');
    bridge.register(
      'pkgJsoupVal',
      (args) => elementOf(args)?.attributes['value'] ?? '',
    );

    // ---- DOM 写桥 ----
    //
    // 上游内置 dictRules.json（「哔哩」词典）用 JavaImporter 导入
    // org.jsoup.nodes.Element / org.jsoup.Jsoup / org.jsoup.select.Elements，
    // 然后 `new Element("h3").appendChild(...).attr(...).text(...)`
    // 构造节点并 `link.replaceWith(H3)`、`select(..).before(..)`。
    // 本端此前只有读桥，这些规则整段失败。
    bridge.register('pkgJsoupCreate', (args) {
      final raw = args.isNotEmpty ? args[0]?.toString() ?? '' : '';
      final tag = raw.isEmpty ? 'div' : raw;
      try {
        return _register(html.Element.tag(tag), base: '');
      } catch (_) {
        return -1;
      }
    });

    bridge.register('pkgJsoupAppendChild', (args) {
      final parent = _get(args.isNotEmpty ? args[0] : null);
      final child = _get(args.length > 1 ? args[1] : null);
      if (parent == null || child == null) return false;
      // html 包的 append 会自动把节点从原父节点摘除，与 Jsoup 一致
      parent.append(child);
      return true;
    });

    bridge.register('pkgJsoupAppendText', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      if (el == null) return false;
      el.nodes.add(html.Text(args.length > 1 ? args[1]?.toString() ?? '' : ''));
      return true;
    });

    bridge.register('pkgJsoupSetAttr', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      final name = args.length > 1 ? args[1]?.toString() ?? '' : '';
      if (el == null || name.isEmpty) return false;
      el.attributes[name] = args.length > 2 ? args[2]?.toString() ?? '' : '';
      return true;
    });

    bridge.register('pkgJsoupSetText', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      if (el == null) return false;
      el.text = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return true;
    });

    bridge.register('pkgJsoupSetHtml', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      if (el == null) return false;
      el.innerHtml = args.length > 1 ? args[1]?.toString() ?? '' : '';
      return true;
    });

    bridge.register('pkgJsoupReplaceWith', (args) {
      final el = _get(args.isNotEmpty ? args[0] : null);
      final replacement = _get(args.length > 1 ? args[1] : null);
      if (el == null || replacement == null) return false;
      el.replaceWith(replacement);
      return true;
    });

    /// 在元素前/后插入 HTML 片段（对应 Jsoup Element.before / after）
    int insertAdjacent(dynamic elId, dynamic markup, bool before) {
      final el = _get(elId);
      final text = markup?.toString() ?? '';
      final parent = el?.parentNode;
      if (el == null || parent == null || text.isEmpty) return -1;
      var index = parent.nodes.indexOf(el);
      if (index < 0) return -1;
      if (!before) index += 1;
      try {
        final fragment = html_parser.parseFragment(text);
        for (final node in fragment.nodes.toList()) {
          parent.nodes.insert(index, node);
          index += 1;
        }
      } catch (_) {
        return -1;
      }
      return 1;
    }

    bridge.register(
      'pkgJsoupBefore',
      (args) => insertAdjacent(
        args.isNotEmpty ? args[0] : null,
        args.length > 1 ? args[1] : null,
        true,
      ),
    );
    bridge.register(
      'pkgJsoupAfter',
      (args) => insertAdjacent(
        args.isNotEmpty ? args[0] : null,
        args.length > 1 ? args[1] : null,
        false,
      ),
    );

    // ---- android.graphics.* 位图兼容 ----
    //
    // 漫画/图集书源的 imageDecode 规则常用 BitmapFactory + Canvas 把被切成
    // 竖条并倒序的图片重新拼回去。用纯 Dart 的 image 包同步完成，
    // 不依赖平台通道，才能放进同步 JS 桥里。
    bridge.register('pkgBitmapDecode', (args) {
      if (args.isEmpty) return -1;
      final all = _bytesOf(args[0]);
      final offset = args.length > 1
          ? (int.tryParse(args[1].toString()) ?? 0)
          : 0;
      final length = args.length > 2
          ? (int.tryParse(args[2].toString()) ?? all.length)
          : all.length;
      final end = (offset + length).clamp(0, all.length);
      final slice = all.sublist(offset.clamp(0, all.length), end);
      final decoded = img.decodeImage(Uint8List.fromList(slice));
      return decoded == null ? -1 : _registerBitmap(decoded);
    });
    bridge.register('pkgBitmapCreate', (args) {
      final w = args.isNotEmpty ? (int.tryParse(args[0].toString()) ?? 0) : 0;
      final h = args.length > 1 ? (int.tryParse(args[1].toString()) ?? 0) : 0;
      if (w <= 0 || h <= 0) return -1;
      return _registerBitmap(img.Image(width: w, height: h));
    });
    bridge.register('pkgBitmapCrop', (args) {
      final source = _bitmap(args.isNotEmpty ? args[0] : null);
      if (source == null) return -1;
      final x = args.length > 1 ? (int.tryParse(args[1].toString()) ?? 0) : 0;
      final y = args.length > 2 ? (int.tryParse(args[2].toString()) ?? 0) : 0;
      final w = args.length > 3 ? (int.tryParse(args[3].toString()) ?? 0) : 0;
      final h = args.length > 4 ? (int.tryParse(args[4].toString()) ?? 0) : 0;
      if (w <= 0 || h <= 0) return -1;
      try {
        return _registerBitmap(
          img.copyCrop(source, x: x, y: y, width: w, height: h),
        );
      } catch (_) {
        return -1;
      }
    });
    bridge.register('pkgBitmapWidth', (args) {
      return _bitmap(args.isNotEmpty ? args[0] : null)?.width ?? 0;
    });
    bridge.register('pkgBitmapHeight', (args) {
      return _bitmap(args.isNotEmpty ? args[0] : null)?.height ?? 0;
    });
    bridge.register('pkgBitmapDraw', (args) {
      if (args.length < 4) return false;
      final dst = _bitmap(args[0]);
      final src = _bitmap(args[1]);
      if (dst == null || src == null) return false;
      final left = int.tryParse(args[2].toString()) ?? 0;
      final top = int.tryParse(args[3].toString()) ?? 0;
      try {
        img.compositeImage(dst, src, dstX: left, dstY: top);
        return true;
      } catch (_) {
        return false;
      }
    });
    bridge.register('pkgBitmapEncode', (args) {
      final image = _bitmap(args.isNotEmpty ? args[0] : null);
      if (image == null) return <int>[];
      final format = args.length > 1 ? args[1].toString().toUpperCase() : 'PNG';
      final quality = args.length > 2
          ? (int.tryParse(args[2].toString()) ?? 100)
          : 100;
      try {
        if (format == 'JPEG' || format == 'JPG') {
          return img.encodeJpg(image, quality: quality.clamp(1, 100));
        }
        return img.encodePng(image);
      } catch (_) {
        return <int>[];
      }
    });
  }

  /// 取相邻的元素兄弟（跳过文本节点，与 Jsoup 的 *ElementSibling 一致）
  static html.Element? _sibling(html.Element? el, int step) {
    if (el == null) return null;
    final parent = el.parent;
    if (parent is! html.Element) return null;
    final siblings = parent.children;
    final index = siblings.indexOf(el);
    if (index < 0) return null;
    final next = index + step;
    return (next >= 0 && next < siblings.length) ? siblings[next] : null;
  }

  /// 计算文档的有效 baseUri
  ///
  /// 有 `<base href>` 时以它为准（相对地址按传入的 base 解析），
  /// 与 Jsoup 的 `Element.baseUri()` 一致。
  static String _effectiveBase(html.Document doc, String base) {
    final href = doc.querySelector('base[href]')?.attributes['href'];
    return jsoupEffectiveBase(base, href);
  }

  /// HTML 实体解码（对齐 Jsoup Parser.unescapeEntities）
  ///
  /// 必须支持数字实体（`&#34;` / `&#x22;`）与完整 HTML4 命名实体：番茄系漫画源
  /// 把章节 JSON 转义后返回，只认 7 个命名实体会让 `JSON.parse` 抛
  /// `SyntaxError: expecting property name`（正文为空）。
  static String _unescapeEntities(String s) => unescapeHtmlEntities(s);

  /// 注入到 JS 的兼容层脚本
  ///
  /// 定义全局 `Packages`，使书源里的 `Packages.java.xxx` 写法可用。
  static const String jsSource = r'''
// ===== Rhino Packages.java.* 兼容层 =====
// 由 lib/helpers/js_packages.dart 提供，Dart 侧实现见该文件。
// 运行时收集「被调用但未实现」的 Packages 路径。
//
// 书源常把 `Packages.xxx` 调用包在 try/catch 里，缺实现的错误被静默吞掉；
// 静态扫描又查不到动态拼出的类名。这里在抛错前记一笔，跑完一批书源后在
// JS 控制台执行 `pkgMissingReport()` 就能拿到真实缺口。
var __legadoMissing = Object.create(null);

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
    currentTimeMillis: function () { return Date.now(); },
    nanoTime: function () { return Date.now() * 1000000; },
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
  // ---- java.math.BigInteger ----
  //
  // 用原生 BigInt 承载：番茄正文的 FQ_cmGet 做 2048 位 Diffie-Hellman，
  // 需要「随机私钥 + 模幂」，早前的十六进制字符串壳完全无法胜任。
  function _bi(v) {
    if (v && typeof v === 'object' && typeof v._biValue !== 'undefined') {
      return v._biValue;
    }
    if (typeof v === 'number') return BigInt(v);
    if (typeof v === 'string') {
      var s = String(v).trim();
      return s.length ? BigInt(s) : BigInt(0);
    }
    return BigInt(0);
  }

  /// 快速模幂：base^exp mod m
  ///
  /// 不能用 `base ** exp` —— 2048 位指数会直接爆内存。这里按二进制展开，
  /// 循环次数等于指数位数（约 2048 次），在移动端约几十毫秒。
  function _biModPow(base, exp, m) {
    if (m === BigInt(0)) throw new Error('BigInteger.modPow: 模数为 0');
    var result = BigInt(1);
    var b = base % m;
    if (b < BigInt(0)) b += m;
    var e = exp;
    while (e > BigInt(0)) {
      if (e & BigInt(1)) result = (result * b) % m;
      e = e >> BigInt(1);
      b = (b * b) % m;
    }
    return result;
  }

  function BigInteger(a, b) {
    var v = BigInt(0);
    if (typeof a === 'string') {
      // new BigInteger('hex', 16) / new BigInteger('123', 10)
      var raw = String(a).trim();
      // Number(b) 兼容 16 与 '16' 两种传参
      if (Number(b) === 16) {
        var hs = raw.replace(/[^0-9a-fA-F]/g, '');
        v = hs.length ? BigInt('0x' + hs) : BigInt(0);
      } else {
        var ds = raw.replace(/[^0-9-]/g, '');
        v = ds.length && ds !== '-' ? BigInt(ds) : BigInt(0);
      }
    } else if (Array.isArray(b)) {
      // new BigInteger(signum, byte[])
      //
      // ⚠️ 只能用 Array.isArray 判定：早期写成 `typeof b.length === 'number'`
      // 会把 SecureRandom 实例也误判成字节数组（_asArray 得到空数组 → 值为 0），
      // 于是 `new BigInteger(256, new SecureRandom())` 恒为 0，DH 私钥失效。
      var arr = _asArray(b);
      var hex = '';
      for (var k = 0; k < arr.length; k++) {
        var byte = arr[k] & 0xff;
        hex += (byte < 16 ? '0' : '') + byte.toString(16);
      }
      if (!hex) hex = '0';
      v = BigInt('0x' + hex);
      if (Number(a) < 0) v = -v;
    } else if (typeof a === 'number' && b !== undefined && typeof b === 'number') {
      v = BigInt(a);
    } else if (typeof a === 'number' && b !== undefined) {
      // new BigInteger(bitLength, random)：构造指定长度的随机数（DH 私钥）
      var bits = Number(a) || 0;
      v = BigInt(0);
      for (var i = 0; i < bits; i++) {
        v = (v << BigInt(1)) | BigInt(Math.random() < 0.5 ? 0 : 1);
      }
      // 置顶最高位，保证位长（否则随机结果可能远小于指定位数）
      if (bits > 0) v = v | (BigInt(1) << BigInt(bits - 1));
    } else if (typeof a === 'number') {
      v = BigInt(a);
    }

    // ⚠️ 所有实例方法必须读 this._biValue，不能读构造函数闭包里的 v：
    // valueOf()/add()/mod() 等会先 `new BigInteger(0)` 再改 _biValue，
    // 若方法读闭包 v（恒为 0），结果就会全部变成 0。
    this._biValue = v;
    this.toByteArray = function () {
      var cur = this._biValue;
      var neg = cur < BigInt(0);
      var h = (neg ? -cur : cur).toString(16);
      if (h.length % 2 === 1) h = '0' + h;
      // 正数且最高位为 1 时补 0x00，保持 Java 的补码语义
      if (!neg && h.length > 0 && parseInt(h.charAt(0), 16) >= 8) h = '00' + h;
      return _hexToBytes(h);
    };
    this.toString = function (radix) {
      var cur = this._biValue;
      if (radix === undefined || radix === null) return cur.toString();
      var r = Number(radix);
      return cur.toString(r === 0 ? 10 : r);
    };
    this.intValue = function () {
      return Number(this._biValue & BigInt(0xffffffff)) | 0;
    };
    this.longValue = function () {
      return Number(this._biValue & BigInt(0xffffffff));
    };
    this.bitLength = function () {
      var cur = this._biValue;
      return cur === BigInt(0) ? 0 : cur.toString(2).length;
    };
    this.signum = function () {
      var cur = this._biValue;
      return cur < BigInt(0) ? -1 : (cur > BigInt(0) ? 1 : 0);
    };
    this.abs = function () {
      var cur = this._biValue;
      var r = new BigInteger(0);
      r._biValue = cur < BigInt(0) ? -cur : cur;
      return r;
    };
    this.add = function (o) {
      var r = new BigInteger(0);
      r._biValue = this._biValue + _bi(o);
      return r;
    };
    this.subtract = function (o) {
      var r = new BigInteger(0);
      r._biValue = this._biValue - _bi(o);
      return r;
    };
    this.multiply = function (o) {
      var r = new BigInteger(0);
      r._biValue = this._biValue * _bi(o);
      return r;
    };
    this.divide = function (o) {
      var r = new BigInteger(0);
      r._biValue = this._biValue / _bi(o);
      return r;
    };
    this.remainder = function (o) {
      var r = new BigInteger(0);
      r._biValue = this._biValue % _bi(o);
      return r;
    };
    this.mod = function (o) {
      var m = _bi(o);
      var r = new BigInteger(0);
      var res = this._biValue % m;
      if (res < BigInt(0)) res += m;
      r._biValue = res;
      return r;
    };
    this.modPow = function (exp, m) {
      var r = new BigInteger(0);
      r._biValue = _biModPow(this._biValue, _bi(exp), _bi(m));
      return r;
    };
    this.equals = function (o) {
      return this._biValue === _bi(o);
    };
    this.compareTo = function (o) {
      var other = _bi(o);
      var cur = this._biValue;
      return cur < other ? -1 : (cur > other ? 1 : 0);
    };
  }
  BigInteger.valueOf = function (n) {
    // 走正常构造，让实例方法的闭包值也是对的
    return new BigInteger(Number(n) || 0);
  };
  BigInteger.ZERO = new BigInteger(0);
  BigInteger.ONE = new BigInteger(1);
  BigInteger.TEN = new BigInteger(10);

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

  // ---- android.graphics.*（图片切片重排类书源）----
  //
  // 典型 imageDecode 脚本：decodeByteArray 拿到被竖切的图，按行
  // createBitmap 裁剪，再用 Canvas.drawBitmap 倒序贴回，最后
  // Bitmap.compress 写进 ByteArrayOutputStream 并返回字节。
  function wrapBitmap(id) {
    var n = (id === null || id === undefined) ? -1 : parseInt(String(id), 10);
    if (isNaN(n) || n <= 0) return null;
    return {
      _id: n,
      // 桥把标量统一序列化成字符串；这里必须转回数字，否则
      // `height / num` 正常但 `width + 1` 会变成字符串拼接。
      getWidth: function () {
        return parseInt(String(pkgBitmapWidth(n)), 10) || 0;
      },
      getHeight: function () {
        return parseInt(String(pkgBitmapHeight(n)), 10) || 0;
      },
      compress: function (format, quality, stream) {
        var bytes = pkgBitmapEncode(n, String(format || 'PNG'), quality || 100);
        if (stream && typeof stream.write === 'function') stream.write(bytes);
        return true;
      },
      recycle: function () { return true; },
      isRecycled: function () { return false; }
    };
  }

  var BitmapFactory = {
    decodeByteArray: function (b, off, len) {
      return wrapBitmap(pkgBitmapDecode(b, off, len));
    },
    decodeStream: function () { return null; }
  };

  var Bitmap = {
    // 两种重载：createBitmap(w, h, config) / createBitmap(src, x, y, w, h)
    createBitmap: function (a, b, c, d, e) {
      // 源对象形式：createBitmap(src, x, y, w, h)
      if (a && typeof a === 'object' && a._id !== undefined && e !== undefined) {
        return wrapBitmap(pkgBitmapCrop(a._id, b, c, d, e));
      }
      // 尺寸形式：createBitmap(w, h, config)，w/h 可能是桥返回的字符串
      var w = parseInt(String(a), 10), h = parseInt(String(b), 10);
      if (!isNaN(w) && !isNaN(h) && w > 0 && h > 0) {
        return wrapBitmap(pkgBitmapCreate(w, h));
      }
      return null;
    },
    Config: {
      ARGB_8888: 'ARGB_8888', RGB_565: 'RGB_565', ALPHA_8: 'ALPHA_8'
    },
    CompressFormat: { PNG: 'PNG', JPEG: 'JPEG', WEBP: 'WEBP' }
  };

  function Canvas(bitmap) {
    this._bitmap = bitmap;
    this.drawBitmap = function (bmp, left, top, paint) {
      if (!bitmap || !bmp) return false;
      return pkgBitmapDraw(bitmap._id, bmp._id, left || 0, top || 0);
    };
    this.drawColor = function () { return true; };
  }

  function Paint() {
    this.setAntiAlias = function () { return this; };
    this.setColor = function () { return this; };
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
    },
    getUrlEncoder: function () {
      return {
        encodeToString: function (bytes) {
          return pkgBase64Encode(bytes)
            .replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
        }
      };
    },
    getUrlDecoder: function () {
      return {
        decode: function (s) {
          var t = String(s).replace(/-/g, '+').replace(/_/g, '/');
          while (t.length % 4 !== 0) t += '=';
          return _asArray(pkgBase64Decode(t));
        }
      };
    }
  };

  // ---- javax.crypto ----
  function SecretKeySpec(bytes, algo) { this.bytes = bytes; }
  function IvParameterSpec(bytes) { this.bytes = bytes; }
  // 走 SymmetricCrypto 的完整 JCE 解析：AES/DES/DESede × ECB/CBC/CFB/OFB/CTR
  // × PKCS5/PKCS7/NoPadding/ZeroPadding，且区分 ENCRYPT/DECRYPT。
  // 旧实现无条件调 AES/CBC 解密，书源做加密或写 ECB 时会静默拿到垃圾字节。
  var Cipher = {
    DECRYPT_MODE: 2,
    ENCRYPT_MODE: 1,
    getInstance: function (transform) {
      var alg = String(
        transform === undefined || transform === null ? '' : transform,
      );
      if (!alg) alg = 'AES/ECB/PKCS5Padding';
      return {
        _alg: alg,
        _mode: 2,
        _key: [],
        _iv: [],
        _buf: [],
        init: function (mode, key, iv) {
          this._mode = mode === 1 ? 1 : 2;
          this._key = key ? (key.bytes || key) : [];
          this._iv = iv ? (iv.bytes || iv) : [];
          this._buf = [];
          return this;
        },
        // 流式累积：真正计算放到 doFinal 一次完成。
        // 每次跨语言往返约 1ms，逐块提交会让加密循环慢一个数量级。
        update: function (bytes) {
          var arr = _asArray(bytes);
          for (var i = 0; i < arr.length; i++) this._buf.push(arr[i] & 0xff);
          return [];
        },
        doFinal: function (bytes) {
          var all = this._buf.slice(0);
          if (bytes !== undefined && bytes !== null) {
            var extra = _asArray(bytes);
            for (var i = 0; i < extra.length; i++) all.push(extra[i] & 0xff);
          }
          this._buf = [];
          return _asArray(
            pkgCipherRun(this._alg, this._key, this._iv, all, this._mode === 1),
          );
        },
        getAlgorithm: function () { return this._alg; },
        getBlockSize: function () { return 16; },
        getIV: function () { return this._iv; }
      };
    }
  };

  // ---- java.lang.Thread ----
  // 书源只用 sleep 做节流；同步忙等与 Java 语义一致，且不占用 Dart 线程。
  var Thread = {
    sleep: function (ms) {
      var n = Number(ms === undefined ? 0 : ms);
      if (typeof pkgSleepMs === 'function') {
        // 走宿主真阻塞（dart:io sleep），与 JVM Thread.sleep 一致。
        // JS 忙等会烧满一个核，且阻塞期间引擎无法处理任何桥回调。
        pkgSleepMs(n);
        return;
      }
      var end = Date.now() + n;
      while (Date.now() < end) { /* 宿主桥不可用时的回落 */ }
    }
  };

  // ---- java.security.SecureRandom ----
  function SecureRandom() {
    this.nextBytes = function (arr) {
      for (var i = 0; i < arr.length; i++) {
        arr[i] = (Math.floor(Math.random() * 256) & 0xff) - 128;
      }
    };
    // generateSeed(n)：番茄正文的 DH 交换用它生成 IV
    this.generateSeed = function (n) {
      var out = [];
      var count = Number(n) || 0;
      for (var i = 0; i < count; i++) {
        out.push((Math.floor(Math.random() * 256) & 0xff) - 128);
      }
      return out;
    };
    this.nextInt = function (n) {
      var m = Number(n || 0);
      return m > 0 ? Math.floor(Math.random() * m) : 0;
    };
    this.nextLong = function () {
      return Math.floor(Math.random() * 0x7fffffff);
    };
  }
  SecureRandom.getInstanceStrong = function () { return new SecureRandom(); };

  // ---- android.util.Base64 ----
  // flags 一律忽略：书源用它只是为了拿标准 Base64 字符串。
  var AndroidBase64 = {
    DEFAULT: 0,
    NO_PADDING: 1,
    NO_WRAP: 2,
    CRLF: 4,
    URL_SAFE: 8,
    URL_SAFE_NO_PADDING: 9,
    encodeToString: function (bytes, flags) { return pkgBase64Encode(bytes); },
    encode: function (bytes, flags) { return strToBytes(pkgBase64Encode(bytes)); },
    decode: function (s, flags) { return _asArray(pkgBase64Decode(String(s))); },
    decodeToString: function (s, flags) {
      return bytesToStr(_asArray(pkgBase64Decode(String(s))));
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
  //
  // 把辅助方法挂到数组上，但设为**不可枚举**。
  //
  // 书源普遍用 `for (i in elements)` 遍历 Jsoup 结果（`for...in` 在 Rhino 下
  // 只枚举元素，因为上游 Elements 是 Java 对象）。若把 size/get/first/attr
  // 等直接赋成数组属性，`for...in` 会连这些函数一起遍历到：
  //   for (i in b) { b[i].attr('href') }   // b['size'] 是函数 → not a function
  // 用 defineProperty 隐藏后，枚举行为与上游一致。
  function _hideMethod(arr, name, fn) {
    Object.defineProperty(arr, name, {
      value: fn,
      enumerable: false,
      writable: true,
      configurable: true
    });
    return arr;
  }

  function wrapElement(id) {
    // 桥的标量结果会被引擎统一转成字符串（"-1" / "5"），
    // 必须按数字解析；id 从 1 起，<=0 表示「没有这个元素」。
    var elementId = (id === null || id === undefined)
        ? -1 : parseInt(String(id), 10);
    if (isNaN(elementId) || elementId <= 0) return null;
    id = elementId;
    return {
      // 跨对象传递 id（appendChild / replaceWith 需要读对方的元素 id）
      __elementId: id,
      text: function (v) {
        if (arguments.length > 0) { pkgJsoupSetText(id, v); return this; }
        return pkgJsoupText(id);
      },
      ownText: function () { return pkgJsoupOwnText(id); },
      attr: function (n, v) {
        if (arguments.length > 1) { pkgJsoupSetAttr(id, n, v); return this; }
        return pkgJsoupAttr(id, n);
      },
      // 对应 Jsoup Element.absUrl(key)：把属性解析成绝对地址
      absUrl: function (n) { return pkgJsoupAttr(id, 'abs:' + String(n)); },
      html: function (v) {
        if (arguments.length > 0) { pkgJsoupSetHtml(id, v); return this; }
        return pkgJsoupHtml(id);
      },
      outerHtml: function () { return pkgJsoupOuterHtml(id); },
      remove: function () { pkgJsoupRemove(id); return this; },
      select: function (css) {
        var ids = pkgJsoupSelect(id, css);
        return wrapElements(ids);
      },
      selectFirst: function (css) {
        var ids = _asArray(pkgJsoupSelect(id, css));
        return ids.length > 0 ? wrapElement(ids[0]) : null;
      },
      // ---- DOM 写操作（对应 Jsoup Element 链式 API）----
      appendChild: function (child) {
        if (child && child.__elementId) {
          pkgJsoupAppendChild(id, child.__elementId);
        }
        return this;
      },
      appendText: function (t) { pkgJsoupAppendText(id, t); return this; },
      replaceWith: function (other) {
        if (other && other.__elementId) {
          pkgJsoupReplaceWith(id, other.__elementId);
        }
        return this;
      },
      before: function (markup) { pkgJsoupBefore(id, markup); return this; },
      after: function (markup) { pkgJsoupAfter(id, markup); return this; },
      // DOM 导航：返回新 id，再包成同样的 Element / Elements 对象
      parent: function () { return wrapElement(pkgJsoupParent(id)); },
      children: function () {
        return wrapElements(pkgJsoupChildren(id));
      },
      nextElementSibling: function () {
        return wrapElement(pkgJsoupNextSibling(id));
      },
      previousElementSibling: function () {
        return wrapElement(pkgJsoupPrevSibling(id));
      },
      hasAttr: function (n) {
        // 桥把 bool 也序列化成字符串，两种形态都接受
        var v = pkgJsoupHasAttr(id, n);
        return v === true || String(v) === 'true';
      },
      id: function () { return pkgJsoupId(id); },
      className: function () { return pkgJsoupClassName(id); },
      tagName: function () { return pkgJsoupTagName(id); },
      data: function () { return pkgJsoupData(id); },
      val: function () { return pkgJsoupVal(id); }
    };
  }

  function wrapElements(ids) {
    var arr = [];
    var idList = _asArray(ids);
    for (var i = 0; i < idList.length; i++) {
      var e = wrapElement(idList[i]);
      if (e) arr.push(e);
    }
    _hideMethod(arr, 'size', function () { return arr.length; });
    _hideMethod(arr, 'get', function (i) { return arr[i]; });
    _hideMethod(arr, 'first', function () { return arr[0]; });
    _hideMethod(arr, 'last', function () { return arr[arr.length - 1]; });
    _hideMethod(arr, 'isEmpty', function () { return arr.length === 0; });
    // Elements.toArray()：书源常写
    // `.select(...).toArray().sort(...).map(...)`，缺少它整段规则报
    // "... .toArray is not a function"。
    // 返回纯数组（只有索引），后续 .sort/.map/.join 走原生方法。
    _hideMethod(arr, 'toArray', function () { return arr.slice(0); });
    // Elements 也有 attr()（取首个元素的属性），
    // 书源规则普遍写作 n.attr('href')，缺少它会抛 "not a function"。
    _hideMethod(arr, 'attr', function (name) {
      return arr.length > 0 ? arr[0].attr(name) : '';
    });
    _hideMethod(arr, 'text', function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].text());
      return t.join('');
    });
    _hideMethod(arr, 'eachText', function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].text());
      return t;
    });
    // Elements 层面的 html/outerHtml/remove/absUrl（Jsoup 原生 API）
    _hideMethod(arr, 'html', function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].html());
      return t.join('\\n');
    });
    _hideMethod(arr, 'outerHtml', function () {
      var t = [];
      for (var i = 0; i < arr.length; i++) t.push(arr[i].outerHtml());
      return t.join('\\n');
    });
    _hideMethod(arr, 'remove', function () {
      for (var i = 0; i < arr.length; i++) arr[i].remove();
      return arr;
    });
    // Elements.before / after：上游词典规则用它在每个命中元素前后插入 HTML
    _hideMethod(arr, 'before', function (markup) {
      for (var i = 0; i < arr.length; i++) arr[i].before(markup);
      return arr;
    });
    _hideMethod(arr, 'after', function (markup) {
      for (var i = 0; i < arr.length; i++) arr[i].after(markup);
      return arr;
    });
    _hideMethod(arr, 'absUrl', function (n) {
      return arr.length > 0 ? arr[0].absUrl(n) : '';
    });
    _hideMethod(arr, 'select', function (css) {
      var out = [];
      for (var i = 0; i < arr.length; i++) {
        var sub = arr[i].select(css);
        for (var j = 0; j < sub.length; j++) out.push(sub[j]);
      }
      // 返回带辅助方法的数组
      var res = [];
      for (var k = 0; k < out.length; k++) res.push(out[k]);
      _hideMethod(res, 'size', function () { return res.length; });
      _hideMethod(res, 'get', function (i) { return res[i]; });
      _hideMethod(res, 'first', function () { return res[0]; });
      _hideMethod(res, 'last', function () { return res[res.length - 1]; });
      _hideMethod(res, 'toArray', function () { return res.slice(0); });
      _hideMethod(res, 'attr', function (n) {
        return res.length > 0 ? res[0].attr(n) : '';
      });
      _hideMethod(res, 'text', function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].text());
        return t.join('');
      });
      _hideMethod(res, 'eachText', function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].text());
        return t;
      });
      _hideMethod(res, 'html', function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].html());
        return t.join('\\n');
      });
      _hideMethod(res, 'outerHtml', function () {
        var t = [];
        for (var i = 0; i < res.length; i++) t.push(res[i].outerHtml());
        return t.join('\\n');
      });
      _hideMethod(res, 'remove', function () {
        for (var i = 0; i < res.length; i++) res[i].remove();
        return res;
      });
      _hideMethod(res, 'before', function (markup) {
        for (var i = 0; i < res.length; i++) res[i].before(markup);
        return res;
      });
      _hideMethod(res, 'after', function (markup) {
        for (var i = 0; i < res.length; i++) res[i].after(markup);
        return res;
      });
      _hideMethod(res, 'absUrl', function (n) {
        return res.length > 0 ? res[0].absUrl(n) : '';
      });
      _hideMethod(res, 'select', function (c) {
        return arr.select.call(res, c);
      });
      return res;
    });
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

  // Jsoup Connection.Response：真正发一次同步 HTTP，而不是恒返回 200/空串。
  //
  // 书源用 Jsoup.connect(url).method(HEAD).timeout(...).execute() 做线路测速，
  // 之前恒返回 code=200 / body='' 让所有线路看起来都可用，判断完全失真。
  // pkgSyncHttp 返回 {code, body, b64, headers}，这里映射成 Jsoup 的响应对象。
  function jsoupResponse(req) {
    var result = {
      code: -1,
      body: '',
      headers: {},
      url: req && req._url ? req._url : '',
      time: 0
    };
    var url = result.url;
    if (url && typeof pkgSyncHttp === 'function') {
      try {
        var headers = {};
        if (req._headers) {
          for (var h in req._headers) {
            if (Object.prototype.hasOwnProperty.call(req._headers, h)) {
              headers[h] = String(req._headers[h]);
            }
          }
        }
        var cookieParts = [];
        if (req._cookies) {
          for (var c in req._cookies) {
            if (Object.prototype.hasOwnProperty.call(req._cookies, c)) {
              cookieParts.push(c + '=' + req._cookies[c]);
            }
          }
        }
        if (cookieParts.length) headers['Cookie'] = cookieParts.join('; ');

        var method = String(req._method || 'GET').toUpperCase();
        var formParts = [];
        if (req._data) {
          for (var k in req._data) {
            if (Object.prototype.hasOwnProperty.call(req._data, k)) {
              formParts.push(
                encodeURIComponent(k) + '=' + encodeURIComponent(req._data[k]));
            }
          }
        }
        var bodyB64 = '';
        if (formParts.length) {
          if (method === 'GET' || method === 'HEAD') {
            url += (url.indexOf('?') === -1 ? '?' : '&') + formParts.join('&');
          } else {
            var form = formParts.join('&'), bytes = [];
            for (var q = 0; q < form.length; q++) {
              bytes.push(form.charCodeAt(q) & 0xff);
            }
            bodyB64 = pkgBase64Encode(bytes);
            if (!headers['Content-Type'] && !headers['content-type']) {
              headers['Content-Type'] = 'application/x-www-form-urlencoded';
            }
          }
        }

        var started = Date.now();
        var raw = pkgSyncHttp(
          url,
          method,
          JSON.stringify(headers),
          bodyB64,
          JSON.stringify({ timeoutMs: Number(req._timeout) || 30000 })
        );
        result.time = Date.now() - started;
        var r = typeof raw === 'string' ? JSON.parse(raw) : raw;
        if (r && typeof r === 'object') {
          result.code = Number(r.code);
          result.body = String(r.body || '');
          result.headers = r.headers || {};
          result.url = url;
        }
      } catch (e) {
        // 请求失败保持 code=-1 / body=''，由调用方按失败处理
      }
    }

    function headerOf(name) {
      var lower = String(name).toLowerCase();
      for (var k in result.headers) {
        if (Object.prototype.hasOwnProperty.call(result.headers, k) &&
            String(k).toLowerCase() === lower) {
          return String(result.headers[k]);
        }
      }
      return '';
    }
    function contentTypeOf() {
      return headerOf('Content-Type') || 'text/html';
    }
    return {
      code: function () { return result.code; },
      statusCode: function () { return result.code; },
      statusMessage: function () {
        return (result.code >= 200 && result.code < 300) ? 'OK' : '';
      },
      body: function () { return result.body; },
      url: function () { return result.url; },
      header: headerOf,
      headers: function () { return result.headers; },
      charset: function () {
        var m = contentTypeOf().match(/charset\s*=\s*([^;\s]+)/i);
        return m ? m[1] : 'UTF-8';
      },
      contentType: function () { return contentTypeOf().split(';')[0]; },
      callTime: function () { return result.time; },
      parse: function () {
        var id = parseInt(String(pkgJsoupParse(result.body)), 10);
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
    // execute() 真正发请求并缓存；response() 复用该结果（Jsoup 语义：
    // 不重复请求），没有 execute 过时按需发一次。
    this._response = null;
    this.execute = function () {
      this._response = jsoupResponse(this);
      return this._response;
    };
    this.response = function () {
      return this._response || jsoupResponse(this);
    };
    this.get = function () { return this.execute().parse(); };
    this.post = function () {
      this.method('POST');
      return this.execute().parse();
    };
  }

  var Jsoup = {
    parse: function (htmlStr, baseUri) {
      // 对应 Jsoup.parse(html) / parse(html, baseUri)。
      // 书源大多不传 baseUri，此时用当前页面地址兜底——否则
      // attr("abs:href") 一律返回空，章节链接拼不出来。
      var base = (baseUri === undefined || baseUri === null || baseUri === '')
        ? (typeof __legadoUrl !== 'undefined' && __legadoUrl ? String(__legadoUrl) : '')
        : String(baseUri);
      var id = parseInt(String(pkgJsoupParse(String(htmlStr), base)), 10);
      return wrapElement(isNaN(id) ? -1 : id);
    },
    connect: function (url) {
      return new JsoupConnection(url);
    }
  };

  // ---- java.util.UUID ----
  // 番茄系 jsLib 的 FQ_uuid 用它生成请求 ID。
  function _uuidV4() {
    var hex = '0123456789abcdef';
    var s = '';
    for (var i = 0; i < 36; i++) {
      if (i === 8 || i === 13 || i === 18 || i === 23) s += '-';
      else if (i === 14) s += '4';
      else if (i === 19) s += hex.charAt(8 + Math.floor(Math.random() * 4));
      else s += hex.charAt(Math.floor(Math.random() * 16));
    }
    return s;
  }
  function UUID(a, b) {
    this._s = (a !== undefined && b === undefined) ? String(a) : _uuidV4();
    this.toString = function () { return this._s; };
    this.equals = function (o) { return String(o) === this._s; };
    this.hashCode = function () {
      var h = 0;
      for (var i = 0; i < this._s.length; i++) h = (h * 31 + this._s.charCodeAt(i)) | 0;
      return h;
    };
  }
  UUID.randomUUID = function () { return new UUID(_uuidV4()); };
  UUID.fromString = function (s) { return new UUID(String(s)); };

  // ---- java.io.ByteArrayInputStream ----
  function ByteArrayInputStream(bytes) {
    this._b = _asArray(bytes);
    this._p = 0;
    this.read = function () {
      return this._p < this._b.length ? (this._b[this._p++] & 0xff) : -1;
    };
    this.available = function () { return this._b.length - this._p; };
    this.skip = function (n) {
      this._p = Math.min(this._b.length, this._p + (Number(n) || 0));
      return 0;
    };
    this.close = function () {};
  }

  // ---- java.io.InputStreamReader / BufferedReader ----
  function InputStreamReader(is, charset) {
    var bytes = [];
    var b;
    while ((b = is.read()) !== -1) bytes.push(b);
    this._text = bytesToStr(bytes);
    this._pos = 0;
    this.read = function () {
      return this._pos < this._text.length ? this._text.charCodeAt(this._pos++) : -1;
    };
    this.close = function () {};
  }
  function BufferedReader(reader) {
    this._lines = String(reader._text === undefined ? '' : reader._text).split(/\r?\n/);
    this._i = 0;
    this.readLine = function () {
      return this._i < this._lines.length ? this._lines[this._i++] : null;
    };
    this.ready = function () { return this._i < this._lines.length; };
    this.close = function () {};
  }

  // ---- java.util.zip.ZipEntry / ZipInputStream / ZipOutputStream ----
  //
  // `cn.hutool.ZipUtil` 与书源解压逻辑会用到。JS 没有内置 zip，实际编解码
  // 走 Dart 的 archive 包（pkgZipDecode / pkgZipEncode），这里只实现 Java
  // 的流语义：putNextEntry → write → closeEntry。
  function ZipEntry(name) {
    this._name = String(name === undefined || name === null ? '' : name);
    this.getName = function () { return this._name; };
    this.toString = function () { return this._name; };
    this.isDirectory = function () { return /\/$/.test(this._name); };
  }

  function ZipInputStream(is) {
    var bytes = [];
    var b;
    while ((b = is.read()) !== -1) bytes.push(b);
    var entries = [];
    try {
      entries = JSON.parse(pkgZipDecode(bytes)) || [];
    } catch (e) {
      entries = [];
    }
    var idx = 0;
    var cur = null;
    var pos = 0;
    this.getNextEntry = function () {
      if (idx >= entries.length) {
        cur = null;
        return null;
      }
      var e = entries[idx++];
      cur = {
        name: String(e.name || ''),
        bytes: _asArray(pkgBase64Decode(String(e.b64 || ''))),
      };
      pos = 0;
      return new ZipEntry(cur.name);
    };
    this.read = function (buf, off, len) {
      if (!cur || pos >= cur.bytes.length) return -1;
      // 无参：读单个字节
      if (buf === undefined || buf === null) return cur.bytes[pos++] & 0xff;
      var start = Number(off || 0);
      var n = (len === undefined || len === null)
          ? (buf.length - start)
          : Number(len);
      var count = 0;
      while (count < n && pos < cur.bytes.length && start + count < buf.length) {
        buf[start + count] = cur.bytes[pos++];
        count++;
      }
      return count === 0 ? -1 : count;
    };
    this.available = function () {
      return cur ? (cur.bytes.length - pos) : 0;
    };
    this.closeEntry = function () { cur = null; pos = 0; };
    this.close = function () { cur = null; };
  }

  function ZipOutputStream(os) {
    var entries = [];
    var curName = '';
    var curBuf = null;
    this.putNextEntry = function (entry) {
      curName = (entry && entry.getName) ? entry.getName() : String(entry);
      curBuf = [];
    };
    this.write = function (b, off, len) {
      if (typeof b === 'number') {
        if (curBuf) curBuf.push(b & 0xff);
        return;
      }
      var arr = _asArray(b);
      var start = Number(off || 0);
      var n = (len === undefined || len === null) ? arr.length : Number(len);
      for (var i = start; i < start + n && i < arr.length; i++) {
        if (curBuf) curBuf.push(arr[i] & 0xff);
      }
    };
    this.closeEntry = function () {
      if (curBuf) {
        entries.push({ name: curName, b64: pkgBase64Encode(curBuf) });
      }
      curBuf = null;
    };
    this.setComment = function () {};
    this.setLevel = function () {};
    this.finish = function () {
      var packed = _asArray(pkgZipEncode(JSON.stringify(entries)));
      if (os && typeof os.write === 'function') os.write(packed, 0, packed.length);
    };
    this.close = function () {
      this.closeEntry();
      this.finish();
    };
  }

  // ---- javax.crypto.Mac（HMAC）----
  function Mac(algo) {
    var keyBytes = null;
    var chunks = [];
    this.init = function (k) {
      keyBytes = _asArray(k);
    };
    this.update = function (b) {
      var arr = _asArray(b);
      for (var i = 0; i < arr.length; i++) chunks.push(arr[i] & 0xff);
    };
    this.doFinal = function (input) {
      if (input !== undefined && input !== null) this.update(input);
      return _asArray(pkgHmac(String(algo), keyBytes || [], chunks));
    };
    this.reset = function () { chunks = []; };
  }
  Mac.getInstance = function (name) {
    return new Mac(String(name === undefined || name === null ? 'HmacMD5' : name));
  };

  // ---- java.nio.ByteBuffer ----
  function ByteBuffer(size) {
    var cap = Number(size) || 0;
    var arr = new Array(cap);
    for (var i = 0; i < cap; i++) arr[i] = 0;
    var pos = 0;
    var lim = cap;
    this.capacity = function () { return cap; };
    this.position = function (p) {
      if (p === undefined) return pos;
      pos = Number(p);
      return this;
    };
    this.limit = function (l) {
      if (l === undefined) return lim;
      lim = Number(l);
      return this;
    };
    this.flip = function () { lim = pos; pos = 0; return this; };
    this.clear = function () { pos = 0; lim = cap; return this; };
    this.remaining = function () { return lim - pos; };
    this.hasRemaining = function () { return pos < lim; };
    this.put = function (b) {
      if (typeof b === 'number') {
        arr[pos++] = b & 0xff;
        return this;
      }
      var src = _asArray(b);
      for (var i = 0; i < src.length; i++) arr[pos++] = src[i] & 0xff;
      return this;
    };
    this.get = function (out) {
      if (out === undefined) return arr[pos++] & 0xff;
      var dst = _asArray(out);
      for (var i = 0; i < dst.length && pos < lim; i++) dst[i] = arr[pos++] & 0xff;
      return this;
    };
    this.array = function () { return arr.slice(0); };
  }
  ByteBuffer.allocate = function (n) { return new ByteBuffer(n); };
  ByteBuffer.wrap = function (arr) {
    var src = _asArray(arr);
    var bb = new ByteBuffer(src.length);
    bb.put(src);
    bb.flip();
    return bb;
  };

  // ---- java.util.Date ----
  function JavaDate(millis) {
    var m = Number(
      millis === undefined || millis === null ? Date.now() : millis,
    );
    this.getTime = function () { return m; };
    this.setTime = function (t) { m = Number(t); };
    this.toString = function () { return String(m); };
    this.valueOf = function () { return m; };
  }

  // ---- java.text.SimpleDateFormat ----
  // 真正的格式化在 Dart（pkgDateFormat / pkgDateParse），保证与 Java 的
  // 补零/时区语义一致，不依赖 JS Date 的 locale 行为。
  function SimpleDateFormat(pattern) {
    var p = String(pattern === undefined || pattern === null ? '' : pattern);
    this.format = function (d) {
      var ms = (d && typeof d.getTime === 'function')
          ? d.getTime()
          : Number(d || 0);
      return pkgDateFormat(ms, p);
    };
    this.parse = function (s) {
      return new JavaDate(pkgDateParse(String(s), p));
    };
    this.toPattern = function () { return p; };
  }

  // ---- java.math.BigDecimal ----
  // 真正的运算在 Dart（pkgDecimal，BigInt 定点），保证任意精度与 Java 的
  // scale 语义；这里只保存十进制字符串并转发。
  function _bdStr(v) {
    if (v && typeof v === 'object' && typeof v._s === 'string') return v._s;
    if (typeof v === 'string') return v;
    if (typeof v === 'number') return String(v);
    return '0';
  }

  function BigDecimal(v) {
    this._s = _bdStr(v);
    this.add = function (o) {
      return new BigDecimal(pkgDecimal('add', this._s, _bdStr(o), 0));
    };
    this.subtract = function (o) {
      return new BigDecimal(pkgDecimal('sub', this._s, _bdStr(o), 0));
    };
    this.multiply = function (o) {
      return new BigDecimal(pkgDecimal('mul', this._s, _bdStr(o), 0));
    };
    // divide(o[, scale])：Java 的 scale 决定结果小数位
    this.divide = function (o, scale, mode) {
      var sc = Number(scale === undefined || scale === null ? 0 : scale);
      return new BigDecimal(pkgDecimal('div', this._s, _bdStr(o), sc));
    };
    this.setScale = function (s, mode) {
      return new BigDecimal(pkgDecimal('scale', this._s, '0', Number(s)));
    };
    this.stripTrailingZeros = function () {
      var t = this._s;
      if (t.indexOf('.') >= 0) {
        t = t.replace(/0+\$/, '').replace(/\.\$/, '');
      }
      return new BigDecimal(t);
    };
    this.abs = function () {
      return new BigDecimal(this._s.replace(/^-/, ''));
    };
    this.negate = function () {
      return new BigDecimal(
        this._s.indexOf('-') === 0 ? this._s.substring(1) : '-' + this._s,
      );
    };
    this.compareTo = function (o) {
      return parseInt(pkgDecimal('cmp', this._s, _bdStr(o), 0), 10);
    };
    this.equals = function (o) { return this.compareTo(o) === 0; };
    this.intValue = function () { return parseInt(this._s, 10) || 0; };
    this.longValue = function () { return parseInt(this._s, 10) || 0; };
    this.doubleValue = function () { return parseFloat(this._s); };
    this.floatValue = function () { return parseFloat(this._s); };
    this.toPlainString = function () { return this._s; };
    this.toString = function () { return this._s; };
    this.valueOf = function () { return parseFloat(this._s); };
  }
  BigDecimal.valueOf = function (n) { return new BigDecimal(n); };
  BigDecimal.ZERO = new BigDecimal('0');
  BigDecimal.ONE = new BigDecimal('1');
  BigDecimal.TEN = new BigDecimal('10');

  // ---- java.util.zip.GZIPInputStream / GZIPOutputStream ----
  function GZIPInputStream(is) {
    var bytes = [];
    var b;
    while ((b = is.read()) !== -1) bytes.push(b);
    this._out = new ByteArrayInputStream(_asArray(pkgGunzip(bytes)));
    this.read = function () { return this._out.read(); };
    this.available = function () { return this._out.available(); };
    this.close = function () {};
  }
  function GZIPOutputStream(os) {
    this._buf = [];
    this.write = function (b, off, len) {
      if (typeof b === 'number') { this._buf.push(b & 0xff); return; }
      var arr = _asArray(b);
      var start = Number(off || 0);
      var count = (len === undefined || len === null) ? arr.length : Number(len);
      for (var i = start; i < start + count && i < arr.length; i++) {
        this._buf.push(arr[i] & 0xff);
      }
    };
    this.finish = function () {
      var gz = _asArray(pkgGzip(this._buf));
      if (os && typeof os.write === 'function') os.write(gz, 0, gz.length);
    };
    this.close = function () { this.finish(); };
  }

  // ---- java.util.HashMap / ArrayList ----
  function HashMap() {
    this._m = {};
    this.put = function (k, v) { this._m[String(k)] = v; return v; };
    this.get = function (k) {
      var key = String(k);
      return Object.prototype.hasOwnProperty.call(this._m, key) ? this._m[key] : null;
    };
    this.getOrDefault = function (k, d) {
      var v = this.get(k);
      return v === null ? d : v;
    };
    this.containsKey = function (k) {
      return Object.prototype.hasOwnProperty.call(this._m, String(k));
    };
    this.putAll = function (o) {
      var src = o && o._m ? o._m : o;
      for (var k in src) {
        if (Object.prototype.hasOwnProperty.call(src, k)) this._m[k] = src[k];
      }
    };
    this.remove = function (k) { delete this._m[String(k)]; };
    this.size = function () { return Object.keys(this._m).length; };
    this.isEmpty = function () { return Object.keys(this._m).length === 0; };
    this.keySet = function () { return Object.keys(this._m); };
    this.values = function () {
      var s = this;
      return Object.keys(this._m).map(function (k) { return s._m[k]; });
    };
    this.toString = function () { return JSON.stringify(this._m); };
  }
  function ArrayList(init) {
    this._a = _asArray(init || []);
    this.add = function (v) { this._a.push(v); return true; };
    this.get = function (i) { return this._a[Number(i)]; };
    this.set = function (i, v) { this._a[Number(i)] = v; return v; };
    this.size = function () { return this._a.length; };
    this.isEmpty = function () { return this._a.length === 0; };
    this.toArray = function () { return this._a.slice(0); };
    this.remove = function (i) { this._a.splice(Number(i), 1); };
    this.clear = function () { this._a = []; };
    this.contains = function (v) { return this._a.indexOf(v) >= 0; };
    this.toString = function () { return JSON.stringify(this._a); };
  }

  // ---- java.net.URL（仅解析语义；openStream 需要同步 HTTP，不支持） ----
  function JavaURL(spec) {
    var s = String(spec === undefined || spec === null ? '' : spec);
    var m = /^([a-zA-Z][\w+.-]*):\/\/([^\/?#:]*)(?::(\d+))?([^?#]*)(?:\?([^#]*))?(?:#(.*))?$/.exec(s);
    this._protocol = m ? m[1] : '';
    this._host = m ? m[2] : '';
    this._port = m && m[3] ? parseInt(m[3], 10) : -1;
    this._path = m ? (m[4] || '') : '';
    this._query = m && m[5] !== undefined ? m[5] : null;
    this.toString = function () { return s; };
    this.toExternalForm = function () { return s; };
    this.getProtocol = function () { return this._protocol; };
    this.getHost = function () { return this._host; };
    this.getPort = function () { return this._port; };
    this.getPath = function () { return this._path; };
    this.getQuery = function () { return this._query; };
    this.getAuthority = function () {
      return this._port > 0 ? this._host + ':' + this._port : this._host;
    };
    this.getDefaultPort = function () { return this._protocol === 'https' ? 443 : 80; };
    // 上游是同步阻塞 HTTP：openConnection() → 设 method/header → 写 body
    // → getResponseCode()/getInputStream()。本端 HTTP 全走异步桥，无法在
    // 这条同步调用链里返回真实响应（番茄系 FQ_hpost 就卡在这里）。
    // 这里给出可读的错误，而不是 "openConnection is not a function"。
    this.openConnection = function () {
      if (typeof pkgSyncHttp !== 'function') {
        throw new Error(
          'Packages.java.net.URL.openConnection 需要同步 HTTP，'
          + '但原生库 legava_http 未加载',
        );
      }
      var conn = {
        _url: s,
        _method: 'GET',
        _headers: {},
        _body: null,
        _resp: null,
        _connectTimeout: 0,
        _readTimeout: 0
      };
      conn.setRequestMethod = function (m) { this._method = String(m); };
      conn.setRequestProperty = function (k, v) {
        this._headers[String(k)] = String(v);
      };
      conn.addRequestProperty = conn.setRequestProperty;
      conn.setDoOutput = function () {};
      conn.setDoInput = function () {};
      conn.setConnectTimeout = function (ms) {
        this._connectTimeout = Number(ms) || 0;
      };
      conn.setReadTimeout = function (ms) {
        this._readTimeout = Number(ms) || 0;
      };
      conn.setUseCaches = function () {};
      conn.getOutputStream = function () {
        var chunks = [];
        var owner = this;
        return {
          write: function (b, off, len) {
            if (typeof b === 'number') { chunks.push(b & 0xff); return; }
            var arr = _asArray(b);
            var start = Number(off || 0);
            var n = (len === undefined || len === null)
              ? arr.length
              : Number(len);
            for (var i = start; i < start + n && i < arr.length; i++) {
              chunks.push(arr[i] & 0xff);
            }
          },
          flush: function () {},
          close: function () { owner._body = chunks; }
        };
      };
      // 首次取值时同步发请求，之后复用（对应上游 getResponseCode 的语义）
      conn._send = function () {
        if (this._resp) return this._resp;
        var payload = (this._body && this._body.length)
          ? pkgBase64Encode(this._body)
          : '';
        // 上游把 proxy 从 headerMap 里摘掉单独处理；超时则来自
        // setConnectTimeout / setReadTimeout（Rhino 直接作用在连接上）
        var opt = {};
        var proxy = this._headers['proxy'] || this._headers['Proxy'];
        if (proxy) {
          opt.proxy = String(proxy);
          delete this._headers['proxy'];
          delete this._headers['Proxy'];
        }
        var total = (this._connectTimeout || 0) + (this._readTimeout || 0);
        if (total > 0) opt.timeoutMs = total;
        var raw = pkgSyncHttp(
          this._url,
          this._method,
          JSON.stringify(this._headers),
          payload,
          JSON.stringify(opt)
        );
        var parsed = raw;
        if (typeof raw === 'string') {
          try { parsed = JSON.parse(raw); } catch (e) { parsed = null; }
        }
        this._resp = parsed || { code: -1, body: '' };
        return this._resp;
      };
      conn.getResponseCode = function () { return this._send().code; };
      conn.getInputStream = function () {
        var r = this._send();
        // 优先用原始字节：书源要按 Content-Encoding 走 GZIPInputStream
        var bytes = r.b64
          ? _asArray(pkgBase64Decode(r.b64))
          : strToBytes(String(r.body || ''));
        return new ByteArrayInputStream(bytes);
      };
      conn.getErrorStream = function () {
        // 上游 HttpURLConnection 的 errorStream 就是响应正文（4xx/5xx 时）。
        // 番茄 FQ_hget 就是 `code>=400 ? getErrorStream() : getInputStream()`，
        // 返回 null 会让错误正文丢失，只能看到 "HTTP 4xx" 而查不出原因。
        var r = this._send();
        if (r.code < 400) return null;
        var bytes = r.b64
          ? _asArray(pkgBase64Decode(r.b64))
          : strToBytes(String(r.body || ''));
        return new ByteArrayInputStream(bytes);
      };
      conn.getHeaderField = function (name) {
        var r = this._send();
        var h = r.headers || {};
        var k = String(name === undefined || name === null ? '' : name)
          .toLowerCase();
        return Object.prototype.hasOwnProperty.call(h, k) ? h[k] : null;
      };
      conn.disconnect = function () {};
      return conn;
    };
    this.openStream = function () {
      throw new Error(
        'Packages.java.net.URL.openStream 需要同步 HTTP，本端不支持；'
        + '请改用 java.ajax',
      );
    };
  }

  // ---- cn.hutool 常用静态工具 ----
  // 只依赖本层已有的 pkgDigest / strToBytes，不能引用 java_bindings 的
  // md5Encode 等（那是另一个作用域的 java.* 方法）。
  function _pkgHex(bytes) {
    var arr = _asArray(bytes);
    var s = '';
    for (var i = 0; i < arr.length; i++) {
      var b = arr[i] & 0xff;
      s += (b < 16 ? '0' : '') + b.toString(16);
    }
    return s;
  }
  var HutoolDigestUtil = {
    md5Hex: function (s) { return _pkgHex(pkgDigest('MD5', strToBytes(String(s)))); },
    sha1Hex: function (s) { return _pkgHex(pkgDigest('SHA-1', strToBytes(String(s)))); },
    sha256Hex: function (s) { return _pkgHex(pkgDigest('SHA-256', strToBytes(String(s)))); },
    md5: function (s) { return HutoolDigestUtil.md5Hex(s); }
  };
  var HutoolHexUtil = {
    encodeHexStr: function (a) { return _pkgHex(a); },
    decodeHex: function (hex) {
      var s = String(hex === undefined || hex === null ? '' : hex)
        .replace(/[^0-9a-fA-F]/g, '');
      if (s.length % 2 === 1) s = '0' + s;
      var out = [];
      for (var i = 0; i < s.length; i += 2) {
        var v = parseInt(s.substr(i, 2), 16);
        out.push(v > 127 ? v - 256 : v);
      }
      return out;
    },
    toHex: function (b) { return HutoolHexUtil.encodeHexStr([b]); }
  };

  // ---- Rhino 兼容：JavaImporter / importPackage ----
  //
  // Rhino 支持 `var ji = new JavaImporter(); ji.importPackage(Packages.okhttp3);
  // with(ji) { new OkHttpClient() }`（阅文集团等书源就是这么写的）。
  // QuickJS 没有这套机制，这里用一个普通对象模拟：importPackage 把该包下
  // **已登记**的类拷成对象属性，`with(ji)` 内部就能按短名找到；
  // 找不到的名字自然回落到全局作用域。
  function JavaImporter() {
    var target = {};
    // Rhino 的 importPackage 支持一次传多个包：
    // `importPackage(Packages.java.io, Packages.android.graphics)`。
    // 只处理第一个参数会让第二个包里的类（ByteArrayOutputStream 等）
    // 在 with(Magua) 里报 ReferenceError。
    target.importPackage = function () {
      for (var a = 0; a < arguments.length; a++) {
        var pkg = arguments[a];
        var path = pkg && pkg.__legadoPath ? String(pkg.__legadoPath) : '';
        if (!path) continue;
        var prefix = path + '.';
        for (var name in JavaClasses) {
          if (
            Object.prototype.hasOwnProperty.call(JavaClasses, name) &&
            name.indexOf(prefix) === 0 &&
            name.indexOf('.', prefix.length) < 0
          ) {
            target[name.slice(prefix.length)] = JavaClasses[name];
          }
        }
      }
      return target;
    };
    target.importClass = function (cls) {
      if (cls && cls.__legadoClassName) {
        target[String(cls.__legadoClassName)] = cls;
      }
      return target;
    };
    // `new JavaImporter(Packages.javax.crypto.Mac, ...)` 传的是**类对象**，
    // 上游 Rhino 会按 importClass 语义取短名；此前一律当包处理，
    // 导致 with(aly) { Mac... } 抛 ReferenceError。
    for (var i = 0; i < arguments.length; i++) {
      var arg = arguments[i];
      // 必须先判包：makePackageProxy 对任意属性都返回子代理，
      // 所以包对象读 `__legadoClassName` 也会得到一个 truthy 的 Proxy；
      // 若先按类处理，接着 String(proxy) 会抛
      // "Packages.x.__legadoClassName.toString 未实现"。
      // `__legadoPath` 是包代理的特判字段，类对象上没有，可据此区分。
      if (arg && typeof arg.__legadoPath === 'string') {
        target.importPackage(arg);
      } else if (arg && arg.__legadoClassName) {
        target.importClass(arg);
      }
    }
    return target;
  }

  // ---- okhttp3（最小可用子集）----
  //
  // 书源写法：
  //   new OkHttpClient().newCall(
  //     new Request.Builder().url(u).get().addHeader(k, v).build()
  //   ).execute().body().bytes()
  // 底层复用 pkgSyncHttp（同一套 Rust 同步栈，Cookie/代理/UA 行为一致）。
  function OkHttpResponse(r) {
    var headers = r.headers || {};
    var headerOf = function (name) {
      if (headers[name] !== undefined) return headers[name];
      var lower = String(name).toLowerCase();
      for (var k in headers) {
        if (String(k).toLowerCase() === lower) return headers[k];
      }
      return null;
    };
    this.code = function () { return r.code; };
    this.isSuccessful = function () { return r.code >= 200 && r.code < 300; };
    this.message = function () { return r.error ? String(r.error) : ''; };
    this.header = headerOf;
    this.headers = function () {
      return { get: headerOf, values: function () { return []; } };
    };
    this.body = function () {
      return {
        bytes: function () { return _asArray(pkgBase64Decode(r.b64 || '')); },
        string: function () { return r.body || ''; },
        contentLength: function () { return (r.b64 || '').length; },
        close: function () {}
      };
    };
    this.close = function () {};
  }

  function OkHttpClient() {
    this.newCall = function (request) {
      return {
        execute: function () {
          var spec = request || {};
          var raw = pkgSyncHttp(
            spec._url || '',
            spec._method || 'GET',
            JSON.stringify(spec._headers || {}),
            spec._bodyB64 || '',
            spec._timeoutMs ? JSON.stringify({ timeoutMs: spec._timeoutMs }) : ''
          );
          return new OkHttpResponse(JSON.parse(String(raw)));
        }
      };
    };
  }

  function OkHttpRequestBody(b64) {
    this._b64 = b64 || '';
  }
  OkHttpRequestBody.create = function (mediaType, content) {
    var b64 = '';
    try {
      b64 = typeof content === 'string'
        ? pkgBase64Encode(strToBytes(content))
        : pkgBase64Encode(content);
    } catch (e) {
      b64 = '';
    }
    return new OkHttpRequestBody(b64);
  };

  function OkHttpMediaType(s) {
    this._s = String(s);
  }
  OkHttpMediaType.parse = function (s) { return new OkHttpMediaType(s); };
  OkHttpMediaType.prototype.toString = function () { return this._s; };

  function OkHttpRequestBuilder() {
    var url = '';
    var method = 'GET';
    var headers = {};
    var bodyB64 = '';
    var timeoutMs = 0;
    this.url = function (u) { url = String(u); return this; };
    this.get = function () { method = 'GET'; return this; };
    this.post = function (body) {
      method = 'POST';
      bodyB64 = body && body._b64 ? body._b64 : '';
      return this;
    };
    this.put = function (body) {
      method = 'PUT';
      bodyB64 = body && body._b64 ? body._b64 : '';
      return this;
    };
    this.delete = function () { method = 'DELETE'; return this; };
    this.head = function () { method = 'HEAD'; return this; };
    this.addHeader = function (k, v) {
      headers[String(k)] = String(v);
      return this;
    };
    this.header = this.addHeader;
    this.removeHeader = function (k) {
      delete headers[String(k)];
      return this;
    };
    this.timeout = function (d) {
      timeoutMs = Math.round(Number(d) * 1000) || 0;
      return this;
    };
    this.build = function () {
      return {
        _url: url,
        _method: method,
        _headers: headers,
        _bodyB64: bodyB64,
        _timeoutMs: timeoutMs
      };
    };
  }
  function OkHttpRequest() {}
  OkHttpRequest.Builder = OkHttpRequestBuilder;

  // ---- android.text.TextUtils ----
  var TextUtils = {
    isEmpty: function (s) {
      return s === null || s === undefined || String(s).length === 0;
    },
    equals: function (a, b) { return String(a) === String(b); },
    join: function (delimiter, items) {
      if (!items) return '';
      var arr = [];
      for (var i = 0; i < items.length; i++) arr.push(String(items[i]));
      return arr.join(String(delimiter));
    }
  };

  // ---- java.util.concurrent.locks.LockSupport ----
  // 书源用它做反爬延迟；上游是阻塞 JS 线程，这里保持一致（同步 sleep）。
  var LockSupport = {
    parkNanos: function (nanos) {
      var ms = Math.round(Number(nanos) / 1000000);
      if (ms > 0) pkgSleepMs(ms);
    },
    parkUntil: function (deadline) {
      var ms = Number(deadline) - Date.now();
      if (ms > 0) pkgSleepMs(Math.round(ms));
    },
    park: function () {}
  };

  // ---- javax.xml.bind.DatatypeConverter ----
  // 上游内置 httpTTS.json（阿里云 NLS 登录）把它放进 JavaImporter；
  // 书源主要用 printHexBinary / printBase64Binary / parse*Binary。
  var DatatypeConverter = {
    printHexBinary: function (bytes) {
      return _asArray(bytes).map(function (b) {
        return ('0' + ((b & 0xff).toString(16))).slice(-2);
      }).join('').toUpperCase();
    },
    parseHexBinary: function (s) {
      var hex = String(s).replace(/[\s-]/g, '');
      var out = [];
      for (var i = 0; i + 1 < hex.length; i += 2) {
        out.push(parseInt(hex.substr(i, 2), 16) & 0xff);
      }
      return out;
    },
    printBase64Binary: function (bytes) {
      return Base64.getEncoder().encodeToString(_asArray(bytes));
    },
    parseBase64Binary: function (s) {
      return Base64.getDecoder().decode(String(s));
    },
    printString: function (s) { return String(s); },
    parseString: function (s) { return String(s); }
  };

  // ---- java.lang.StringBuilder ----
  function JavaStringBuilder(initial) {
    this._s = (initial === undefined || initial === null) ? '' : String(initial);
    this.append = function (v) {
      this._s += (v === undefined || v === null) ? 'null' : String(v);
      return this;
    };
    this.insert = function (i, v) {
      this._s = this._s.slice(0, i) + String(v) + this._s.slice(i);
      return this;
    };
    this.delete = function (a, b) {
      this._s = this._s.slice(0, a) + this._s.slice(b);
      return this;
    };
    this.deleteCharAt = function (i) {
      this._s = this._s.slice(0, i) + this._s.slice(i + 1);
      return this;
    };
    this.reverse = function () {
      this._s = this._s.split('').reverse().join('');
      return this;
    };
    this.length = function () { return this._s.length; };
    this.setLength = function (n) { this._s = this._s.slice(0, n); };
    this.charAt = function (i) { return this._s.charAt(i); };
    this.indexOf = function (s) { return this._s.indexOf(String(s)); };
    this.toString = function () { return this._s; };
  }

  // ---- java.nio.charset.StandardCharsets ----
  // 书源常写 String(x).getBytes(StandardCharsets.UTF_8)；JavaString.getBytes
  // 接受字符串或 {name()} 形态的 charset 对象，这里按后者提供。
  function _charset(name) {
    return { name: function () { return name; }, toString: function () { return name; } };
  }
  var StandardCharsets = {
    UTF_8: _charset('UTF-8'),
    US_ASCII: _charset('US-ASCII'),
    ISO_8859_1: _charset('ISO-8859-1'),
    UTF_16: _charset('UTF-16'),
    UTF_16BE: _charset('UTF-16BE'),
    UTF_16LE: _charset('UTF-16LE')
  };

  // ---- java.util.regex.Pattern / Matcher ----
  // Rhino 里 Pattern.compile(re, flags).matcher(s) 返回 Matcher；
  // 用 JS RegExp 实现常用的 find/group/matches/replaceAll。
  function JavaMatcher(re, input) {
    this._re = new RegExp(re.source, re.flags.indexOf('g') >= 0 ? re.flags : re.flags + 'g');
    this._s = String(input);
    this._m = null;
    this._pos = 0;
    this.find = function () {
      this._re.lastIndex = this._pos;
      this._m = this._re.exec(this._s);
      if (!this._m) return false;
      this._pos = this._m.index + (this._m[0].length || 1);
      return true;
    };
    this.matches = function () {
      var full = new RegExp('^(?:' + re.source + ')$', re.flags.replace('g', ''));
      this._m = full.exec(this._s);
      return this._m !== null;
    };
    this.group = function (i) {
      if (!this._m) return null;
      if (i === undefined || i === 0) return this._m[0];
      return this._m[i] === undefined ? null : this._m[i];
    };
    this.groupCount = function () {
      return this._m ? Math.max(0, this._m.length - 1) : 0;
    };
    this.start = function () { return this._m ? this._m.index : -1; };
    this.end = function () { return this._m ? this._m.index + this._m[0].length : -1; };
    this.replaceAll = function (rep) {
      return this._s.replace(new RegExp(re.source, re.flags.replace('g', '') + 'g'), rep);
    };
    this.replaceFirst = function (rep) {
      return this._s.replace(new RegExp(re.source, re.flags.replace('g', '')), rep);
    };
    this.reset = function () { this._pos = 0; this._m = null; return this; };
  }
  var JavaPattern = {
    compile: function (regex, flags) {
      var f = '';
      if (flags !== undefined && flags !== null) {
        var n = Number(flags) || 0;
        if (n & 0x02) f += 'i'; // CASE_INSENSITIVE
        if (n & 0x20) f += 'm'; // MULTILINE
        if (n & 0x08) f += 's'; // DOTALL
      }
      var re = new RegExp(String(regex), f);
      return { matcher: function (input) { return new JavaMatcher(re, input); } };
    },
    CASE_INSENSITIVE: 0x02,
    MULTILINE: 0x20,
    DOTALL: 0x08,
    quote: function (s) {
      return String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    }
  };

  // ---- java.util.Calendar ----
  // 只提供书源常用的取字段/加减，时区逻辑沿用本地时间（与上游默认一致）。
  var JavaCalendar = {
    YEAR: 1, MONTH: 2, DAY_OF_MONTH: 5, HOUR_OF_DAY: 11,
    MINUTE: 12, SECOND: 13, MILLISECOND: 14, DAY_OF_WEEK: 7,
    getInstance: function () {
      var d = new Date();
      return {
        _d: d,
        get: function (field) {
          switch (field) {
            case 1: return d.getFullYear();
            case 2: return d.getMonth();
            case 5: return d.getDate();
            case 7: return d.getDay() + 1;
            case 11: return d.getHours();
            case 12: return d.getMinutes();
            case 13: return d.getSeconds();
            case 14: return d.getMilliseconds();
            default: return 0;
          }
        },
        add: function (field, amount) {
          var a = Number(amount) || 0;
          switch (field) {
            case 1: d.setFullYear(d.getFullYear() + a); break;
            case 2: d.setMonth(d.getMonth() + a); break;
            case 5: d.setDate(d.getDate() + a); break;
            case 11: d.setHours(d.getHours() + a); break;
            case 12: d.setMinutes(d.getMinutes() + a); break;
            case 13: d.setSeconds(d.getSeconds() + a); break;
          }
          return this;
        },
        getTimeInMillis: function () { return d.getTime(); },
        setTimeInMillis: function (ms) { d.setTime(Number(ms)); },
        getTime: function () { return d; },
        toString: function () { return d.toString(); }
      };
    }
  };

  // ---- com.jayway.jsonpath 兼容层 ----
  // 上游内置 coverRule.json / dictRules.json 用 JsonPath.read / parse / using
  // 读接口 JSON；这里实现 Jayway 路径语法的常用子集（属性、数组下标、
  // 通配符、递归下降），不依赖任何外部库，三端一致。
  function _jpRoot(input) {
    if (typeof input === 'string') {
      try { return JSON.parse(input); } catch (e) { return null; }
    }
    return input;
  }

  function _jpHas(obj, key) {
    return obj !== null && typeof obj === 'object' &&
      Object.prototype.hasOwnProperty.call(obj, key);
  }

  function _jpIsArray(v) {
    return Object.prototype.toString.call(v) === '[object Array]';
  }

  // Jayway 的 JSONArray.toString() 是 JSON 形式（空数组为 "[]"）。
  // 上游词典规则用 `rr.read('$.data.story[*]') != '[]'` 判空，
  // JS 数组默认 toString 是空串，必须覆盖才能保持语义；同时保留
  // length / 索引 / Array.from / for-of 等原生数组能力。
  function _jpArray(values) {
    var arr = values.slice(0);
    Object.defineProperty(arr, 'toString', {
      value: function () { return JSON.stringify(this); },
      enumerable: false, configurable: true, writable: true
    });
    return arr;
  }

  function _jpTokens(path) {
    var p = String(path);
    if (p.charAt(0) === '$') p = p.substring(1);
    var tokens = [];
    var i = 0;
    while (i < p.length) {
      var ch = p.charAt(i);
      if (ch === '.') {
        if (p.charAt(i + 1) === '.') { tokens.push({ deep: true }); i += 2; }
        else i += 1;
        continue;
      }
      if (ch === '[') {
        var end = p.indexOf(']', i);
        if (end < 0) { tokens.push({ name: p.substring(i + 1) }); break; }
        var raw = p.substring(i + 1, end).replace(/^['"]|['"]$/g, '');
        if (raw === '*') tokens.push({ any: true });
        else if (/^[0-9]+$/.test(raw)) tokens.push({ index: Number(raw) });
        else tokens.push({ name: raw });
        i = end + 1;
        continue;
      }
      var start = i;
      while (i < p.length && p.charAt(i) !== '.' && p.charAt(i) !== '[') i += 1;
      if (i > start) tokens.push({ name: p.substring(start, i) });
    }
    return tokens;
  }

  function _jpRead(root, path) {
    var tokens = _jpTokens(path);
    var current = [root];
    var multi = false;
    for (var t = 0; t < tokens.length; t++) {
      var tok = tokens[t];
      var next = [];
      if (tok.deep) {
        var expanded = [];
        var stack = current.slice(0);
        while (stack.length) {
          var node = stack.pop();
          expanded.push(node);
          if (node !== null && typeof node === 'object') {
            for (var key in node) {
              if (_jpHas(node, key) && node[key] !== null &&
                  typeof node[key] === 'object') stack.push(node[key]);
            }
          }
        }
        current = expanded;
        multi = true;
        continue;
      }
      for (var c = 0; c < current.length; c++) {
        var obj = current[c];
        if (obj === null || obj === undefined) continue;
        if (tok.name !== undefined) {
          if (_jpHas(obj, tok.name)) next.push(obj[tok.name]);
        } else if (tok.index !== undefined) {
          if (_jpIsArray(obj) && tok.index < obj.length) next.push(obj[tok.index]);
        } else if (tok.any) {
          if (_jpIsArray(obj)) {
            for (var a = 0; a < obj.length; a++) next.push(obj[a]);
          } else if (typeof obj === 'object') {
            for (var k in obj) if (_jpHas(obj, k)) next.push(obj[k]);
          }
        }
      }
      if (tok.any) multi = true;
      current = next;
    }
    if (multi) return _jpArray(current);
    return current.length > 0 ? current[0] : null;
  }

  function _jpContext(root) {
    return {
      read: function (path) { return _jpRead(root, path); },
      json: function () { return root; }
    };
  }

  var JsonPath = {
    read: function (json, path) { return _jpRead(_jpRoot(json), path); },
    parse: function (json) { return _jpContext(_jpRoot(json)); },
    using: function (config) {
      return {
        parse: function (json) { return _jpContext(_jpRoot(json)); }
      };
    }
  };

  var JsonPathConfiguration = {
    builder: function () {
      return {
        options: function () { return this; },
        build: function () { return {}; }
      };
    }
  };

  var JsonPathOption = {
    SUPPRESS_EXCEPTIONS: 'SUPPRESS_EXCEPTIONS',
    DEFAULT_PATH_LEAF_TO_NULL: 'DEFAULT_PATH_LEAF_TO_NULL',
    ALWAYS_RETURN_LIST: 'ALWAYS_RETURN_LIST'
  };

  // org.jsoup.nodes.Element / org.jsoup.select.Elements 构造器。
  // `new Element("h3")` 返回一个 wrapElement 对象；JS 的 new 在构造函数
  // 返回对象时以该对象为结果，因此链式 appendChild/attr/text 都可用。
  function JsoupElementCtor(tag) {
    return wrapElement(pkgJsoupCreate(tag === undefined ? 'div' : String(tag)));
  }
  function JsoupElementsCtor(ids) {
    return wrapElements(ids === undefined ? [] : ids);
  }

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
    'java.util.UUID': UUID,
    'java.util.HashMap': HashMap,
    'java.util.ArrayList': ArrayList,
    'java.util.zip.Inflater': Inflater,
    'java.util.zip.ZipEntry': ZipEntry,
    'java.util.zip.ZipInputStream': ZipInputStream,
    'java.util.zip.ZipOutputStream': ZipOutputStream,
    'javax.crypto.Mac': Mac,
    'java.nio.ByteBuffer': ByteBuffer,
    'java.util.Date': JavaDate,
    'java.text.SimpleDateFormat': SimpleDateFormat,
    'java.math.BigDecimal': BigDecimal,
    'java.util.zip.GZIPInputStream': GZIPInputStream,
    'java.util.zip.GZIPOutputStream': GZIPOutputStream,
    'java.io.ByteArrayInputStream': ByteArrayInputStream,
    'java.io.InputStreamReader': InputStreamReader,
    'java.io.BufferedReader': BufferedReader,
    'java.net.URL': JavaURL,
    'cn.hutool.crypto.digest.DigestUtil': HutoolDigestUtil,
    'cn.hutool.core.util.HexUtil': HutoolHexUtil,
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
    'java.lang.Thread': Thread,
    'java.security.SecureRandom': SecureRandom,
    'android.util.Base64': AndroidBase64,
    'android.text.TextUtils': TextUtils,
    'android.graphics.BitmapFactory': BitmapFactory,
    'android.graphics.Bitmap': Bitmap,
    'android.graphics.Canvas': Canvas,
    'android.graphics.Paint': Paint,
    'java.util.concurrent.locks.LockSupport': LockSupport,
    'okhttp3.OkHttpClient': OkHttpClient,
    'okhttp3.Request': OkHttpRequest,
    'okhttp3.RequestBody': OkHttpRequestBody,
    'okhttp3.MediaType': OkHttpMediaType,
    'okhttp3.Response': OkHttpResponse,
    'org.jsoup.Jsoup': Jsoup,
    'org.jsoup.Connection': Connection,
    'org.jsoup.parser.Parser': {
      unescapeEntities: function (s, inBody) {
        return pkgJsoupUnescape(String(s));
      }
    },
    // 上游内置 dictRules.json / coverRule.json 实际引用的类：
    // JavaImporter 导入类对象时用 __legadoClassName 取短名，
    // 导入包路径时由 importPackage 按前缀筛出短名，两条路都能命中。
    'org.jsoup.nodes.Element': JsoupElementCtor,
    'org.jsoup.select.Elements': JsoupElementsCtor,
    'com.jayway.jsonpath.JsonPath': JsonPath,
    'com.jayway.jsonpath.Configuration': JsonPathConfiguration,
    'com.jayway.jsonpath.Option': JsonPathOption,
    // 上游内置数据/常用书源在用的类（纯 JS 实现，三端一致）
    'javax.xml.bind.DatatypeConverter': DatatypeConverter,
    'java.lang.StringBuilder': JavaStringBuilder,
    'java.nio.charset.StandardCharsets': StandardCharsets,
    'java.util.regex.Pattern': JavaPattern,
    'java.util.Calendar': JavaCalendar
  };

  /// 未登记的类：访问子属性继续下沉，调用时抛出**带类名**的错误
  function makePackageProxy(path) {
    return new Proxy(function () {}, {
      get: function (_t, prop) {
        if (typeof prop === 'symbol') return undefined;
        // JavaImporter 靠它知道这是哪个包（`Packages.okhttp3` → 'okhttp3'）
        if (prop === '__legadoPath') return path;
        var name = String(prop);
        var full = path ? path + '.' + name : name;
        if (Object.prototype.hasOwnProperty.call(JavaClasses, full)) {
          var cls = JavaClasses[full];
          // `new JavaImporter(Packages.a.b.C)` / importClass 需要按短名取到类。
          // 注册表里存的是普通对象/函数，此前没有 __legadoClassName，
          // JavaImporter.importClass 会静默跳过，with(aly) 里拿不到短名。
          // 用不可枚举属性挂短名，避免污染书源对类对象的遍历。
          if (cls !== null && (typeof cls === 'object' || typeof cls === 'function') &&
              !Object.prototype.hasOwnProperty.call(cls, '__legadoClassName')) {
            try {
              Object.defineProperty(cls, '__legadoClassName', {
                value: name,
                enumerable: false,
                configurable: true,
                writable: true,
              });
            } catch (_) {}
          }
          return cls;
        }
        return makePackageProxy(full);
      },
      apply: function () {
        __legadoMissing[path] = (__legadoMissing[path] || 0) + 1;
        try {
          pkgMissingNotify(path, globalThis.__legavaCurrentSourceUrl || '');
        } catch (_) {}
        throw new Error(
          'Packages.' + path + ' 未实现：本端兼容层还没有这个 Java 类/方法',
        );
      },
    });
  }

  // Rhino 兼容：JavaImporter / importPackage / importClass 是全局名字，
  // 不在 Packages 下。这里挂到全局，jsLib 里 `new JavaImporter()` 才不会抛。
  globalThis.JavaImporter = JavaImporter;
  globalThis.importPackage = function () {
    var importer = JavaImporter();
    return importer.importPackage.apply(importer, arguments);
  };
  globalThis.importClass = function (cls) {
    return JavaImporter().importClass(cls);
  };

  return makePackageProxy('');
})();

/// 列出运行期间被调用但本端未实现的 Packages 路径（按调用次数降序）
///
/// 在 JS 控制台执行 `pkgMissingReport()` 即可查看。
function pkgMissingReport() {
  var out = [];
  for (var k in __legadoMissing) {
    if (Object.prototype.hasOwnProperty.call(__legadoMissing, k)) {
      out.push([k, __legadoMissing[k]]);
    }
  }
  out.sort(function (a, b) { return b[1] - a[1]; });
  return out.map(function (e) { return e[1] + '×  ' + e[0]; }).join('\n') || '（无）';
}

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

/// 同步通道的默认 UA
///
/// 上游 `AnalyzeUrl` 会给每个请求带上 `AppConfig.userAgent`；这里没有请求头
/// 上下文（java.ajax 的 option 里通常没有 UA），不补就会露出 `ureq/2.x`，
/// 部分站点会直接 403。
String? _syncUserAgent() {
  try {
    final ua = AppConfig.instance.userAgent;
    return ua.isEmpty ? null : ua;
  } catch (_) {
    // 测试 / 配置未初始化的场景
    return null;
  }
}

/// 把同步响应转成文本：先按 `Content-Encoding` 解压，再按 charset 解码。
///
/// 原生侧**故意不解压**（番茄系书源要自己读 `Content-Encoding` 走
/// GZIPInputStream），但 `java.ajax` 在上游是 OkHttp 的透明解压，
/// 返回的是明文。同步 ajax 只回字符串，所以在这里补上这一步。
String _decodeSyncBody(SyncHttpResponse r) {
  var bytes = r.bodyBytes;
  // 形如 "gzip, br" 时实际编码是最后一段
  final encoding = (r.headers['content-encoding'] ?? '')
      .split(',')
      .last
      .trim()
      .toLowerCase();
  try {
    switch (encoding) {
      case 'gzip':
        // 按魔数确认仍是压缩流，避免二次解压
        if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
          bytes =
              RustCompress.decompress(bytes, 'gzip') ??
              const GZipDecoder().decodeBytes(bytes);
        }
        break;
      case 'deflate':
        bytes = _inflateBytes(bytes);
        break;
      case 'br':
        bytes =
            RustCompress.decompress(bytes, 'br') ??
            Uint8List.fromList(const BrotliDecoder().convert(bytes));
        break;
    }
  } catch (_) {
    // 解压失败就按原样返回，至少还能看到正文
  }

  final name = r.charset;
  if (name != null) {
    final charset = AppCharset.getByName(name);
    if (charset != null) {
      try {
        return charset.decode(bytes);
      } catch (_) {
        // 声明与实际不符，退回 UTF-8
      }
    }
  }
  return utf8.decode(bytes, allowMalformed: true);
}

/// deflate：先按带 zlib 头解，失败再按 raw deflate 解
Uint8List _inflateBytes(Uint8List bytes) {
  // Rust 优先，失败再走纯 Dart 兜底
  final rust =
      RustCompress.decompress(bytes, 'zlib') ??
      RustCompress.decompress(bytes, 'deflate');
  if (rust != null) return rust;
  try {
    return const ZLibDecoder().decodeBytes(bytes);
  } catch (_) {
    return const ZLibDecoder().decodeBytes(bytes, raw: true);
  }
}
