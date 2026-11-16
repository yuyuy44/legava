/// JS扩展 Mixin
///
/// 对应原项目: io.legado.app.help.JsExtensions
///
/// 提供书源规则中可用的JavaScript扩展方法
///
/// 注意：需要在quickjs环境中调用
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:charset/charset.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:crypto/crypto.dart' as crypto;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;

import 'package:legava/constants/app_log.dart';

import 'crypto/symmetric_crypto.dart'; // AES/DES 对称加密
import '../models/analyze_rule/analyze_url.dart';
import '../models/analyze_rule/query_ttf.dart';

import 'package:legava/utils/app_navigator.dart'; // AppNavigator
import 'package:legava/utils/app_navigator_key.dart'; // appNavigatorKey
import 'package:legava/utils/sync_http_rust.dart'; // RustSyncHttp（queryTTF 的 URL 分支）
import 'package:legava/ui/book/search/book_search_activity.dart'; // SearchScreen（java.searchBook）
import 'package:legava/ui/widget/dialog/bottom_web_view_sheet.dart'; // 半屏内置浏览器

import '../ui/video/video_url_player_activity.dart'; // 直链播放页（java.openVideoPlayer）

import 'package:legava/models/analyze_rule/js_eval_profiler.dart';

import '../utils/archive_utils.dart';
import '../utils/chinese_utils.dart';
import '../utils/encoder_utils.dart';
import '../utils/file_utils.dart';
import '../utils/string_extensions.dart';
import '../utils/string_utils.dart'; // StringUtils.stringToInt（中文数字 -> int）
import '../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../utils/java_url.dart'; // JsURL 走 java.net.URL 语义
import '../utils/url_encoder.dart';
import '../utils/hutool_digest.dart'; // 摘要/HMAC 按 JCA 算法名解析
import '../utils/java_date_format.dart'; // SimpleDateFormat 语义
import 'cache_manager.dart';
import 'html_formatter.dart';
import 'http/backstage_webview_helper.dart';
import 'http/cookie_store.dart';
import 'http/http_helper.dart';
import 'http/str_response.dart';
import 'source/source_verification_help.dart';

import 'dart:async';

/// JS扩展 Mixin
mixin JsExtensions {
  /// 获取当前书源（由调用者设置）
  dynamic source;

  // ==================== 静态正则（static final 避免重复编译）====================

  /// 单个空白字符（base64 解码前清理，注意与 AppPattern.spaceRegex 的 \s+ 不同）
  static final RegExp _whitespaceRegex = RegExp(r'\s');

  /// 非十六进制字符（hex 解码前清理）
  static final RegExp _nonHexCharRegex = RegExp(r'[^0-9a-fA-F]');

  /// Unicode 转义序列 \uXXXX
  static final RegExp _unicodeEscapeRegex = RegExp(r'\\u([0-9a-fA-F]{4})');

  /// 对应原项目 `ArchiveUtils.TEMP_FOLDER_NAME`（`ArchiveUtils.kt:14`）
  static const String _archiveTempFolderName = 'ArchiveTemp';

  // ==================== 网络请求 ====================

  /// 访问网络，返回字符串
  ///
  /// [url] URL地址或参数列表
  ///
  /// 返回: 响应内容字符串
  ///
  /// 对应原项目: JsExtensions.ajax() L93-108
  /// 原项目使用 runBlocking 实现同步调用，Flutter 中无法直接阻塞，
  /// 因此改为异步方法，由 JS Bridge 的异步机制处理同步调用兼容。
  Future<String?> ajax(dynamic url) async {
    return ajaxAsync(url);
  }

  /// 访问网络（异步版本）
  Future<String?> ajaxAsync(dynamic url) async {
    final sw = Stopwatch()..start();
    try {
      final urlStr = _extractUrl(url);
      if (urlStr.isEmpty) return null;

      // 使用 AnalyzeUrl 进行网络请求。
      // 必须带上当前书源：上游 ajax() 用 source 注入请求头、Cookie、
      // 并发率与重定向配置，JS 单文件源依赖这些信息访问需要登录的接口。
      final analyzeUrl = AnalyzeUrl(mUrl: urlStr, source: source);
      final response = await analyzeUrl.getStrResponseAwait();
      return response.body;
    } catch (e) {
      return 'Error: $e';
    } finally {
      // 记进当前求值的画像（异步 HTTP 同样占时间）
      recordJsEvalHttp(sw.elapsedMilliseconds);
    }
  }

  /// 并发访问网络（异步）
  ///
  /// [urlList] URL列表
  ///
  /// 返回: 响应对象数组（对应上游 `Array<StrResponse>`）
  ///
  /// 上游返回的是 StrResponse，书源普遍写
  /// `java.ajaxAll(urls)[0].body` / `.code()`；此前只返回 body 字符串，
  /// 这类写法全部取到 undefined。
  Future<List<Map<String, dynamic>>> ajaxAllAsync(List<String> urlList) async {
    final futures = urlList.map((url) => connectAsync(url)).toList();
    final results = await Future.wait(futures);
    return results.whereType<Map<String, dynamic>>().toList();
  }

  /// 并发访问网络（同步版本）
  ///
  /// [urlList] URL列表
  ///
  /// 返回: StrResponse数组
  ///
  /// 对应原项目: JsExtensions.ajaxAll() L113-124
  /// 注意：QuickJS 中无法执行真正的同步IO，同步版本返回null
  /// 请使用 ajaxAllAsync 异步版本
  List<StrResponse>? ajaxAll(List<String> urlList) {
    // 平台限制：QuickJS 同步方法无法执行真正的同步IO，使用 ajaxAllAsync 替代
    return null;
  }

  /// 访问网络，返回响应对象（异步）
  ///
  /// [urlStr] URL地址
  /// [header] 请求头JSON字符串
  ///
  /// 返回: 响应对象
  Future<Map<String, dynamic>?> connectAsync(
    String urlStr, {
    String? header,
  }) async {
    try {
      Map<String, String>? headerMap;
      if (header != null && header.isNotEmpty) {
        headerMap = jsonDecode(header) as Map<String, String>?;
      }

      // 使用 AnalyzeUrl 进行网络请求
      final analyzeUrl = AnalyzeUrl(
        mUrl: urlStr,
        source: source,
        headerMapF: headerMap,
      );
      final response = await analyzeUrl.getStrResponseAwait();

      return {
        'statusCode': response.code,
        'body': response.body,
        'headers': response.headers,
        'url': response.url,
        'callTime': response.callTime,
      };
    } catch (e) {
      return {
        'statusCode': 0,
        'body': 'Error: $e',
        'headers': {},
        'url': urlStr,
        'callTime': 0,
      };
    }
  }

  /// 访问网络，返回StrResponse（同步版本）
  ///
  /// [urlStr] URL地址
  /// [header] 请求头JSON字符串（可选）
  ///
  /// 返回: StrResponse对象
  ///
  /// 对应原项目: JsExtensions.connect() L129-161
  /// 注意：QuickJS 中无法执行真正的同步IO，同步版本返回null
  /// 请使用 connectAsync 异步版本
  StrResponse? connect(String urlStr, [String? header]) {
    // 平台限制：QuickJS 同步方法无法执行真正的同步IO，使用 connectAsync 替代
    return null;
  }

  /// 使用WebView访问网络
  ///
  /// [html] HTML内容
  /// [url] URL地址
  /// [js] JavaScript代码
  ///
  /// 返回: JS执行结果
  ///
  /// 对应原项目: JsExtensions.webView() L170-183
  /// 使用 BackstageWebViewHelper 实现，需要 BuildContext（通过 appNavigatorKey 获取）
  Future<String?> webViewAsync(
    String? html,
    String? url,
    String? js, {
    bool cacheFirst = false,
  }) async {
    try {
      final context = appNavigatorKey.currentContext;
      if (context == null) {
        throw StateError('appNavigatorKey.currentContext is null');
      }

      final headerMap = _getSourceHeaderMap();
      final tag = _getSourceKey();

      final response = await BackstageWebViewHelper.execute(
        context: context,
        url: url,
        html: html,
        javaScript: js,
        headerMap: headerMap,
        tag: tag,
        cacheFirst: cacheFirst,
      );
      return response.body;
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 并发访问多个地址并返回响应对象数组
  ///
  /// 对应上游 `JsExtensions.ajaxTestAll(urlList, timeout)`：
  /// 用 `callTimeout = timeout` 逐条请求（并发度按 AppConfig.threadCount），
  /// 源校验/测速脚本常用 `java.ajaxTestAll(urls, 5000)[0].code()`。
  Future<List<Map<String, dynamic>>> ajaxTestAllAsync(
    List<String> urlList,
    int timeout,
  ) async {
    final results = await Future.wait(
      urlList.map((url) async {
        final analyzeUrl = AnalyzeUrl(
          mUrl: url,
          source: source,
          callTimeout: timeout > 0 ? timeout : null,
        );
        final response = await analyzeUrl.getStrResponseAwait();
        return response.toJsonBindings();
      }),
    );
    return results;
  }

  /// 使用WebView访问网络
  ///
  /// 对应原项目: JsExtensions.webView() L170-183
  /// 原项目使用 runBlocking 实现同步调用，Flutter 中无法直接阻塞，
  /// 因此改为异步方法，由 JS Bridge 的异步机制处理同步调用兼容。
  Future<String?> webView(
    String? html,
    String? url,
    String? js, {
    bool cacheFirst = false,
  }) async {
    return webViewAsync(html, url, js, cacheFirst: cacheFirst);
  }

  // ==================== 编码工具 ====================

  /// Base64编码
  ///
  /// [str] 源字符串
  ///
  /// 返回: Base64编码后的字符串
  String base64Encode(String str) {
    return EncoderUtils.base64Encode(str);
  }

  /// Base64编码（指定flags）
  ///
  /// [str] 源字符串
  /// [flags] Base64标志位（对应 Android android.util.Base64 flags）
  ///
  /// 返回: Base64编码后的字符串
  ///
  /// 对应原项目: JsExtensions.base64Encode(str, flags) L490-492
  String base64EncodeWithFlags(String str, int flags) {
    const noPadding = 1; // NO_PADDING
    const noWrap = 2; // NO_WRAP
    const crlf = 4; // CRLF
    const urlSafe = 8; // URL_SAFE

    final bytes = utf8.encode(str);
    String encoded;

    if ((flags & urlSafe) != 0) {
      // URL_SAFE: 使用 - 和 _ 替代 + 和 /
      encoded = base64Url.encode(bytes);
    } else {
      encoded = base64.encode(bytes);
    }

    if ((flags & noPadding) != 0) {
      // NO_PADDING: 移除末尾的 =
      encoded = encoded.replaceAll('=', '');
    }

    // NO_WRAP 是 Dart 默认行为
    // CRLF: 每 76 字符插入 \r\n（仅当未设置 NO_WRAP 时）
    if ((flags & noWrap) == 0 && (flags & crlf) != 0) {
      final buffer = StringBuffer();
      for (var i = 0; i < encoded.length; i += 76) {
        if (i > 0) buffer.write('\r\n');
        final end = i + 76 > encoded.length ? encoded.length : i + 76;
        buffer.write(encoded.substring(i, end));
      }
      encoded = buffer.toString();
    }

    return encoded;
  }

  /// Base64解码
  ///
  /// [str] Base64字符串
  ///
  /// 返回: 解码后的字符串
  String base64Decode(String str) {
    return EncoderUtils.base64Decode(str);
  }

  /// Base64解码（指定字符集）
  ///
  /// [str] Base64字符串
  /// [charset] 字符集名称（如 UTF-8、GBK）
  ///
  /// 返回: 解码后的字符串
  ///
  /// 对应原项目: JsExtensions.base64Decode(str, charset) L464-466
  String base64DecodeWithCharset(String str, String charset) {
    try {
      // 使用 base64 codec 避免与方法名 base64Decode 冲突
      final bytes = base64.decode(str);
      return _decodeBytes(Uint8List.fromList(bytes), charset);
    } catch (e) {
      return '';
    }
  }

  /// Base64解码（指定flags）
  ///
  /// [str] Base64字符串
  /// [flags] Base64标志位（对应 Android android.util.Base64 flags）
  ///
  /// 返回: 解码后的字符串
  ///
  /// 对应原项目: JsExtensions.base64Decode(str, flags) L468-470
  String base64DecodeWithFlags(String str, int flags) {
    try {
      final bytes = _base64DecodeWithFlags(str, flags);
      return utf8.decode(bytes);
    } catch (e) {
      return '';
    }
  }

  /// Base64编码（字节数组）
  ///
  /// [bytes] 字节数组
  ///
  /// 返回: Base64编码后的字符串
  String base64EncodeBytes(Uint8List bytes) {
    return EncoderUtils.base64EncodeBytes(bytes);
  }

  /// Base64解码为字节数组
  ///
  /// [str] Base64字符串
  ///
  /// 返回: 解码后的字节数组
  Uint8List base64DecodeToBytes(String str) {
    return Uint8List.fromList(EncoderUtils.base64DecodeToBytes(str));
  }

  /// Base64解码为字节数组（对应原项目 base64DecodeToByteArray）
  ///
  /// [str] Base64字符串
  /// [flags] Base64标志位（可选，对应 Android android.util.Base64 flags）
  ///
  /// 返回: 解码后的字节数组或null
  ///
  /// 对应原项目: JsExtensions.base64DecodeToByteArray() L472-484
  Uint8List? base64DecodeToByteArray(String? str, [int flags = 0]) {
    if (str == null || str.trim().isEmpty) {
      return null;
    }
    try {
      return Uint8List.fromList(_base64DecodeWithFlags(str, flags));
    } catch (_) {
      return null;
    }
  }

  /// 带 flags 的 Base64 解码内部实现
  ///
  /// 处理 Android Base64 flags:
  /// - URL_SAFE (8): 将 - 替换为 +，_ 替换为 /
  /// - NO_PADDING (1): 添加 = 填充
  /// - 移除换行符（CRLF 等）
  List<int> _base64DecodeWithFlags(String str, int flags) {
    const noPadding = 1;
    const urlSafe = 8;

    var processed = str.replaceAll(_whitespaceRegex, '');

    // URL_SAFE: 将 - 替换为 +，_ 替换为 /
    if ((flags & urlSafe) != 0) {
      processed = processed.replaceAll('-', '+').replaceAll('_', '/');
    }

    // NO_PADDING 或长度不是 4 的倍数时，添加 = 填充
    if ((flags & noPadding) != 0 || processed.length % 4 != 0) {
      final padding = (4 - processed.length % 4) % 4;
      processed = processed + '=' * padding;
    }

    return base64.decode(processed);
  }

  /// MD5哈希
  ///
  /// [str] 源字符串
  ///
  /// 返回: MD5哈希值（32位十六进制）
  String md5(String str) {
    final bytes = utf8.encode(str);
    final digest = crypto.md5.convert(bytes);
    return digest.toString();
  }

  /// MD5编码（32位）
  ///
  /// 原项目 JsExtensions 的方法名为 md5Encode，书源普遍写
  /// `java.md5Encode(...)`；本类此前只有 [md5]，缺少该名字。
  String md5Encode(String str) => md5(str);

  // ==================== AES ====================
  //
  // 对齐原项目 JsEncodeUtils.kt 的 8 个 @Deprecated 方法。
  //
  // 注意：原项目 `aesEncodeToString` 内部调用的是 **decryptStr**（上游的
  // 复制粘贴问题，其 @Deprecated 的 ReplaceWith 同样写的是 decryptStr）。
  // 为保持与 Android 端完全一致，这里照原样实现解密语义；
  // 需要加密请用 [aesEncodeToBase64String]。

  /// 构造对称加密器
  ///
  /// 原项目 key/iv 传的是 String，内部按 UTF-8 取字节：
  /// `createSymmetricCrypto(t, key.encodeToByteArray(), iv?.encodeToByteArray())`
  SymmetricCrypto _symmetricCrypto(
    String transformation,
    String key,
    String iv,
  ) {
    return SymmetricCrypto(
      transformation,
      Uint8List.fromList(utf8.encode(key)),
      iv.isEmpty ? null : Uint8List.fromList(utf8.encode(iv)),
    );
  }

  /// 由十六进制或 Base64 字符串还原密文字节（与 SymmetricCrypto 的判定一致）
  Uint8List _cipherBytes(String s) {
    if (RegExp(r'^[0-9a-fA-F]+$').hasMatch(s) && s.length % 2 == 0) {
      final out = Uint8List(s.length ~/ 2);
      for (var i = 0; i < s.length; i += 2) {
        out[i ~/ 2] = int.parse(s.substring(i, i + 2), radix: 16);
      }
      return out;
    }
    return Uint8List.fromList(base64.decode(s));
  }

  Uint8List? aesDecodeToByteArray(
    String str,
    String key,
    String transformation,
    String iv,
  ) {
    try {
      return _symmetricCrypto(
        transformation,
        key,
        iv,
      ).decryptBytes(_cipherBytes(str));
    } catch (_) {
      return null;
    }
  }

  String? aesDecodeToString(
    String str,
    String key,
    String transformation,
    String iv,
  ) {
    final bytes = aesDecodeToByteArray(str, key, transformation, iv);
    return bytes == null ? null : utf8.decode(bytes);
  }

  Uint8List? aesBase64DecodeToByteArray(
    String str,
    String key,
    String transformation,
    String iv,
  ) {
    try {
      return _symmetricCrypto(
        transformation,
        key,
        iv,
      ).decryptBytes(Uint8List.fromList(base64.decode(str)));
    } catch (_) {
      return null;
    }
  }

  String? aesBase64DecodeToString(
    String str,
    String key,
    String transformation,
    String iv,
  ) {
    final bytes = aesBase64DecodeToByteArray(str, key, transformation, iv);
    return bytes == null ? null : utf8.decode(bytes);
  }

  Uint8List? aesEncodeToByteArray(
    String data,
    String key,
    String transformation,
    String iv,
  ) {
    try {
      return _symmetricCrypto(transformation, key, iv).encrypt(data);
    } catch (_) {
      return null;
    }
  }

  /// 对齐原项目：内部走的是 decryptStr（见上方说明）
  String? aesEncodeToString(
    String data,
    String key,
    String transformation,
    String iv,
  ) => aesDecodeToString(data, key, transformation, iv);

  Uint8List? aesEncodeToBase64ByteArray(
    String data,
    String key,
    String transformation,
    String iv,
  ) {
    final s = aesEncodeToBase64String(data, key, transformation, iv);
    return s == null ? null : Uint8List.fromList(utf8.encode(s));
  }

  String? aesEncodeToBase64String(
    String data,
    String key,
    String transformation,
    String iv,
  ) {
    try {
      return _symmetricCrypto(transformation, key, iv).encryptBase64(data);
    } catch (_) {
      return null;
    }
  }

  /// 算法参数为 Base64 的解密（对应原项目 aesDecodeArgsBase64Str）
  String? aesDecodeArgsBase64Str(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) {
    try {
      final crypto0 = SymmetricCrypto(
        'AES/$mode/$padding',
        Uint8List.fromList(base64.decode(key)),
        iv.isEmpty ? null : Uint8List.fromList(base64.decode(iv)),
      );
      return utf8.decode(
        crypto0.decryptBytes(Uint8List.fromList(base64.decode(data))),
      );
    } catch (_) {
      return null;
    }
  }

  // ==================== DES / 3DES / AES(args) ====================
  //
  // 均为原项目 @Deprecated 方法，语义一律委托给 SymmetricCrypto；
  // 参数非法时返回 null，避免中断规则求值。

  String? desDecodeToString(
    String data,
    String key,
    String transformation,
    String iv,
  ) => aesDecodeToString(data, key, transformation, iv);

  String? desBase64DecodeToString(
    String data,
    String key,
    String transformation,
    String iv,
  ) => aesBase64DecodeToString(data, key, transformation, iv);

  /// 原项目为 `String(encrypt(data))`，即把密文字节直接按字符还原
  String? desEncodeToString(
    String data,
    String key,
    String transformation,
    String iv,
  ) {
    try {
      final bytes = _symmetricCrypto(transformation, key, iv).encrypt(data);
      return String.fromCharCodes(bytes);
    } catch (_) {
      return null;
    }
  }

  String? desEncodeToBase64String(
    String data,
    String key,
    String transformation,
    String iv,
  ) => aesEncodeToBase64String(data, key, transformation, iv);

  String? tripleDESDecodeStr(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) => aesDecodeToString(data, key, 'DESede/$mode/$padding', iv);

  String? tripleDESDecodeArgsBase64Str(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) {
    try {
      final c = SymmetricCrypto(
        'DESede/$mode/$padding',
        Uint8List.fromList(base64.decode(key)),
        Uint8List.fromList(utf8.encode(iv)),
      );
      return utf8.decode(
        c.decryptBytes(Uint8List.fromList(base64.decode(data))),
      );
    } catch (_) {
      return null;
    }
  }

  String? tripleDESEncodeBase64Str(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) => aesEncodeToBase64String(data, key, 'DESede/$mode/$padding', iv);

  String? tripleDESEncodeArgsBase64Str(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) {
    try {
      final c = SymmetricCrypto(
        'DESede/$mode/$padding',
        Uint8List.fromList(base64.decode(key)),
        Uint8List.fromList(utf8.encode(iv)),
      );
      return c.encryptBase64(data);
    } catch (_) {
      return null;
    }
  }

  String? aesEncodeArgsBase64Str(
    String data,
    String key,
    String mode,
    String padding,
    String iv,
  ) => aesEncodeToBase64String(data, key, 'AES/$mode/$padding', iv);

  // ==================== 摘要 / HMAC ====================

  /// 生成摘要并转十六进制（对应原项目 digestHex）
  ///
  /// 原项目是 `DigestUtil.digester(algorithm).digestHex(data)`，算法名**直传
  /// JCA**，不是固定清单。旧实现用 5 个算法的 switch，且 `_hash` 的 default
  /// 分支回落到 sha256 —— 于是 `HmacSHA1`、`HmacMD5`、`HmacSHA512` 这类
  /// JCA 的 Mac 名会被**静默算成 HMAC-SHA256**（不报错，结果错）。
  /// 现在统一走 [HutoolDigest]，按 JCA 名解析。
  String digestHex(String data, String algorithm) {
    try {
      return HutoolDigest.digestHex(algorithm, data);
    } catch (_) {
      return '';
    }
  }

  /// 生成摘要并转 Base64（对应原项目 digestBase64Str）
  String digestBase64Str(String data, String algorithm) {
    try {
      return HutoolDigest.digestBase64(algorithm, data);
    } catch (_) {
      return '';
    }
  }

  /// HMAC 并转十六进制
  ///
  /// 对应原项目 `HMacHex`；Dart 侧用 lowerCamelCase，
  /// 桥接仍以 `HMacHex` 注册，保证书源调用名一致。
  ///
  /// JCA 的 Mac 名是 `Hmac<摘要名>`（`HmacSHA1`、`HmacSHA256`…），
  /// 旧实现只认裸名，其余一律按 SHA-256 算。
  String hmacHex(String data, String algorithm, String key) {
    try {
      return HutoolDigest.hmacHex(algorithm, data, key);
    } catch (_) {
      return '';
    }
  }

  /// HMAC 并转 Base64（对应原项目 HMacBase64）
  String hmacBase64(String data, String algorithm, String key) {
    try {
      return HutoolDigest.hmacBase64(algorithm, data, key);
    } catch (_) {
      return '';
    }
  }

  /// UTF-8 字符串转 GBK（对应新版本原项目的 java.utf8ToGbk）
  ///
  /// 参考实现把 UTF-8 字节按 GBK 重新解释成字符串，便于后续做 GBK 的
  /// URL 编码；本端按「UTF-8 编码 -> GBK 字节 -> 逐字节还原字符串」实现。
  String utf8ToGbk(String str) {
    try {
      return String.fromCharCodes(gbk.encode(str));
    } catch (_) {
      return str;
    }
  }

  /// MD5哈希（字节数组）
  ///
  /// [bytes] 字节数组
  ///
  /// 返回: MD5哈希值
  String md5Bytes(Uint8List bytes) {
    final digest = crypto.md5.convert(bytes);
    return digest.toString();
  }

  /// SHA256哈希
  ///
  /// [str] 源字符串
  ///
  /// 返回: SHA256哈希值
  String sha256(String str) {
    final bytes = utf8.encode(str);
    final digest = crypto.sha256.convert(bytes);
    return digest.toString();
  }

  /// SHA1哈希
  ///
  /// [str] 源字符串
  ///
  /// 返回: SHA1哈希值
  String sha1(String str) {
    final bytes = utf8.encode(str);
    final digest = crypto.sha1.convert(bytes);
    return digest.toString();
  }

  /// Hex编码
  ///
  /// [bytes] 字节数组
  ///
  /// 返回: 十六进制字符串
  String encodeHex(Uint8List bytes) {
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Hex解码
  ///
  /// [hex] 十六进制字符串
  ///
  /// 返回: 字节数组
  Uint8List decodeHex(String hex) {
    final cleaned = hex.replaceAll(_nonHexCharRegex, '');
    final bytes = <int>[];
    for (var i = 0; i < cleaned.length; i += 2) {
      final byte = int.parse(cleaned.substring(i, i + 2), radix: 16);
      bytes.add(byte);
    }
    return Uint8List.fromList(bytes);
  }

  /// URL编码
  ///
  /// 对应原项目: `URLEncoder.encode(str, "UTF-8")`（JsExtensions.kt:527）
  ///
  /// 注意是 **java.net.URLEncoder** 语义，不是 Dart 的 Uri.encodeComponent：
  /// 空格编码为 '+'，且只保留 `-_.*`（`~ ! ' ( )` 都要编码）。
  ///
  /// [str] 源字符串
  ///
  /// 返回: URL编码后的字符串
  String encodeURI(String str) {
    return UrlEncoder.javaUrlEncode(str);
  }

  /// URL编码（指定字符集）
  ///
  /// 对应原项目: `URLEncoder.encode(str, enc)`（JsExtensions.kt:535）
  ///
  /// Dart 不支持重载，因此另起方法名；JS 侧仍注册为 `javaEncodeURI(str, enc)`。
  /// 书源写 `java.encodeURI(kw, "GBK")` 时才走这条路。
  ///
  /// [str] 源字符串
  /// [enc] 字符集名称
  ///
  /// 返回: URL编码后的字符串
  String encodeURIWithCharset(String str, String enc) {
    return UrlEncoder.javaUrlEncode(str, enc);
  }

  /// URL解码
  ///
  /// [str] URL编码的字符串
  ///
  /// 返回: 解码后的字符串
  String decodeURI(String str) {
    return Uri.decodeComponent(str);
  }

  /// JavaScript escape编码
  ///
  /// [str] 源字符串
  ///
  /// 返回: escape编码后的字符串
  String escape(String str) {
    return EncoderUtils.escape(str);
  }

  /// UTF-8编码
  ///
  /// [str] 源字符串
  ///
  /// 返回: UTF-8字节数组
  Uint8List utf8Encode(String str) {
    return Uint8List.fromList(utf8.encode(str));
  }

  /// UTF-8解码
  ///
  /// [bytes] 字节数组
  ///
  /// 返回: 解码后的字符串
  String utf8Decode(Uint8List bytes) {
    return utf8.decode(bytes);
  }

  /// GBK编码（对应原项目的 strToBytes(str, "GBK")）
  ///
  /// [str] 源字符串
  ///
  /// 返回: GBK字节数组
  Uint8List gbkEncode(String str) {
    try {
      // 使用 charset 包的 gbk 编码器（对应原项目 L278）
      final encoded = gbk.encode(str);
      return Uint8List.fromList(encoded);
    } catch (e) {
      throw Exception('GBK encoding failed: $e');
    }
  }

  /// GBK解码（对应原项目的 bytesToString(bytes, "GBK")）
  ///
  /// [bytes] 字节数组
  ///
  /// 返回: 解码后的字符串
  String gbkDecode(Uint8List bytes) {
    try {
      // 使用 charset 包的 gbk 解码器（对应原项目 L288）
      final decoded = gbk.decode(bytes.toList());
      return decoded;
    } catch (e) {
      throw Exception('GBK decoding failed: $e');
    }
  }

  /// HTML实体编码
  ///
  /// [str] 源字符串
  ///
  /// 返回: HTML实体编码后的字符串
  String htmlEncode(String str) {
    return str
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  /// HTML实体解码
  ///
  /// [str] HTML实体编码的字符串
  ///
  /// 返回: 解码后的字符串
  String htmlDecode(String str) {
    return str
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ');
  }

  /// 字符串转字节数组（对应原项目 strToBytes L440-442）
  ///
  /// 原项目是 `str.toByteArray(charset(charsetName))`，编码名同样走
  /// `Charset.forName`，任意合法名都行。这里原先只认 gbk/gb2312，
  /// 与 [bytesToStr] 不对称（那个已经改成 [Charset.getByName]），
  /// 于是书源 `strToBytes(s, 'shift_jis')` 会按 UTF-8 编码出错误字节。
  Uint8List strToBytes(String str, [String charsetName = 'UTF-8']) {
    final encoding = AppCharset.getByName(charsetName, utf8) ?? utf8;
    return Uint8List.fromList(encoding.encode(str));
  }

  /// 字节数组转字符串（对应原项目 bytesToStr L449-451）
  String bytesToStr(Uint8List bytes, [String charsetName = 'UTF-8']) {
    return _decodeBytes(bytes, charsetName);
  }

  /// 格式化UTC时间（对应原项目 timeFormatUTC L512-518）
  ///
  /// 走 [JavaDateFormat.formatWithOffset]：`sh` 是**毫秒**偏移
  ///（`SimpleTimeZone(sh, "UTC")` 的 rawOffset），并且要补 intl 不支持的
  /// `Z` / `z` / `X` 时区字段。之前写的是 `sh ~/ 3600000`（小时），会把
  /// `+05:30`、`+05:45`、`-03:30` 这类非整小时时区砍成整小时。
  /// 详见 `legava_architecture_review.md` 待办 35。
  String? timeFormatUTC(int time, String format, int sh) {
    try {
      return JavaDateFormat.formatWithOffset(time, format, sh);
    } catch (e) {
      return null;
    }
  }

  /// 时间格式化（对应原项目 timeFormat，旧版 JsExtensions.kt:523-525 /
  /// LegadoTeam 版 L747-749）
  ///
  /// 原项目是 `AppConst.dateFormat.format(Date(time))`，而
  /// `AppConst.dateFormat = FastDateFormat.getInstance("yyyy/MM/dd HH:mm")`
  ///（Apache Commons Lang3，`AppConst.kt:38`）——**pattern 固定为
  /// `yyyy/MM/dd HH:mm`，分隔符是斜杠，且没有秒**，时区取系统默认。
  ///
  /// 早期这里委托给本文件的 [formatDate]（默认 `yyyy-MM-dd HH:mm:ss`），
  /// 于是 `java.timeFormat(ts)` 会多出秒数、且用 `-` 而不是 `/` 分隔
  ///（`2025/11/01 12:26` 被写成 `2025-11-01 12:26:40`）。
  /// 注：[formatDate] 本身原项目并没有——两份 legado 源码都搜不到
  /// `fun formatDate`，它是 legava 自造的，只保留给 `java.formatDate`
  ///（书源不会调用，因为原项目没有这个方法）。
  String timeFormat(int time) {
    // DateTime.fromMillisecondsSinceEpoch 取的是本地时间，其 timeZoneOffset
    // 是该时刻的偏移（含 DST），等价于 FastDateFormat 用系统默认时区。
    final local = DateTime.fromMillisecondsSinceEpoch(time);
    return JavaDateFormat.formatWithOffset(
      time,
      'yyyy/MM/dd HH:mm',
      local.timeZoneOffset.inMilliseconds,
    );
  }

  /// HTML格式化（对应原项目 htmlFormat L543-545）
  String htmlFormat(String str) {
    // 对应原项目 HtmlFormatter.formatKeepImg
    return HtmlFormatter.formatKeepImg(str);
  }

  /// 繁体转简体（对应原项目 t2s L547-549）
  ///
  /// **必须是同步方法**：书源规则里普遍同步调用 `java.t2s(x)`
  ///（如 `function t(x){return String(java.t2s(String(x)));}`）。
  /// 原项目用同步的 quick-transfer 库，因此可以这样做；
  /// 若这里返回 Future，JS 拿到的是 Promise，`String(...)` 会得到空串，
  /// 导致书名/作者等字段全部为空。
  ///
  /// 故使用 ChineseUtils 的同步字表实现（精度略低于完整 OpenCC，
  /// 但能保证同步可用）。Dart 中 `await` 非 Future 值仍返回该值，
  /// 因此不影响已有的异步调用方。
  String t2s(String text) {
    if (text.isEmpty) return text;
    return ChineseUtils.t2s(text);
  }

  /// 简体转繁体（对应原项目 s2t L551-553）
  ///
  /// **必须是同步方法**，理由与 [t2s] 完全一致（书源规则里普遍同步调用
  /// `java.s2t(x)`，`await` 也救不了——自动 await 只覆盖 ajax / webView 系列）：
  /// 若这里返回 Future，`js_bridge` 只能异步注册，JS 拿到的是 Promise，
  /// `String(...)` 会得到空串。
  ///
  /// 因此与 [t2s] 对称地改用 [ChineseUtils.s2t] 的同步字表实现
  /// （精度略低于完整 OpenCC，但能保证同步可用）。
  /// 原项目这里同样是同步的 `ChineseUtils.s2t(text)`。
  String s2t(String text) {
    if (text.isEmpty) return text;
    return ChineseUtils.s2t(text);
  }

  /// Hex解码为字节数组（对应原项目 hexDecodeToByteArray L495-497）
  Uint8List? hexDecodeToByteArray(String hex) {
    return decodeHex(hex);
  }

  /// Hex解码为字符串（对应原项目 hexDecodeToString L500-502）
  String? hexDecodeToString(String hex) {
    final bytes = decodeHex(hex);
    return utf8.decode(bytes, allowMalformed: true);
  }

  /// 字符串编码为Hex（对应原项目 hexEncodeToString L505-507）
  String hexEncodeToString(String str) {
    final bytes = utf8.encode(str);
    return encodeHex(Uint8List.fromList(bytes));
  }

  /// Unicode转义
  ///
  /// [str] 源字符串
  ///
  /// 返回: Unicode转义后的字符串
  String unicodeEscape(String str) {
    final buffer = StringBuffer();
    for (final rune in str.runes) {
      if (rune > 127) {
        final hex = rune.toRadixString(16).padLeft(4, '0');
        buffer.write('\\u$hex');
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// Unicode反转义
  ///
  /// [str] Unicode转义的字符串
  ///
  /// 返回: 反转义后的字符串
  String unicodeUnescape(String str) {
    return str.replaceAllMapped(
      _unicodeEscapeRegex,
      (match) => String.fromCharCode(int.parse(match.group(1)!, radix: 16)),
    );
  }

  // ==================== JSON处理 ====================

  /// JSON字符串化
  ///
  /// [obj] 对象
  ///
  /// 返回: JSON字符串
  String jsonStringify(dynamic obj) {
    try {
      return jsonEncode(obj);
    } catch (e) {
      return '';
    }
  }

  /// JSON解析
  ///
  /// [str] JSON字符串
  ///
  /// 返回: 解析后的对象
  dynamic jsonParse(String str) {
    try {
      return jsonDecode(str);
    } catch (e) {
      return null;
    }
  }

  // ==================== 字符串处理 ====================

  /// 正则匹配
  ///
  /// [text] 文本
  /// [regex] 正则表达式
  ///
  /// 返回: 匹配结果列表
  List<String> matchRegex(String text, String regex) {
    try {
      final regExp = RegExp(regex);
      final matches = regExp.allMatches(text);
      return matches.map((m) => m.group(0) ?? '').toList();
    } catch (e) {
      return [];
    }
  }

  /// 正则替换
  ///
  /// [text] 文本
  /// [regex] 正则表达式
  /// [replacement] 替换字符串
  ///
  /// 返回: 替换后的字符串
  String replaceRegex(String text, String regex, String replacement) {
    try {
      final regExp = RegExp(regex);
      return text.replaceAll(regExp, replacement);
    } catch (e) {
      return text;
    }
  }

  /// 判断是否为JSON
  ///
  /// [str] 字符串
  bool isJson(String str) {
    return str.isJson();
  }

  /// 判断是否为JSON对象
  ///
  /// [str] 字符串
  bool isJsonObject(String str) {
    return str.isJsonObject();
  }

  /// 判断是否为JSON数组
  ///
  /// [str] 字符串
  bool isJsonArray(String str) {
    return str.isJsonArray();
  }

  // ==================== 数组处理 ====================

  /// 数组去重
  ///
  /// [list] 列表
  ///
  /// 返回: 去重后的列表
  List<dynamic> unique(List<dynamic> list) {
    final seen = <dynamic>{};
    final result = <dynamic>[];
    for (final item in list) {
      if (!seen.contains(item)) {
        seen.add(item);
        result.add(item);
      }
    }
    return result;
  }

  /// 数组扁平化
  ///
  /// [list] 嵌套列表
  ///
  /// 返回: 扁平化后的列表
  List<dynamic> flatten(List<dynamic> list) {
    final result = <dynamic>[];
    for (final item in list) {
      if (item is List) {
        result.addAll(flatten(item));
      } else {
        result.add(item);
      }
    }
    return result;
  }

  /// 数组分块
  ///
  /// [list] 列表
  /// [size] 每块大小
  ///
  /// 返回: 分块后的列表
  List<List<dynamic>> chunk(List<dynamic> list, int size) {
    if (size <= 0) return [list];

    final result = <List<dynamic>>[];
    for (var i = 0; i < list.length; i += size) {
      final end = (i + size < list.length) ? i + size : list.length;
      result.add(list.sublist(i, end));
    }
    return result;
  }

  /// 随机打乱数组
  ///
  /// [list] 列表
  ///
  /// 返回: 打乱后的新列表
  List<dynamic> shuffle(List<dynamic> list) {
    final shuffled = List<dynamic>.from(list);
    for (var i = shuffled.length - 1; i > 0; i--) {
      final j = DateTime.now().millisecondsSinceEpoch % (i + 1);
      final temp = shuffled[i];
      shuffled[i] = shuffled[j];
      shuffled[j] = temp;
    }
    return shuffled;
  }

  // ==================== 数字处理 ====================

  /// 生成随机数
  ///
  /// [min] 最小值
  /// [max] 最大值
  ///
  /// 返回: 随机整数
  int randomInt(int min, int max) {
    if (min > max) {
      final temp = min;
      min = max;
      max = temp;
    }
    final random = DateTime.now().millisecondsSinceEpoch;
    return min + (random.abs() % (max - min + 1));
  }

  /// 保留小数位
  ///
  /// [num] 数字
  /// [decimals] 小数位数
  ///
  /// 返回: 格式化后的字符串
  String toFixed(num value, int decimals) {
    return value.toStringAsFixed(decimals);
  }

  /// 取整
  ///
  /// [value] 数字
  ///
  /// 返回: 取整后的整数
  int parseInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  /// 转浮点数
  ///
  /// [value] 数字
  ///
  /// 返回: 浮点数
  double parseFloat(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }

  /// 取绝对值
  ///
  /// [value] 数字
  num abs(num value) {
    return value.abs();
  }

  /// 取最小值
  ///
  /// [values] 数字列表
  num min(List<num> values) {
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a < b ? a : b);
  }

  /// 取最大值
  ///
  /// [values] 数字列表
  num max(List<num> values) {
    if (values.isEmpty) return 0;
    return values.reduce((a, b) => a > b ? a : b);
  }

  // ==================== 对象处理 ====================

  /// 获取对象属性
  ///
  /// [obj] 对象
  /// [key] 属性名
  /// [defaultValue] 默认值
  dynamic getProp(dynamic obj, String key, {dynamic defaultValue}) {
    if (obj is Map) {
      return obj[key] ?? defaultValue;
    }
    return defaultValue;
  }

  /// 设置对象属性
  ///
  /// [obj] 对象
  /// [key] 属性名
  /// [value] 属性值
  void setProp(Map<String, dynamic> obj, String key, dynamic value) {
    obj[key] = value;
  }

  /// 删除对象属性
  ///
  /// [obj] 对象
  /// [key] 属性名
  void deleteProp(Map<String, dynamic> obj, String key) {
    obj.remove(key);
  }

  /// 获取对象所有键
  ///
  /// [obj] 对象
  ///
  /// 返回: 键列表
  List<String> keys(Map<String, dynamic> obj) {
    return obj.keys.toList();
  }

  /// 获取对象所有值
  ///
  /// [obj] 对象
  ///
  /// 返回: 值列表
  List<dynamic> values(Map<String, dynamic> obj) {
    return obj.values.toList();
  }

  /// 合并对象
  ///
  /// [target] 目标对象
  /// [sources] 源对象列表
  ///
  /// 返回: 合并后的对象
  Map<String, dynamic> assign(
    Map<String, dynamic> target,
    List<Map<String, dynamic>> sources,
  ) {
    final result = Map<String, dynamic>.from(target);
    for (final source in sources) {
      result.addAll(source);
    }
    return result;
  }

  // ==================== 工具方法 ====================

  /// 生成UUID
  ///
  /// 返回: UUID字符串
  String uuid() {
    // 简单的UUID v4实现
    final random = DateTime.now().millisecondsSinceEpoch;
    return '${_uuidPart(random)}-${_uuidPart(random >> 16)}-'
        '${_uuidPart(random >> 32)}-${_uuidPart(random >> 48)}-'
        '${_uuidPart(random >> 64)}';
  }

  /// 时间戳（毫秒）
  ///
  /// 返回: 当前时间戳
  int timestamp() {
    return DateTime.now().millisecondsSinceEpoch;
  }

  /// 格式化日期
  ///
  /// [timestamp] 时间戳（毫秒）
  /// [format] 格式字符串（yyyy-MM-dd HH:mm:ss）
  ///
  /// 返回: 格式化后的日期字符串
  String formatDate(int timestamp, {String format = 'yyyy-MM-dd HH:mm:ss'}) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return format
        .replaceAll('yyyy', date.year.toString())
        .replaceAll('MM', date.month.toString().padLeft(2, '0'))
        .replaceAll('dd', date.day.toString().padLeft(2, '0'))
        .replaceAll('HH', date.hour.toString().padLeft(2, '0'))
        .replaceAll('mm', date.minute.toString().padLeft(2, '0'))
        .replaceAll('ss', date.second.toString().padLeft(2, '0'));
  }

  /// 休眠（毫秒）
  ///
  /// [ms] 毫秒数
  Future<void> sleep(int ms) async {
    await Future.delayed(Duration(milliseconds: ms));
  }

  // ==================== 文件操作 ====================

  /// 获取本地文件
  ///
  /// [filePath] 相对路径
  ///
  /// 返回: 文件绝对路径
  ///
  /// 对应原项目: JsExtensions.getFile() L566-579
  String getFile(String filePath) {
    final cachePath = FileUtils.cachePath;
    final aPath = filePath.startsWith(path.separator)
        ? path.join(cachePath, filePath.substring(1))
        : path.join(cachePath, filePath);

    // 安全检查：确保路径在允许的范围内
    final safePath = path.dirname(cachePath);
    if (!FileUtils.isInDirectory(aPath, safePath)) {
      throw ArgumentError('非法路径');
    }

    return aPath;
  }

  /// 读取文件为字节数组
  ///
  /// [filePath] 相对路径
  ///
  /// 返回: 字节数组或null
  ///
  /// 对应原项目: JsExtensions.readFile() L581-587
  Uint8List? readFile(String filePath) {
    final file = FileUtils.getFile(filePath);
    if (file.existsSync()) {
      return file.readAsBytesSync();
    }
    return null;
  }

  /// 读取文本文件
  ///
  /// [filePath] 相对路径
  /// [charsetName] 字符编码（可选）
  ///
  /// 返回: 文件内容字符串
  ///
  /// 对应原项目: JsExtensions.readTxtFile() L589-604
  String readTxtFile(String filePath, [String? charsetName]) {
    final file = FileUtils.getFile(filePath);
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      // 指定了编码就按指定编码解，否则自动检测。
      // 这里原先也是只认 gbk/gb2312，与 _decodeBytes 重复且更窄，统一走它。
      if (charsetName != null && charsetName.isNotEmpty) {
        return _decodeBytes(bytes, charsetName);
      }
      // 自动检测编码
      return FileUtils.detectEncodingAndDecode(bytes);
    }
    return '';
  }

  /// 删除本地文件
  ///
  /// [filePath] 相对路径
  ///
  /// 返回: 是否删除成功
  ///
  /// 对应原项目: JsExtensions.deleteFile() L609-612
  bool deleteFile(String filePath) {
    final file = FileUtils.getFile(filePath);
    try {
      file.deleteSync(recursive: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 下载文件
  ///
  /// [url] 下载地址
  ///
  /// 返回: 下载后的文件相对路径
  ///
  /// 对应原项目: JsExtensions.downloadFile() L322-344
  ///
  /// 文件名是 `${MD5Utils.md5Encode16(url)}.${type}`——**16 位**摘要。
  /// 早期写成 32 位的 `md5(url)`，写和读都用的是同一个名字所以功能不受影响，
  /// 但与原项目的缓存文件名不一致（原项目 `cacheFile` 也用 md5Encode16）。
  Future<String?> downloadFile(String url) async {
    try {
      final analyzeUrl = AnalyzeUrl(mUrl: url);
      final bytes = await analyzeUrl.getByteArrayAwait();
      if (bytes.isEmpty) return null;

      final type = analyzeUrl.type ?? FileUtils.getSuffix(url);
      final fileName = '${md5Encode16(url)}.$type';
      final relativePath = await FileUtils.saveCacheFile(
        fileName,
        Uint8List.fromList(bytes),
      );

      return relativePath;
    } catch (e) {
      return null;
    }
  }

  /// 实现16进制字符串转文件（已过时）
  ///
  /// [content] 需要转成文件的16进制字符串
  /// [url] 通过url里的参数来判断文件类型
  ///
  /// 返回: 相对路径
  ///
  /// 对应原项目: JsExtensions.downloadFile(content, url) L353-373
  @Deprecated('使用 downloadFile(url) 替代')
  Future<String?> downloadFileFromHex(String content, String url) async {
    try {
      final analyzeUrl = AnalyzeUrl(mUrl: url);
      final type = analyzeUrl.type;
      if (type == null) return '';

      // 对应原项目: HexUtil.decodeHex(content) 将16进制字符串转为字节数组
      final bytes = decodeHex(content);
      if (bytes.isEmpty) return '';

      final fileName = '${md5Encode16(url)}.$type';
      final relativePath = await FileUtils.saveCacheFile(fileName, bytes);
      return relativePath;
    } catch (e) {
      return '';
    }
  }

  /// 缓存文件（带缓存时间）
  ///
  /// [urlStr] 网络文件链接
  /// [saveTime] 缓存时间（秒），0表示永久
  ///
  /// 返回: 文件内容字符串
  ///
  /// 对应原项目: JsExtensions.cacheFile() L278-300
  Future<String> cacheFile(String urlStr, [int saveTime = 0]) async {
    final key = md5Encode16(urlStr);
    final cachePath = cacheGetFromMemory(key) as String?;

    if (cachePath != null && cachePath.isNotEmpty) {
      final file = FileUtils.getFile(cachePath);
      if (file.existsSync()) {
        return readTxtFile(cachePath);
      }
    }

    // 缓存不存在或文件已删除，重新下载
    final downloadPath = await downloadFile(urlStr);
    if (downloadPath != null && downloadPath.isNotEmpty) {
      log('首次下载 $urlStr >> $downloadPath');
      cachePutSync(key, downloadPath, saveTime: saveTime);
      return readTxtFile(downloadPath);
    }
    return '';
  }

  /// 导入脚本
  ///
  /// [scriptPath] 脚本路径（网络URL或本地相对路径）
  ///
  /// 返回: 脚本内容
  ///
  /// 对应原项目: JsExtensions.importScript() L264-271
  /// 对应原项目 JsExtensions.importScript L264-271：
  /// ```kotlin
  /// val result = when {
  ///     path.startsWith("http") -> cacheFile(path)
  ///     else -> readTxtFile(path)
  /// }
  /// if (result.isBlank()) throw NoStackTraceException("$path 内容获取失败或者为空")
  /// return result
  /// ```
  /// 两处细节对齐：判空是 `isBlank()`（**纯空白也算空**，不只是 isEmpty），
  /// 抛的是 `NoStackTraceException`（原项目用它来避免在调试面板刷无用堆栈）。
  Future<String> importScript(String scriptPath) async {
    final result = scriptPath.startsWith('http')
        ? await cacheFile(scriptPath)
        : readTxtFile(scriptPath);

    if (result.trim().isEmpty) {
      throw NoStackTraceException('$scriptPath 内容获取失败或者为空');
    }
    return result;
  }

  // ==================== 字体处理 ====================

  /// 解析字体数据，返回字体解析类（异步版本）
  ///
  /// [data] 支持URL、本地文件、Base64字符串、字节数组
  /// [useCache] 是否使用缓存（默认true）
  ///
  /// 返回: QueryTTF对象或null
  ///
  /// 对应原项目: JsExtensions.queryTTF() L812-859
  Future<QueryTTF?> queryTTFAsync(dynamic data, [bool useCache = true]) async {
    try {
      Uint8List? fontBytes;

      if (data is String) {
        if (data.startsWith('http')) {
          // URL
          final bytes = await AnalyzeUrl(mUrl: data).getByteArrayAwait();
          fontBytes = Uint8List.fromList(bytes);
        } else if (data.isBase64()) {
          // Base64
          fontBytes = base64DecodeToBytes(data);
        } else {
          // 本地文件
          fontBytes = readFile(data);
        }
      } else if (data is Uint8List) {
        fontBytes = data;
      }

      if (fontBytes == null) return null;

      return QueryTTF(fontBytes);
    } catch (e) {
      return null;
    }
  }

  /// 解析字体数据，返回字体解析类（同步版本）
  ///
  /// [data] 支持 URL、本地文件、Base64 字符串、字节数组
  /// [useCache] 是否使用缓存（默认 true）
  ///
  /// 返回: QueryTTF 对象或 null
  ///
  /// 上游 `queryTTF` 的 URL 分支走 AnalyzeUrl.getByteArray；同步版本此前
  /// 直接把 URL 当本地路径读，字体反混淆类书源在同步脚本里会失败。
  QueryTTF? queryTTF(dynamic data, [bool useCache = true]) {
    try {
      Uint8List? fontBytes;

      if (data is String) {
        final text = data.trim();
        if (text.startsWith('http://') || text.startsWith('https://')) {
          final r = RustSyncHttp.request(
            text,
            timeout: const Duration(seconds: 30),
          );
          if (r != null && r.code == 200) {
            fontBytes = Uint8List.fromList(r.bodyBytes);
          }
        } else if (text.isBase64()) {
          fontBytes = base64DecodeToBytes(text);
        } else {
          fontBytes = readFile(text);
        }
      } else if (data is Uint8List) {
        fontBytes = data;
      }

      if (fontBytes == null) return null;

      return QueryTTF(fontBytes);
    } catch (e) {
      return null;
    }
  }

  /// 解析字体Base64数据,返回字体解析类（已过时）
  ///
  /// [data] Base64字体数据
  ///
  /// 返回: QueryTTF对象或null
  ///
  /// 对应原项目: JsExtensions.queryBase64TTF() L798-805
  @Deprecated('使用 queryTTF(data) 替代')
  QueryTTF? queryBase64TTF(String? data) {
    // 对应原项目: queryBase64TTF 方法已过时,请使用 queryTTF(Any) 替代
    return queryTTF(data);
  }

  /// 字体替换
  ///
  /// [text] 包含错误字体的内容
  /// [errorQueryTTF] 错误的字体
  /// [correctQueryTTF] 正确的字体
  /// [filter] 是否过滤错误字体中不存在的字符
  ///
  /// 返回: 替换后的文本
  ///
  /// 对应原项目: JsExtensions.replaceFont() L867-910
  String replaceFont(
    String text,
    QueryTTF? errorQueryTTF,
    QueryTTF? correctQueryTTF, [
    bool filter = false,
  ]) {
    if (errorQueryTTF == null || correctQueryTTF == null) {
      return text;
    }

    // 对应原项目 `JsExtensions.kt:874` 的 `text.toStringArray()`
    // ——按**码位**切分（原项目注释：这里不能用 toCharArray，因为有些文字占多个字节）。
    final contentArray = <String>[];
    // 原项目是 `s.codePointAt(0)`：元素本身就是一个码位，所以直接记下来即可。
    // 改前写成 `s.codeUnitAt(0)`，非 BMP 字符（emoji、CJK 扩展 B）会拿到
    // 高位代理（0xD842 之类的值）而不是完整码位，查字形必然查错。
    final codePoints = <int>[];

    for (final rune in text.runes) {
      contentArray.add(String.fromCharCode(rune));
      codePoints.add(rune);
    }

    for (var index = 0; index < contentArray.length; index++) {
      final oldCode = codePoints[index];

      // 忽略正常的空白字符（对应原项目 isBlankUnicode 判断）
      if (errorQueryTTF.isBlankUnicode(oldCode)) {
        continue;
      }

      // 删除轮廓数据不存在的字符
      var glyf = errorQueryTTF.getGlyfByUnicode(oldCode);
      // 轮廓数据指向保留索引0时视为不存在（对应原项目 getGlyfIdByUnicode == 0）
      if (errorQueryTTF.getGlyfIdByUnicode(oldCode) == 0) {
        glyf = null;
      }
      if (filter && glyf == null) {
        contentArray[index] = '';
        continue;
      }

      // 使用轮廓数据反查Unicode（对应原项目 correctQueryTTF.getUnicodeByGlyf）
      if (glyf != null) {
        final code = correctQueryTTF.getUnicodeByGlyf(glyf);
        if (code != 0) {
          // 对应原项目 `String(intArray, 0, 1)`：int 是**码位**而非码元，
          // 所以这里用单数 `fromCharCode`（实测 `fromCharCodes([0x20B9F])`
          // 结果相同，但语义上单码位写法才对得上）。
          contentArray[index] = String.fromCharCode(code);
        }
      }
    }

    return contentArray.join();
  }

  // ==================== 系统功能 ====================

  /// 打开 URL 确认对话框
  ///
  /// 对应原项目: JsExtensions.openUrl() L985-1001
  ///
  /// [url] URL 地址
  /// [mimeType] MIME 类型（可选）
  void openUrl(String url, {String? mimeType}) {
    // 参数验证（对应原项目 Line 991）
    if (url.length >= 64 * 1024) {
      throw ArgumentError('openUrl parameter url too long');
    }

    // 获取书源（对应原项目 Line 993）
    if (source == null) {
      throw StateError('openUrl source cannot be null');
    }

    // 启动 OpenUrlConfirmActivity（对应原项目 Line 994-1000）
    unawaited(
      AppNavigator.instance?.showOpenUrlConfirm(
        uri: url,
        mimeType: mimeType,
        sourceOrigin: source.getKey?.call() ?? '',
        sourceName: source.getTag?.call() ?? '',
        sourceType: source.getSourceType?.call() ?? 1,
      ),
    );
  }

  /// 用指定书源打开搜索页
  ///
  /// 对应上游 `JsExtensions.searchBook(key, bookSource)` →
  /// `SearchActivity.start(context, bookSource)`：搜索范围锁定到该书源。
  ///
  /// JS 侧调用形态是 `java.searchBook(k, source)`，第二个参数是发现页脚本里
  /// 的 `source` 对象（含 bookSourceUrl / bookSourceName），到 Dart 桥是 Map。
  /// 取不到时退回「全局搜索」，不会让按钮完全失效。
  bool searchBook(dynamic key, [dynamic bookSource]) {
    final keyword = key?.toString().trim() ?? '';
    if (keyword.isEmpty) return false;

    String? scope;
    if (bookSource is Map) {
      final url = bookSource['bookSourceUrl']?.toString() ?? '';
      if (url.isNotEmpty) {
        final name = (bookSource['bookSourceName']?.toString() ?? '')
            .replaceAll(':', '');
        scope = '$name::$url';
      }
    }

    final context = appNavigatorKey.currentContext;
    if (context == null) return false;
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SearchScreen(searchScope: scope, query: keyword),
        ),
      ),
    );
    return true;
  }

  /// 打开内置视频播放器
  ///
  /// 对应上游 `JsExtensions.openVideoPlayer(url, title[, isFloat])`：
  /// 书源解析出直链后直接唤起播放页，不需要书籍实体。
  /// UI 依赖集中放在这里，JsBridge 只负责转发参数。
  bool openVideoPlayer(dynamic url, [dynamic title, dynamic isFloat]) {
    final link = url?.toString().trim() ?? '';
    if (link.isEmpty) return false;
    final context = appNavigatorKey.currentContext;
    if (context == null) return false;
    final floating = isFloat == true || isFloat == 'true';
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VideoUrlPlayerActivity(
            url: link,
            title: title?.toString(),
            isFloat: floating,
          ),
        ),
      ),
    );
    return true;
  }

  /// 弹窗提示
  ///
  /// [msg] 提示消息
  ///
  /// 对应原项目: JsExtensions.toast() L938-941
  void toast(dynamic msg) {
    final sourceTag = _getSourceTag();
    final message = '$sourceTag: ${msg.toString()}';
    _showToast(message);
  }

  /// 弹窗提示（长时）
  ///
  /// [msg] 提示消息
  ///
  /// 对应原项目: JsExtensions.longToast() L946-949
  void longToast(dynamic msg) {
    final sourceTag = _getSourceTag();
    final message = '$sourceTag: ${msg.toString()}';
    _showToast(message, duration: const Duration(seconds: 4));
  }

  /// 输出调试日志
  ///
  /// [msg] 日志消息
  ///
  /// 返回: 原始消息
  ///
  /// 对应原项目: JsExtensions.log() L954-961
  dynamic log(dynamic msg) {
    final message = msg?.toString() ?? 'null';
    AppLog().putDebug(message);
    return msg;
  }

  /// 输出对象类型
  ///
  /// [any] 对象
  ///
  /// 对应原项目: JsExtensions.logType() L966-972
  void logType(dynamic any) {
    if (any == null) {
      log('null');
    } else {
      log(any.runtimeType.toString());
    }
  }

  /// 生成UUID
  ///
  /// 返回: UUID字符串
  ///
  /// 对应原项目: JsExtensions.randomUUID() L977-979
  String randomUUID() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0F) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3F) | 0x80; // variant is 10xx
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  // ==================== 补充缺失方法（对齐原项目）====================

  /// 获取Cookie
  ///
  /// [url] URL地址
  /// [name] Cookie名称（可选）
  ///
  /// 返回: Cookie值
  ///
  /// 对应原项目: JsExtensions.getCookie() L305-315
  String? getCookie(String url, [String? name]) {
    if (name != null) {
      // 获取指定名称的Cookie（对应原项目 CookieStore.getKey）
      return cookieStore.getCookie('$url:$name');
    } else {
      // 获取整个域的Cookie（对应原项目 CookieStore.getCookie）
      return cookieStore.getCookie(url);
    }
  }

  /// 网络GET请求（对应原项目 JsExtensions.kt L378-394）
  /// 注意：方法名为 httpGet 以避免与 BaseSource.get 配置方法冲突
  Future<Map<String, dynamic>?> httpGet(
    String urlStr, {
    Map<String, String>? headers,
    int? timeout,
  }) async {
    try {
      final analyzeUrl = AnalyzeUrl(mUrl: urlStr, headerMapF: headers);
      final response = await analyzeUrl.getStrResponseAwait();
      return {
        'statusCode': response.code,
        'body': response.body,
        'headers': response.headers,
        'url': response.url,
        'callTime': response.callTime,
      };
    } catch (e) {
      return {
        'statusCode': 0,
        'body': 'Error: $e',
        'headers': {},
        'url': urlStr,
        'callTime': 0,
      };
    }
  }

  /// 网络HEAD请求（对应原项目 JsExtensions.kt L399-415）
  /// HEAD 请求只返回响应头，不返回响应体，更省流量
  Future<Map<String, dynamic>?> head(
    String urlStr, {
    Map<String, String>? headers,
    int? timeout,
  }) async {
    try {
      final dio = HttpHelper().dio;
      final response = await dio.head(
        urlStr,
        options: Options(
          headers: headers,
          followRedirects: false,
          receiveTimeout: timeout != null
              ? Duration(milliseconds: timeout)
              : null,
        ),
      );
      return {
        'statusCode': response.statusCode ?? 0,
        'body': '',
        'headers': response.headers.map.map(
          (k, v) => MapEntry(k, v.join('; ')),
        ),
        'url': response.realUri.toString(),
      };
    } catch (e) {
      return {
        'statusCode': 0,
        'body': 'Error: $e',
        'headers': {},
        'url': urlStr,
        'callTime': 0,
      };
    }
  }

  /// 网络POST请求（对应原项目 JsExtensions.kt L420-437）
  Future<Map<String, dynamic>?> post(
    String urlStr, {
    Map<String, String>? headers,
    String? body,
    int? timeout,
  }) async {
    try {
      final analyzeUrl = AnalyzeUrl(mUrl: urlStr, headerMapF: headers);
      // 设置 POST 方法和 body
      analyzeUrl.method = 'POST';
      analyzeUrl.body = body;
      final response = await analyzeUrl.getStrResponseAwait();
      return {
        'statusCode': response.code,
        'body': response.body,
        'headers': response.headers,
        'url': response.url,
        'callTime': response.callTime,
      };
    } catch (e) {
      return {
        'statusCode': 0,
        'body': 'Error: $e',
        'headers': {},
        'url': urlStr,
        'callTime': 0,
      };
    }
  }

  /// 使用WebView获取资源（对应原项目 JsExtensions.kt L188-202）
  Future<String?> webViewGetSourceAsync(
    String? html,
    String? url,
    String? js,
    String sourceRegex,
  ) async {
    try {
      final context = appNavigatorKey.currentContext;
      if (context == null) return null;

      final headerMap = _getSourceHeaderMap();

      final response = await BackstageWebViewHelper.sniffResource(
        context: context,
        url: url ?? '',
        sourceRegex: sourceRegex,
        headerMap: headerMap,
      );
      return response.body;
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 使用WebView获取资源（带sourceRegex）
  ///
  /// [html] 直接用webView载入的html, 如果html为空直接访问url
  /// [url] html内如果有相对路径的资源不传入url访问不了
  /// [js] 用来取返回值的js语句, 没有就返回整个源代码
  /// [sourceRegex] 资源URL匹配正则
  ///
  /// 返回: js获取的内容
  ///
  /// 对应原项目: JsExtensions.webViewGetSource() L188-202
  Future<String?> webViewGetSource(
    String? html,
    String? url,
    String? js,
    String sourceRegex, {
    int delayTime = 0,
    bool cacheFirst = false,
  }) async {
    try {
      final context = appNavigatorKey.currentContext;
      if (context == null) return null;

      final headerMap = _getSourceHeaderMap();
      final tag = _getSourceKey();

      final response = await BackstageWebViewHelper.execute(
        context: context,
        url: url,
        html: html,
        javaScript: js,
        sourceRegex: sourceRegex,
        headerMap: headerMap,
        tag: tag,
        delayTime: delayTime,
        cacheFirst: cacheFirst,
      );
      return response.body;
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 使用WebView获取跳转URL
  ///
  /// [html] 直接用webView载入的html, 如果html为空直接访问url
  /// [url] html内如果有相对路径的资源不传入url访问不了
  /// [js] 用来取返回值的js语句, 没有就返回整个源代码
  /// [overrideUrlRegex] 跳转URL匹配正则
  ///
  /// 返回: 跳转URL
  ///
  /// 对应原项目: JsExtensions.webViewGetOverrideUrl() L207-226
  Future<String?> webViewGetOverrideUrl(
    String? html,
    String? url,
    String? js,
    String overrideUrlRegex,
  ) async {
    try {
      final context = appNavigatorKey.currentContext;
      if (context == null) return null;

      final headerMap = _getSourceHeaderMap();
      final tag = _getSourceKey();

      final response = await BackstageWebViewHelper.execute(
        context: context,
        url: url,
        html: html,
        javaScript: js,
        overrideUrlRegex: overrideUrlRegex,
        headerMap: headerMap,
        tag: tag,
      );
      return response.body;
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 打开半屏内置浏览器（对应上游 `JsExtensions.showBrowser`）
  ///
  /// 与 [startBrowser] 的区别：本方法只做**展示**（登录、过验证、预填表单），
  /// 不保存网页源码、成功后也不重取；载体是半屏的 BottomWebViewDialog，
  /// 而不是全屏验证页。
  ///
  /// - [html] 非空时直接加载 HTML 字符串（上游用于注入伪造页面）
  /// - [preloadJs] 在首个页面 `onPageStarted` 时注入（设 cookie / 填表单 / 反检测）
  /// - [config] 上游 BottomSheet 行为配置（JSON），见 [_parseShowBrowserConfig]
  void showBrowser(
    String url, {
    String? html,
    String? preloadJs,
    String? config,
  }) {
    final context = appNavigatorKey.currentContext;
    if (context == null) return;
    final settings = _parseShowBrowserConfig(config);
    unawaited(
      showBottomWebViewSheet(
        context,
        url: url,
        html: html,
        preloadJs: preloadJs,
        heightFactor: settings.heightFactor,
        isDismissible: settings.isDismissible,
      ),
    );
  }

  /// 解析上游 `BottomWebViewDialog.Config` 中本端能落地的字段
  ///
  /// 上游 Config 是 BottomSheetBehavior 的全量配置（`state` / `peekHeight` /
  /// `isHideable` / `setHalfExpandedRatio` / `setExpandedOffset` …）。Flutter 的
  /// modal bottom sheet 没有「折叠 / 半展开」两态，因此只取影响观感的两项：
  /// - `setHalfExpandedRatio`（0..1）→ 弹窗高度比例
  /// - `isHideable` → 是否允许下滑关闭
  /// 其余字段记一条日志后忽略，避免静默丢弃。
  ({double heightFactor, bool isDismissible}) _parseShowBrowserConfig(
    String? config,
  ) {
    var heightFactor = 0.75;
    var isDismissible = true;
    if (config == null || config.trim().isEmpty) {
      return (heightFactor: heightFactor, isDismissible: isDismissible);
    }
    try {
      final decoded = jsonDecode(config);
      if (decoded is! Map) {
        return (heightFactor: heightFactor, isDismissible: isDismissible);
      }
      final ratio = decoded['setHalfExpandedRatio'];
      if (ratio is num && ratio > 0) {
        heightFactor = ratio.toDouble().clamp(0.2, 1.0);
      }
      final hideable = decoded['isHideable'];
      if (hideable is bool) isDismissible = hideable;
      const supported = {'setHalfExpandedRatio', 'isHideable'};
      final ignored = decoded.keys
          .map((key) => key.toString())
          .where((key) => !supported.contains(key))
          .toList(growable: false);
      if (ignored.isNotEmpty) {
        AppLog().put('showBrowser config 暂不支持的字段：${ignored.join(', ')}');
      }
    } catch (e) {
      AppLog().put('showBrowser config 解析失败：$e', error: e);
    }
    return (heightFactor: heightFactor, isDismissible: isDismissible);
  }

  /// 启动浏览器（对应原项目 JsExtensions.kt L228-252）
  /// 使用内置浏览器打开链接，手动验证网站防爬
  void startBrowser(
    String url, {
    String title = '',
    bool useSystemReader = false,
  }) {
    unawaited(
      SourceVerificationHelp.startBrowser(
        sourceKey: _getSourceKey(),
        sourceName: _getSourceTag(),
        url: url,
        title: title,
      ),
    );
  }

  /// 启动浏览器并等待结果（对应原项目 JsExtensions.kt L241-251）
  Future<StrResponse> startBrowserAwait(
    String url, {
    String title = '',
    bool refetchAfterSuccess = true,
  }) async {
    final body = await SourceVerificationHelp.getVerificationResult(
      sourceKey: _getSourceKey(),
      url: url,
      title: title,
      useBrowser: true,
      refetchAfterSuccess: refetchAfterSuccess,
    );
    return StrResponse(url: url, code: 200, message: 'OK', body: body);
  }

  /// 打开图片验证码对话框，等待返回验证结果
  /// （对应原项目 JsExtensions.kt L256-259）
  Future<String> getVerificationCode(String imageUrl) async {
    return await SourceVerificationHelp.getVerificationResult(
      sourceKey: _getSourceKey(),
      url: imageUrl,
      title: '',
      useBrowser: false,
    );
  }

  /// 获取WebView的UserAgent（对应原项目 JsExtensions.kt L555-579）
  /// 由 webview_all 的控制器读取默认 UserAgent
  String? getWebViewUA() {
    // 返回与 HttpHelper 一致的默认 UserAgent
    // 对应原项目 WebSettings.getDefaultUserAgent(appCtx)
    return HttpHelper.defaultUserAgent;
  }

  /// 解压文件（对应原项目 JsExtensions.unArchiveFile L646-652）
  ///
  /// 原项目：
  /// ```kotlin
  /// if (zipPath.isEmpty()) return ""
  /// val zipFile = getFile(zipPath)
  /// return ArchiveUtils.deCompress(zipFile.absolutePath).let {
  ///     ArchiveUtils.TEMP_FOLDER_NAME + File.separator + MD5Utils.md5Encode16(zipFile.name)
  /// }
  /// ```
  /// 解压目录固定是 `<cache>/ArchiveTemp/<md5Encode16(文件名)>`
  ///（`ArchiveUtils.TEMP_FOLDER_NAME = "ArchiveTemp"`，
  /// `getCacheFolderFileDoc(name, TEMP_PATH)` 用 `md5Encode16` 建子目录），
  /// 返回的是**相对路径** `ArchiveTemp/<md5>`——书源拿到后通常再传给
  /// `getTxtInFolder` / `readFile`，由 `FileUtils.getFile()` 解析回 cachePath。
  ///
  /// 早期这里把 zipPath 去掉扩展名当解压目录（仍是相对路径，会落到**进程 CWD**
  /// 而不是缓存目录），返回又多套了一层 `cache/`，两侧对不上——
  /// 解压出来的文件根本读不到。
  ///
  /// 注：原项目用 libarchive，zip/7z/rar/tar/gz 通吃；本端的
  /// `ArchiveUtils.unzip` 只支持 zip（7z / rar 的能力缺口另记）。
  ///
  /// **必须是同步方法**：原项目
  /// `fun unzipFile(zipPath: String): String = unArchiveFile(zipPath)` 在 Rhino 里
  /// 同步返回路径，书源写 `var dir = java.unzipFile(path);` 期望拿到字符串。
  /// 本端若注册成异步，JS 拿到的是 Promise，`getTxtInFolder(dir)` 会直接失效。
  /// 解压是纯本地 IO，走 [ArchiveUtils.unzipSync] 即可同步完成。
  String unArchiveFile(String zipPath) {
    if (zipPath.isEmpty) return '';
    try {
      final zipFile = FileUtils.getFile(zipPath);
      if (!zipFile.existsSync()) return '';

      final folderName = md5Encode16(path.basename(zipFile.path));
      final destPath = path.join(
        FileUtils.cachePath,
        _archiveTempFolderName,
        folderName,
      );
      ArchiveUtils.unzipSync(zipFile.path, destPath);

      return '$_archiveTempFolderName/$folderName';
    } catch (e) {
      log('unArchiveFile error: $e');
      return '';
    }
  }

  /// 解压ZIP文件（对应原项目 JsExtensions.unzipFile L619-621）
  String unzipFile(String zipPath) {
    return unArchiveFile(zipPath);
  }

  /// 解压7z文件（对应原项目 JsExtensions.un7zFile L627-629）
  String un7zFile(String zipPath) {
    return unArchiveFile(zipPath);
  }

  /// 解压RAR文件（对应原项目 JsExtensions.unrarFile L635-637）
  String unrarFile(String zipPath) {
    // RAR 格式支持有限，尝试使用 archive 包
    return unArchiveFile(zipPath);
  }

  /// 获取文件夹中的文本文件（对应原项目 JsExtensions.kt L659-675）
  /// 读取文件夹内所有文本文件内容，用换行连接
  String getTxtInFolder(String folderPath, {String? charset}) {
    if (folderPath.isEmpty) return '';
    try {
      final fileEntity = FileUtils.getFile(folderPath);
      final folder = Directory(fileEntity.path);
      if (!folder.existsSync()) return '';

      final contents = StringBuffer();
      final files = folder.listSync();
      for (final f in files) {
        if (f is File) {
          try {
            final bytes = f.readAsBytesSync();
            final content = charset != null && charset.isNotEmpty
                ? _decodeBytes(Uint8List.fromList(bytes), charset)
                : FileUtils.detectEncodingAndDecode(Uint8List.fromList(bytes));
            contents.writeln(content);
          } catch (_) {
            // 跳过无法读取的文件
          }
        }
      }

      // 删除最后的换行符（对应原项目 contents.deleteCharAt）
      var result = contents.toString();
      if (result.endsWith('\n')) {
        result = result.substring(0, result.length - 1);
      }

      // 删除临时文件夹（对应原项目 FileUtils.delete）
      try {
        folder.deleteSync(recursive: true);
      } catch (_) {}

      return result;
    } catch (e) {
      return '';
    }
  }

  /// 获取ZIP文件中的字符串内容（对应原项目 JsExtensions.kt L683-692）
  String? getZipStringContent(
    String zipPath,
    String entryPath, [
    String? charsetName,
  ]) {
    final byteArray = getZipByteArrayContent(zipPath, entryPath);
    if (byteArray == null) return '';
    return _decodeByteArray(byteArray, charsetName);
  }

  /// 获取RAR文件中的字符串内容（对应原项目 JsExtensions.kt L700-709）
  /// RAR 格式支持有限，使用 archive 包尝试解析
  String? getRarStringContent(
    String rarPath,
    String entryPath, [
    String? charsetName,
  ]) {
    final byteArray = getRarByteArrayContent(rarPath, entryPath);
    if (byteArray == null) return '';
    return _decodeByteArray(byteArray, charsetName);
  }

  /// 获取7z文件中的字符串内容（对应原项目 JsExtensions.kt L717-726）
  /// 7z 格式支持有限，使用 archive 包尝试解析
  String? get7zStringContent(
    String path7z,
    String entryPath, [
    String? charsetName,
  ]) {
    final byteArray = get7zByteArrayContent(path7z, entryPath);
    if (byteArray == null) return '';
    return _decodeByteArray(byteArray, charsetName);
  }

  /// 获取ZIP文件中的字节数组内容（对应原项目 JsExtensions.kt L734-754）
  Uint8List? getZipByteArrayContent(String zipPath, String entryPath) {
    try {
      final bytes = _resolveArchiveBytes(zipPath);
      if (bytes == null) return null;

      final archive = ZipDecoder().decodeBytes(bytes);
      for (final file in archive) {
        if (file.name == entryPath && file.isFile) {
          return Uint8List.fromList(file.content as List<int>);
        }
      }
      log('getZipContent 未发现内容');
      return null;
    } catch (e) {
      log('getZipByteArrayContent error: $e');
      return null;
    }
  }

  /// 获取RAR文件中的字节数组内容（对应原项目 JsExtensions.kt L762-772）
  /// RAR 格式 archive 包不原生支持，尝试作为 ZIP 解析
  Uint8List? getRarByteArrayContent(String rarPath, String entryPath) {
    try {
      final bytes = _resolveArchiveBytes(rarPath);
      if (bytes == null) return null;

      // archive 包不直接支持 RAR，尝试多种解码器
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        for (final file in archive) {
          if (file.name == entryPath && file.isFile) {
            return Uint8List.fromList(file.content as List<int>);
          }
        }
      } catch (_) {}

      // 平台限制：RAR 格式需要 LibArchiveUtils 等第三方支持，
      // pub.dev 的 rar 包不支持 Windows 平台，当前仅支持 ZIP 兼容格式
      log('getRarByteArrayContent: RAR 格式支持有限');
      return null;
    } catch (e) {
      log('getRarByteArrayContent error: $e');
      return null;
    }
  }

  /// 获取7z文件中的字节数组内容（对应原项目 JsExtensions.kt L780-790）
  /// 7z 格式 archive 包不原生支持，尝试作为 ZIP 解析
  Uint8List? get7zByteArrayContent(String path7z, String entryPath) {
    try {
      final bytes = _resolveArchiveBytes(path7z);
      if (bytes == null) return null;

      // archive 包不直接支持 7z，尝试多种解码器
      try {
        final archive = ZipDecoder().decodeBytes(bytes);
        for (final file in archive) {
          if (file.name == entryPath && file.isFile) {
            return Uint8List.fromList(file.content as List<int>);
          }
        }
      } catch (_) {}

      // 平台限制：7z 格式需要 LibArchiveUtils 等第三方支持，
      // pub.dev 中无 7z 解压包，当前仅支持 ZIP 兼容格式
      log('get7zByteArrayContent: 7z 格式支持有限');
      return null;
    } catch (e) {
      log('get7zByteArrayContent error: $e');
      return null;
    }
  }

  /// 章节编号转换（对应原项目 JsExtensions.kt L916-924）
  /// 章节数转数字（对应原项目 JsExtensions.toNumChapter）
  ///
  /// 原项目（旧版 L916-923 / LegadoTeam 版 L1167-1174）：
  /// ```kotlin
  /// fun toNumChapter(s: String?): String? {
  ///     s ?: return null
  ///     val matcher = AppPattern.titleNumPattern.matcher(s)   // "(第)(.+?)(章)"
  ///     if (matcher.find()) {
  ///         val intStr = StringUtils.stringToInt(matcher.group(2))
  ///         return "${matcher.group(1)}${intStr}${matcher.group(3)}"
  ///     }
  ///     return s
  /// }
  /// ```
  /// 作用是把「第一百二十三章」里的**中文数字章节号归一成阿拉伯数字**
  /// （`第123章`），供章节排序/去重使用。
  /// 数字转换复用 [StringUtils.stringToInt]（全角转半角 + 去空白 +
  /// `int.tryParse`，失败才走 [StringUtils.chineseNumToInt]）。
  ///
  /// 早期这里被写成了「数字串补零到 maxLength」的**双参数**版本，签名和语义
  /// 都与原项目不同：书源 `java.toNumChapter(name)` 只传一个参数，
  /// maxLength 恒为 null，中文数字也根本没被转换——等于整个方法失效。
  String? toNumChapter(String? s) {
    if (s == null) return null;

    // AppPattern.titleNumPattern = Pattern.compile("(第)(.+?)(章)")
    final m = _titleNumPattern.firstMatch(s);
    if (m == null) return s;

    return '${m.group(1)}${StringUtils.stringToInt(m.group(2))}${m.group(3)}';
  }

  /// 对应原项目 `AppPattern.titleNumPattern`（`AppPattern.kt:22`）
  static final RegExp _titleNumPattern = RegExp('(第)(.+?)(章)');

  /// 构造URL对象（对应原项目 JsExtensions.kt L927-933）
  ///
  /// [urlStr] URL地址
  /// [baseUrl] 基础URL（可选，用于解析相对路径）
  ///
  /// 返回: 包含URL信息的Map（对应原项目 JsURL 对象）
  ///
  /// 原项目 `JsURL.kt:16-41` 用 `java.net.URL` 解析，所以这里也走 [JavaUrl]
  /// （java.net.URL 的移植）而不是 dart:core 的 Uri —— 差异见
  /// `lib/utils/java_url.dart` 的文档头。最典型的一处是 **origin 的端口**：
  /// 原项目 `URL.getPort()` 未指定端口时返回 **-1**，判据 `port > 0` 不成立，
  /// 所以 `http://a.com` 的 origin 是 `http://a.com`；
  /// 而 `Uri.port` 会返回默认端口（http=80 / https=443），
  /// 用同样的判据会算成 `http://a.com:80` —— 书源里 `origin` 拼出来的地址就错了。
  Map<String, dynamic> toURL(String urlStr, [String? baseUrl]) {
    try {
      final JavaUrl mUrl;
      if (baseUrl != null && baseUrl.isNotEmpty) {
        // 对应原项目 JsURL.kt:17-19: URL(URL(baseUrl), url)
        mUrl = JavaUrl.resolve(JavaUrl.parse(baseUrl), urlStr);
      } else {
        // 对应原项目 JsURL.kt:21: URL(url)
        mUrl = JavaUrl.parse(urlStr);
      }

      // 对应原项目 JsURL.kt:23
      final host = mUrl.host ?? '';
      // 对应原项目 JsURL.kt:24-28
      final origin = mUrl.port > 0
          ? '${mUrl.protocol}://$host:${mUrl.port}'
          : '${mUrl.protocol}://$host';
      // 对应原项目 JsURL.kt:29
      final pathname = mUrl.path ?? '';
      final query = mUrl.query;

      return {
        'protocol': mUrl.protocol,
        'host': host,
        'port': mUrl.port,
        'path': pathname,
        'pathname': pathname,
        'origin': origin,
        'query': query ?? '',
        // 对应 JsURL.kt:31 的 query?.let —— 没有 query 时是 **null** 而不是空 map
        'searchParams': query == null ? null : _parseSearchParams(query),
        'queryParameters': query == null ? null : _parseSearchParams(query),
        'fragment': mUrl.ref ?? '',
      };
    } catch (e) {
      return {'error': 'Invalid URL: $urlStr'};
    }
  }

  /// 解析 query 串为参数 map（对应原项目 JsURL 的 searchParams）
  ///
  /// 原项目 `JsURL.kt:33-38`：
  /// ```kotlin
  /// query.split("&").forEach {
  ///     val x = it.split("=", limit = 2)
  ///     if (x.size == 2) map[x[0]] = URLDecoder.decode(x[1], "utf-8")
  /// }
  /// ```
  ///
  /// 与 Dart 内建 `Uri.queryParameters` 的三点差别（改前直接用它，结果不对）：
  /// 1. `+` 解码为空格（`java.net.URLDecoder` 语义，`Uri` 不认 `+`）；
  /// 2. 没有 `=` 的参数（如 `?a`）**忽略**，而不是映射成空串；
  /// 3. 值里的 `=` 保留（`limit = 2` 只切一次，`?a=b=c` -> `a` = `b=c`）。
  static Map<String, String> _parseSearchParams(String query) {
    final map = <String, String>{};
    if (query.isEmpty) return map;
    for (final part in query.split('&')) {
      final x = splitWithLimit(part, '=', 2);
      if (x.length == 2) {
        map[x[0]] = UrlEncoder.javaUrlDecode(x[1], 'utf-8');
      }
    }
    return map;
  }

  /// 获取Android ID（对应原项目 JsExtensions.kt L981-983）
  /// 使用 device_info_plus 获取设备标识
  Future<String?> androidId() async {
    try {
      final deviceInfo = DeviceInfoPlugin();
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfo.androidInfo;
        return androidInfo.id;
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfo.iosInfo;
        return iosInfo.identifierForVendor;
      } else if (Platform.isWindows) {
        final windowsInfo = await deviceInfo.windowsInfo;
        return windowsInfo.deviceId;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ==================== 私有方法 ====================

  /// 提取URL字符串
  String _extractUrl(dynamic url) {
    if (url is List) {
      return url.isNotEmpty ? url.first.toString() : '';
    }
    return url?.toString() ?? '';
  }

  /// UUID片段生成
  String _uuidPart(int value) {
    final hex = (value & 0xFFFF).toRadixString(16).padLeft(4, '0');
    return hex.length > 4 ? hex.substring(0, 4) : hex;
  }

  /// MD5编码16位（对应原项目 MD5Utils.md5Encode16）
  String md5Encode16(String str) {
    final fullMd5 = md5(str);
    return fullMd5.substring(8, 24);
  }

  /// 获取源Key
  String _getSourceKey() {
    return source?.getKey?.call() ?? '';
  }

  /// 获取源Tag
  ///
  /// 上游 `toast` 的文案是 `"${getTag()}: $msg"`。正常情况下 [source] 已由
  /// 调用方绑定到当前书源（发现页作用域在 `_getExploreScope` 里赋值），
  /// 提示会显示成「🔐📂159txt小说(多线路): 当前网址: …」。
  ///
  /// 若某些上下文确实拿不到书源（此时 tag 为 null），回退成上游网页/JS
  /// 上下文的通用 tag `js`，避免出现「: 消息」这种无主语的冒号。
  String _getSourceTag() {
    final tag = source?.getTag?.call();
    return (tag == null || tag.isEmpty) ? 'js' : tag;
  }

  /// 获取源请求头
  Map<String, String>? _getSourceHeaderMap() {
    try {
      return source?.getHeaderMap?.call(true) as Map<String, String>?;
    } catch (_) {
      return null;
    }
  }

  /// 判断是否为目录
  // bool _isDirectory(FileSystemEntity entity) {
  //   return entity is Directory;
  // }

  /// 解码字节数组（自动检测编码或指定编码）
  String _decodeByteArray(Uint8List bytes, [String? charsetName]) {
    if (charsetName != null && charsetName.isNotEmpty) {
      return _decodeBytes(bytes, charsetName);
    }
    return FileUtils.detectEncodingAndDecode(bytes);
  }

  /// 按指定编码解码字节数组
  /// （对应原项目 `String(byteArray, Charset.forName(charsetName))`）
  ///
  /// 原项目传什么编码名都能解析；这里原先只认 `gbk`/`gb2312`，
  /// 其余（书源写 `shift_jis`、`euc-jp`、`utf-16` …）一律按 UTF-8 解，
  /// 等于**书源指定的编码被静默忽略**，表现为整段乱码。
  ///
  /// 改用 `charset` 包的 [Charset.getByName]（约 330 个编码名，大小写不敏感），
  /// 与 `http_utils._getEncoding` 保持同一套解析。
  /// 已知限制：`big5` 该包没有实现，仍会降级到 UTF-8。
  String _decodeBytes(Uint8List bytes, String charsetName) {
    final encoding = AppCharset.getByName(charsetName, utf8) ?? utf8;
    try {
      return encoding.decode(bytes);
    } catch (_) {
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  /// 解析压缩文件的字节数据（支持URL或十六进制字符串）
  Uint8List? _resolveArchiveBytes(String urlOrHex) {
    // 判断是否为URL
    if (_isAbsUrl(urlOrHex)) {
      // URL 需要异步下载，同步方法无法处理
      // 对应原项目: AnalyzeUrl(url).getByteArray()
      return null;
    }

    // 尝试作为十六进制字符串解码（对应原项目 HexUtil.decodeHex）
    try {
      final cleaned = urlOrHex.replaceAll(_nonHexCharRegex, '');
      if (cleaned.length % 2 != 0) return null;
      final bytes = <int>[];
      for (var i = 0; i < cleaned.length; i += 2) {
        bytes.add(int.parse(cleaned.substring(i, i + 2), radix: 16));
      }
      return Uint8List.fromList(bytes);
    } catch (_) {
      return null;
    }
  }

  /// 判断是否为绝对URL（对应原项目 JsExtensions.kt Line 735/763/781/826: url.isAbsUrl()）
  ///
  /// 注意 http/https 前缀判断是**大小写不敏感**的（StringExtensions.kt Line 36-39）。
  bool _isAbsUrl(String str) => str.isAbsUrl();

  /// 显示Toast（通过 ScaffoldMessenger）
  void _showToast(
    String message, {
    Duration duration = const Duration(seconds: 2),
  }) {
    final context = appNavigatorKey.currentContext;
    if (context == null) {
      // 没有界面上下文（启动早期 / 页面已销毁）：至少留痕，
      // 否则书源里的 java.toast 表现为「完全没反应」。
      AppLog().put('toast（无界面上下文）: $message');
      return;
    }
    // 脚本可能在帧构建/布局期间求值，此时直接 showSnackBar 会抛
    // "setState() or markNeedsBuild() called during build" —— 异常被上层
    // 吞掉后就是「点了按钮没有任何提示」。推迟到当前帧结束再弹。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final messenger = ScaffoldMessenger.maybeOf(
        appNavigatorKey.currentContext ?? context,
      );
      if (messenger == null) {
        AppLog().put('toast（无 ScaffoldMessenger）: $message');
        return;
      }
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(content: Text(message), duration: duration),
      );
    });
  }
}
