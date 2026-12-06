/// JS桥接层
///
/// 将JsExtensions方法注册到QuickJS引擎
///
/// 基于quickjs包的实际API实现
library;

import 'dart:async';
import 'dart:typed_data';

import 'dart:convert'; // utf8, base64Decode

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../constants/event_bus.dart'; // EventBus / postEvent
import '../helpers/config/app_config.dart'; // AppConfig.blockSourceNavigation
import 'source/source_navigation_policy.dart'; // SourceNavigationPolicy
import 'crypto/symmetric_crypto.dart'; // SymmetricCrypto
import 'js_intl.dart'; // JsIntl（完整 ICU 数据）
import 'crypto/asymmetric_crypto.dart'; // AsymmetricCrypto（RSA）
import 'crypto/sign.dart'; // Sign
import '../models/analyze_rule/query_ttf.dart';
import '../models/debug.dart'; // Debug.log（java.log 输出到调试面板）
import '../models/batch_content_context.dart';
import '../utils/url_encoder.dart';
import './js_extensions.dart';
import 'config/js_config_bridge.dart'; // 阅读配置 / 主题配置读取
import 'source_lock.dart'; // 进程级 singleFlight / lock / tick 状态
import 'sync_webview.dart'; // java.webView 的全平台同步通道
import 'webview_prerender.dart'; // worker 求值时的阻塞式真实渲染
import '../utils/js_engine/isolate_gate.dart'; // RemoteBridgeCollector

/// 这几个桥对齐上游 CacheManager：未命中返回 null 而不是空串。
///
/// 书源 jsLib 里常见 `JSON.parse(cache.get(key))`，上游拿到 null 时
/// JSON.parse(null) 得到 null；本端若返回 '' 会抛 Unexpected end of JSON input。
/// 其它桥（尤其 java.get/source.get）上游未命中就是 ''，不能一起改。
const Set<String> _nullableStringBridges = <String>{
  'cacheGet',
  'cacheGetFromMemory',
  'cacheGetFile',
};

/// JsExtensions 的包装类，用于实例化
///
/// 因为 JsExtensions 是 mixin，不能直接实例化
class _JsExtensionsWrapper with JsExtensions {
  // 空的包装类，只是为了能够实例化 JsExtensions mixin
}

/// JS桥接管理器
class JsBridge {
  final dynamic _engine; // 支持JavascriptRuntime或其他引擎
  final JsExtensions jsExt; // 公开访问

  /// 对象引用存储（对应原项目 Rhino JS 引擎直接传递 Java 对象的能力）
  ///
  /// QuickJS 无法直接在 JS 与 Dart 之间传递复杂对象（如 QueryTTF），
  /// 使用此 Map 存储 Dart 对象，返回引用 ID 给 JS。
  /// JS 端通过引用 ID 检索原始 Dart 对象。
  final Map<int, dynamic> _objectStore = {};

  /// 下一个对象引用 ID
  int _nextObjectId = 0;

  /// 本引擎创建的加密句柄，随 JsBridge 生命周期释放。
  final Set<String> _ownedCryptoHandles = <String>{};

  /// 当前批量正文上下文（对应上游 `JsExtensions.getBatchContext()`）
  ///
  /// 非空时 `java.cacheContent(chapter, content)` 才可用；
  /// 为空时按上游语义抛「只能在批量正文规则中调用」。
  BatchContentContext? batchContext;

  JsBridge(this._engine, {JsExtensions? jsExt})
    : jsExt = jsExt ?? _JsExtensionsWrapper();

  /// 注册所有JsExtensions方法到JS环境（异步版本 - 用于JsEngine）
  Future<void> registerAll() async {
    _registerCommonMethods();
    _registerNetworkMethods();
    _registerWebViewMethods();
    _registerFileMethods();
    _registerEncodingMethods();
    _registerArchiveMethods();
    _registerTtfMethods();
    _registerOtherMethods();
    _registerSourceExtensionMethods();

    // ==================== console对象 ====================

    // 在JS中创建console对象（同步）
    _engine.evaluate('''
      if (typeof console === 'undefined') {
        var console = {
          log: function(msg) {
            sendMessage('ConsoleLog', String(msg));
          },
          error: function(msg) {
            sendMessage('ConsoleError', String(msg));
          }
        };
      }
    ''');

    _register('consoleLog', (args) {
      return null;
    });

    _register('consoleError', (args) {
      return null;
    });
  }

  /// 注册所有JsExtensions方法到JS环境（同步版本 - 用于NativeJsEngine）
  void registerAllSync() {
    _registerCommonMethods();
    _registerNetworkMethods();
    _registerWebViewMethods();
    _registerFileMethods();
    _registerEncodingMethods();
    _registerArchiveMethods();
    _registerTtfMethods();
    _registerOtherMethods();
    _registerSourceExtensionMethods();
    // createSymmetricCrypto / createAsymmetricCrypto / createSign
    //（返回句柄供 JS 包装成对象）
    registerSymmetricCryptoFactory(jsExt);
    registerAsymmetricCryptoFactory();

    // 注意：同步版本不注册console对象，因为需要await eval
    // 如果需要console，可以在Dart代码中手动注入
  }

  /// 注册网络请求方法
  void _registerNetworkMethods() {
    // ajax - 访问网络，返回String
    _registerAsync('ajax', (args) => jsExt.ajax(_parseArgs(args)));
    _registerAsync('ajaxAsync', (args) => jsExt.ajaxAsync(_parseArgs(args)));

    // ajaxAll - 并发访问网络，返回Array<StrResponse>
    // 同步版本无法执行真正的同步IO，注册异步版本
    _registerAsync('ajaxAll', (args) async {
      final urlList = _getStringList(args);
      return await jsExt.ajaxAllAsync(urlList);
    });
    _registerAsync('ajaxAllAsync', (args) async {
      final urlList = _getStringList(args);
      return await jsExt.ajaxAllAsync(urlList);
    });

    // ajaxTestAll - 并发访问并返回响应数组（上游 ajaxTestAll(urlList, timeout)）
    // 源校验/测速脚本常用 `java.ajaxTestAll(urls, 5000)[0].code()`
    _registerAsync('ajaxTestAll', (args) async {
      // 第二个参数是 timeout，不能进 url 列表：_getStringList 会把整个
      // 入参数组当成列表（连 timeout 一起当 URL 请求）。
      final urlList = _getStringList(_getArgAt(args, 0));
      final timeout = _getIntAt(args, 1);
      return await jsExt.ajaxTestAllAsync(urlList, timeout);
    });

    // connect - 访问网络，返回StrResponse
    // 同步版本无法执行真正的同步IO，仅注册异步版本
    // 平台限制：QuickJS 同步方法无法执行真正的同步IO，同步版本返回null
    _registerAsync('connect', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final header = _getNullableString(args, 1);
      return await jsExt.connectAsync(urlStr, header: header);
    });
    _registerAsync('connectAsync', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final header = _getNullableString(args, 1);
      return await jsExt.connectAsync(urlStr, header: header);
    });

    // get - Jsoup GET 请求（对应原项目 get(urlStr, headers)）
    _registerAsync('get', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final headers = _getHeaderMap(args, 1);
      return await jsExt.httpGet(urlStr, headers: headers);
    });

    // head - Jsoup HEAD 请求（对应原项目 head(urlStr, headers)）
    _registerAsync('head', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final headers = _getHeaderMap(args, 1);
      return await jsExt.head(urlStr, headers: headers);
    });

    // post - Jsoup POST 请求（对应原项目 post(urlStr, body, headers)）
    _registerAsync('post', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final body = _getNullableString(args, 1);
      final headers = _getHeaderMap(args, 2);
      return await jsExt.post(urlStr, headers: headers, body: body);
    });
  }

  /// 注册WebView方法
  void _registerWebViewMethods() {
    // webView - 使用webView访问网络
    _registerAsync(
      // 上游：webView(html, url, js) / webView(html, url, js, cacheFirst)
      'webView',
      (args) => jsExt.webView(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
        cacheFirst: _getBoolAt(args, 3),
      ),
    );
    _registerAsync(
      'webViewAsync',
      (args) => jsExt.webViewAsync(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
        cacheFirst: _getBoolAt(args, 3),
      ),
    );

    // webViewGetSource - 带 sourceRegex 的 WebView 获取源码
    // 上游签名：webViewGetSource(html, url, js, sourceRegex, cacheFirst, delayTime)
    _registerAsync(
      'webViewGetSource',
      (args) => jsExt.webViewGetSource(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
        _getNullableString(args, 3) ?? '',
        cacheFirst: _getBoolAt(args, 4),
        delayTime: _getIntAt(args, 5),
      ),
    );

    // webViewGetOverrideUrl - 获取 overrideUrl
    _registerAsync(
      'webViewGetOverrideUrl',
      (args) => jsExt.webViewGetOverrideUrl(
        _getNullableString(args, 0),
        _getNullableString(args, 1),
        _getNullableString(args, 2),
        _getNullableString(args, 3) ?? '',
      ),
    );
  }

  /// 注册文件操作方法
  void _registerFileMethods() {
    // downloadFile - 下载文件到缓存
    _registerAsync('downloadFile', (args) async {
      final url = _getNullableString(args, 0) ?? '';
      // 检查是否有第二个参数（16进制内容，已过时的重载）
      final content = _getNullableString(args, 1);
      if (content != null && content.isNotEmpty) {
        // 对应原项目 downloadFile(content, url) 已过时重载
        return await jsExt.downloadFileFromHex(content, url);
      }
      return await jsExt.downloadFile(url);
    });

    // readFile - 读取文件为字节数组
    _register('readFile', (args) {
      final filePath = _getNullableString(args, 0) ?? '';
      return jsExt.readFile(filePath);
    });

    // readTxtFile - 读取文本文件
    _register('readTxtFile', (args) {
      final filePath = _getNullableString(args, 0) ?? '';
      final charset = _getNullableString(args, 1);
      return jsExt.readTxtFile(filePath, charset);
    });

    // deleteFile - 删除本地文件
    _register('deleteFile', (args) {
      final filePath = _getNullableString(args, 0) ?? '';
      return jsExt.deleteFile(filePath);
    });

    // cacheFile - 缓存文件
    _registerAsync('cacheFile', (args) async {
      final urlStr = _getNullableString(args, 0) ?? '';
      final saveTime = _getIntAt(args, 1);
      return await jsExt.cacheFile(urlStr, saveTime);
    });

    // importScript - 导入脚本
    _registerAsync('importScript', (args) async {
      final scriptPath = _getNullableString(args, 0) ?? '';
      return await jsExt.importScript(scriptPath);
    });
  }

  /// 注册编码/解码方法
  void _registerEncodingMethods() {
    // strToBytes - 字符串转字节数组（2个重载）
    _register('strToBytes', (args) {
      final str = _getNullableString(args, 0) ?? '';
      final charset = _getNullableString(args, 1);
      if (charset != null && charset.isNotEmpty) {
        return jsExt.strToBytes(str, charset);
      }
      return jsExt.strToBytes(str);
    });

    // bytesToStr - 字节数组转字符串
    _register('bytesToStr', (args) {
      final bytes = _getByteArray(args, 0);
      if (bytes == null) return '';
      final uint8Bytes = Uint8List.fromList(bytes);
      final charset = _getNullableString(args, 1);
      if (charset != null && charset.isNotEmpty) {
        return jsExt.bytesToStr(uint8Bytes, charset);
      }
      return jsExt.bytesToStr(uint8Bytes);
    });

    // base64Decode - 3个重载（无参、charset、flags）
    _register('base64Decode', (args) {
      final str = _getNullableString(args, 0) ?? '';
      // 根据第二个参数类型判断调用哪个重载
      final secondArg = _getArgAt(args, 1);
      if (secondArg == null) {
        return jsExt.base64Decode(str);
      }
      if (secondArg is int) {
        // base64Decode(str, flags)
        return jsExt.base64DecodeWithFlags(str, secondArg);
      }
      // base64Decode(str, charset)
      return jsExt.base64DecodeWithCharset(str, secondArg.toString());
    });

    // base64DecodeToByteArray - 2个重载
    _register('base64DecodeToByteArray', (args) {
      final str = _getNullableString(args, 0);
      final flags = _getIntAt(args, 1);
      return jsExt.base64DecodeToByteArray(str, flags);
    });

    // base64Encode - 2个重载（无参、flags）
    _register('base64Encode', (args) {
      final str = _getNullableString(args, 0) ?? '';
      final flags = _getArgAt(args, 1);
      if (flags is int) {
        return jsExt.base64EncodeWithFlags(str, flags);
      }
      return jsExt.base64Encode(str);
    });

    // hexDecodeToByteArray - 十六进制解码为字节数组
    _register('hexDecodeToByteArray', (args) {
      final hex = _getNullableString(args, 0) ?? '';
      return jsExt.hexDecodeToByteArray(hex);
    });

    // hexDecodeToString - 十六进制解码为字符串
    _register('hexDecodeToString', (args) {
      final hex = _getNullableString(args, 0) ?? '';
      return jsExt.hexDecodeToString(hex);
    });

    // hexEncodeToString - 字符串编码为十六进制
    _register('hexEncodeToString', (args) {
      final str = _getNullableString(args, 0) ?? '';
      return jsExt.hexEncodeToString(str);
    });
  }

  /// 注册压缩/解压方法
  void _registerArchiveMethods() {
    // 解压族：原项目在 Rhino 里是**同步**返回路径字符串
    //（`fun unzipFile(zipPath: String): String`），书源不会写 await。
    // 注册成异步会让 `var dir = java.unzipFile(p)` 拿到 Promise，
    // 后续 getTxtInFolder(dir) 直接失效。解压是纯本地 IO，改同步注册。
    _register('unzipFile', (args) {
      final zipPath = _getNullableString(args, 0) ?? '';
      return jsExt.unzipFile(zipPath);
    });

    _register('un7zFile', (args) {
      final zipPath = _getNullableString(args, 0) ?? '';
      return jsExt.un7zFile(zipPath);
    });

    _register('unrarFile', (args) {
      final zipPath = _getNullableString(args, 0) ?? '';
      return jsExt.unrarFile(zipPath);
    });

    _register('unArchiveFile', (args) {
      final zipPath = _getNullableString(args, 0) ?? '';
      return jsExt.unArchiveFile(zipPath);
    });

    // getZipByteArrayContent - 获取 ZIP 内文件字节数组
    _register('getZipByteArrayContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      return jsExt.getZipByteArrayContent(url, path);
    });

    // getRarByteArrayContent - 获取 RAR 内文件字节数组
    _register('getRarByteArrayContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      return jsExt.getRarByteArrayContent(url, path);
    });

    // get7zByteArrayContent - 获取 7z 内文件字节数组
    _register('get7zByteArrayContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      return jsExt.get7zByteArrayContent(url, path);
    });

    // getZipStringContent - 获取 ZIP 内文件字符串内容
    _register('getZipStringContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      final charset = _getNullableString(args, 2);
      return jsExt.getZipStringContent(url, path, charset);
    });

    // getRarStringContent - 获取 RAR 内文件字符串内容
    _register('getRarStringContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      final charset = _getNullableString(args, 2);
      return jsExt.getRarStringContent(url, path, charset);
    });

    // get7zStringContent - 获取 7z 内文件字符串内容
    _register('get7zStringContent', (args) {
      final url = _getNullableString(args, 0) ?? '';
      final path = _getNullableString(args, 1) ?? '';
      final charset = _getNullableString(args, 2);
      return jsExt.get7zStringContent(url, path, charset);
    });
  }

  /// 注册TTF字体方法
  void _registerTtfMethods() {
    // queryBase64TTF - 查询 Base64 TTF（已过时）
    _register('queryBase64TTF', (args) {
      final data = _getNullableString(args, 0);
      final result = jsExt.queryBase64TTF(data);
      return result != null ? _storeObject(result) : null;
    });

    // queryTTF - 查询 TTF 字体（2个重载）
    // 返回对象引用 ID，JS 端将其作为不透明字符串传递给 replaceFont
    _register('queryTTF', (args) {
      final data = _getArgAt(args, 0);
      final useCacheArg = _getArgAt(args, 1);
      final useCache = useCacheArg is! bool || useCacheArg;
      final result = jsExt.queryTTF(data, useCache);
      return result != null ? _storeObject(result) : null;
    });

    // queryTTFAsync - 异步版本
    _registerAsync('queryTTFAsync', (args) async {
      final data = _getArgAt(args, 0);
      final useCacheArg = _getArgAt(args, 1);
      final useCache = useCacheArg is! bool || useCacheArg;
      final result = await jsExt.queryTTFAsync(data, useCache);
      return result != null ? _storeObject(result) : null;
    });

    // replaceFont - 替换字体（2个重载）
    // 从参数中检索 QueryTTF 对象引用，对应原项目直接传递 QueryTTF Java 对象
    _register('replaceFont', (args) {
      final text = _getNullableString(args, 0) ?? '';
      final errorQueryTTF = _retrieveObject(_getArgAt(args, 1)) as QueryTTF?;
      final correctQueryTTF = _retrieveObject(_getArgAt(args, 2)) as QueryTTF?;
      final filterArg = _getArgAt(args, 3);
      final filter = filterArg == true || filterArg == 'true';
      return jsExt.replaceFont(text, errorQueryTTF, correctQueryTTF, filter);
    });

    // QueryTTF 对象的方法（上游 QueryTTF.java 的公开方法）。
    // 句柄仍由 _storeObject / _retrieveObject 管理，JS 侧负责把句柄包成
    // 带方法的对象，调用时把句柄传回来。
    QueryTTF? ttfAt(args) => _retrieveObject(_getArgAt(args, 0)) as QueryTTF?;
    _register(
      'ttfGetGlyfById',
      (args) => ttfAt(args)?.getGlyfById(_getIntAt(args, 1)) ?? '',
    );
    _register(
      'ttfGetGlyfIdByUnicode',
      (args) => ttfAt(args)?.getGlyfIdByUnicode(_getIntAt(args, 1)) ?? -1,
    );
    _register(
      'ttfGetGlyfByUnicode',
      (args) => ttfAt(args)?.getGlyfByUnicode(_getIntAt(args, 1)) ?? '',
    );
    _register('ttfGetUnicodeByGlyf', (args) {
      final glyph = _getNullableString(args, 1) ?? '';
      return ttfAt(args)?.getUnicodeByGlyf(glyph) ?? -1;
    });
    _register(
      'ttfIsBlankUnicode',
      (args) => ttfAt(args)?.isBlankUnicode(_getIntAt(args, 1)) ?? false,
    );
  }

  /// 注册其他方法
  void _registerOtherMethods() {
    // toURL - 转换为 JsURL（2个重载）
    _register('toURL', (args) {
      final urlStr = _getNullableString(args, 0) ?? '';
      final baseUrl = _getNullableString(args, 1);
      final result = jsExt.toURL(urlStr, baseUrl);
      // 上游 JsURL 用 java.net.URL 解析，非法 URL 直接抛异常；此前返回
      // {'error': ...} 会让书源拿到一个看起来有效的对象，错误被延后暴露。
      if (result.containsKey('error')) {
        throw StateError(result['error'].toString());
      }
      return result;
    });

    // androidId - 获取 Android ID
    _registerAsync('androidId', (args) async {
      return await jsExt.androidId();
    });

    // getCookie - 获取Cookie
    _register('getCookie', (args) {
      final tag = _getNullableString(args, 0) ?? '';
      final key = _getNullableString(args, 1);
      return jsExt.getCookie(tag, key);
    });

    // getWebViewUA - 获取WebView UA
    _register('getWebViewUA', (args) {
      return jsExt.getWebViewUA();
    });

    // htmlFormat - HTML格式化
    _register('htmlFormat', (args) {
      return jsExt.htmlFormat(_getString(args));
    });

    // t2s - 繁体转简体。
    // 规则里是同步调用的，注册为异步会让 JS 拿到 Promise 而非文本，
    // 故这里保持同步注册。
    _register('t2s', (args) {
      return jsExt.t2s(_getString(args));
    });

    // s2t - 简体转繁体。与上面的 t2s 同理：必须**同步**注册。
    // 原项目 `fun s2t(text: String): String`（JsExtensions.kt:551）是同步的，
    // 书源写 `var t = java.s2t(x)` 期望拿到字符串；异步注册会让它拿到 Promise。
    // 早期只有 t2s 改成了同步，s2t 漏了，同一族两种注册方式。
    _register('s2t', (args) {
      return jsExt.s2t(_getString(args));
    });

    // timeFormatUTC - 格式化UTC时间
    _register('timeFormatUTC', (args) {
      final time = _getIntAt(args, 0);
      final format = _getNullableString(args, 1) ?? 'yyyy-MM-dd HH:mm:ss';
      final sh = _getIntAt(args, 2);
      return jsExt.timeFormatUTC(time, format, sh);
    });

    // timeFormat - 时间格式化
    _register('timeFormat', (args) {
      return jsExt.timeFormat(_getInt(args));
    });

    // toNumChapter - 章节数转数字
    // 原项目只有 `toNumChapter(s: String?)` 一个参数（JsExtensions.kt:916），
    // 早期这里按「补零到 maxLength」的双参数版本传参，语义不对。
    _register('toNumChapter', (args) {
      return jsExt.toNumChapter(_getNullableString(args, 0));
    });

    // randomUUID - 生成UUID
    _register('randomUUID', (args) {
      return jsExt.randomUUID();
    });

    // startBrowser - 启动浏览器
    _register('startBrowser', (args) {
      // 禁止网页跳转开启时抑制书源脚本的网页跳转
      // （对应上游 SourceNavigationBridge，保留发现/订阅/手动登录/详情正文）
      if (SourceNavigationPolicy.shouldSuppress(
        AppConfig.instance.blockSourceNavigation,
      )) {
        return null;
      }
      final url = _getNullableString(args, 0) ?? '';
      final title = _getNullableString(args, 1) ?? '';
      jsExt.startBrowser(url, title: title);
      return null;
    });

    // showBrowser - 半屏内置浏览器（对应上游 JsExtensions.showBrowser）
    //
    // 与 startBrowser 的区别：startBrowser 是「书源验证」——全屏页、保存网页
    // 源码、成功后重取；showBrowser 只是展示：半屏弹窗，可带 html / preloadJs /
    // 高度配置。书源用它在登录或过验证时弹小窗，混用验证页会多出保存源码的
    // 副作用，所以必须是独立桥而不是复用 startBrowser。
    _register('showBrowser', (args) {
      if (SourceNavigationPolicy.shouldSuppress(
        AppConfig.instance.blockSourceNavigation,
      )) {
        return null;
      }
      final url = _getNullableString(args, 0) ?? '';
      final html = _getNullableString(args, 1);
      final preloadJs = _getNullableString(args, 2);
      final config = _getNullableString(args, 3);
      jsExt.showBrowser(url, html: html, preloadJs: preloadJs, config: config);
      return null;
    });

    // startBrowserAwait - 启动浏览器并等待结果
    _registerAsync('startBrowserAwait', (args) async {
      if (SourceNavigationPolicy.shouldSuppress(
        AppConfig.instance.blockSourceNavigation,
      )) {
        return null;
      }
      final url = _getNullableString(args, 0) ?? '';
      final title = _getNullableString(args, 1) ?? '';
      return await jsExt.startBrowserAwait(url, title: title);
    });

    // getVerificationCode - 获取验证码
    _registerAsync('getVerificationCode', (args) async {
      final imageUrl = _getNullableString(args, 0) ?? '';
      return await jsExt.getVerificationCode(imageUrl);
    });

    // openUrl - 打开URL
    _register('openUrl', (args) {
      // 禁止网页跳转开启时抑制书源脚本的网页跳转（对应上游 blockSourceNavigation）
      if (SourceNavigationPolicy.shouldSuppress(
        AppConfig.instance.blockSourceNavigation,
      )) {
        return null;
      }
      final url = _getNullableString(args, 0) ?? '';
      final mimeType = _getNullableString(args, 1);
      jsExt.openUrl(url, mimeType: mimeType);
      return null;
    });

    // toast - 弹窗提示
    _register('toast', (args) {
      jsExt.toast(_getArgAt(args, 0));
      return null;
    });

    // longToast - 弹窗提示（长时）
    _register('longToast', (args) {
      jsExt.longToast(_getArgAt(args, 0));
      return null;
    });

    // logType - 输出对象类型
    _register('logType', (args) {
      jsExt.logType(_getArgAt(args, 0));
      return null;
    });

    // getTxtInFolder - 获取文件夹中的文本文件
    _register('getTxtInFolder', (args) {
      final folderPath = _getNullableString(args, 0) ?? '';
      return jsExt.getTxtInFolder(folderPath);
    });
  }

  /// 注册通用方法（编码、JSON、字符串、工具等）
  void _registerCommonMethods() {
    // ==================== 编码工具 ====================
    // 注意: base64Encode/base64Decode 已移至 _registerEncodingMethods 支持重载

    // MD5/SHA
    _register('md5', (args) => jsExt.md5(_getString(args)));
    // md5Encode / md5Encode16：原项目 JsExtensions 的方法名就是这两个，
    // 书源普遍写 java.md5Encode(...)。此前只注册了 md5，
    // 导致 java.md5Encode 为 undefined 而静默取到空值。
    _register('md5Encode', (args) => jsExt.md5Encode(_getString(args)));
    _register('md5Encode16', (args) => jsExt.md5Encode16(_getString(args)));

    // getFile - 获取本地文件绝对路径（原项目 JsExtensions.getFile）
    _register('getFile', (args) => jsExt.getFile(_getString(args)));

    // utf8ToGbk
    _register('utf8ToGbk', (args) => jsExt.utf8ToGbk(_getString(args)));

    // ===== Intl（借 Dart 的 intl 包获得完整 ICU 数据）=====
    // JS 侧 polyfill 会优先调用这两个方法，失败时才回退到自身实现。
    _register('intlFormatDateTime', (args) {
      if (args is List && args.length >= 3) {
        final locale = args[0]?.toString() ?? '';
        final opts = args[1]?.toString() ?? '';
        final millis = args[2] is num
            ? (args[2] as num).toDouble()
            : double.tryParse(args[2].toString()) ?? 0;
        final tz = args.length > 3 && args[3] == true;
        return JsIntl.formatDateTime(
          locale,
          opts,
          millis,
          withTimeZoneName: tz,
        );
      }
      return '';
    });
    _register('intlFormatNumber', (args) {
      if (args is List && args.length >= 3) {
        final locale = args[0]?.toString() ?? '';
        final opts = args[1]?.toString() ?? '';
        final v = args[2] is num
            ? args[2] as num
            : num.tryParse(args[2].toString()) ?? 0;
        return JsIntl.formatNumber(locale, opts, v);
      }
      return '';
    });

    // ===== AES（对应原项目 JsEncodeUtils 的 8 个方法 + args 变体）=====
    // 参数顺序：data/str, key, transformation, iv
    (String, String, String, String) aesArgs(dynamic args) {
      if (args is List && args.length >= 4) {
        return (
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
          args[2]?.toString() ?? '',
          args[3]?.toString() ?? '',
        );
      }
      return ('', '', '', '');
    }

    _register('aesDecodeToByteArray', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesDecodeToByteArray(s, k, t, i);
    });
    _register('aesDecodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesDecodeToString(s, k, t, i);
    });
    _register('aesBase64DecodeToByteArray', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesBase64DecodeToByteArray(s, k, t, i);
    });
    _register('aesBase64DecodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesBase64DecodeToString(s, k, t, i);
    });
    _register('aesEncodeToByteArray', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesEncodeToByteArray(s, k, t, i);
    });
    _register('aesEncodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesEncodeToString(s, k, t, i);
    });
    _register('aesEncodeToBase64ByteArray', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesEncodeToBase64ByteArray(s, k, t, i);
    });
    _register('aesEncodeToBase64String', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.aesEncodeToBase64String(s, k, t, i);
    });
    _register('aesDecodeArgsBase64Str', (args) {
      if (args is List && args.length >= 5) {
        return jsExt.aesDecodeArgsBase64Str(
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
          args[2]?.toString() ?? '',
          args[3]?.toString() ?? '',
          args[4]?.toString() ?? '',
        );
      }
      return null;
    });

    // ===== DES / 3DES / AES(args) =====
    // 4 参：data/str, key, transformation, iv
    _register('desDecodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.desDecodeToString(s, k, t, i);
    });
    _register('desBase64DecodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.desBase64DecodeToString(s, k, t, i);
    });
    _register('desEncodeToString', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.desEncodeToString(s, k, t, i);
    });
    _register('desEncodeToBase64String', (args) {
      final (s, k, t, i) = aesArgs(args);
      return jsExt.desEncodeToBase64String(s, k, t, i);
    });
    // 5 参：data, key, mode, padding, iv
    (String, String, String, String, String) args5(dynamic args) {
      if (args is List && args.length >= 5) {
        return (
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
          args[2]?.toString() ?? '',
          args[3]?.toString() ?? '',
          args[4]?.toString() ?? '',
        );
      }
      return ('', '', '', '', '');
    }

    _register('aesEncodeArgsBase64Str', (args) {
      final (d, k, m, p, i) = args5(args);
      return jsExt.aesEncodeArgsBase64Str(d, k, m, p, i);
    });
    _register('tripleDESDecodeStr', (args) {
      final (d, k, m, p, i) = args5(args);
      return jsExt.tripleDESDecodeStr(d, k, m, p, i);
    });
    _register('tripleDESDecodeArgsBase64Str', (args) {
      final (d, k, m, p, i) = args5(args);
      return jsExt.tripleDESDecodeArgsBase64Str(d, k, m, p, i);
    });
    _register('tripleDESEncodeBase64Str', (args) {
      final (d, k, m, p, i) = args5(args);
      return jsExt.tripleDESEncodeBase64Str(d, k, m, p, i);
    });
    _register('tripleDESEncodeArgsBase64Str', (args) {
      final (d, k, m, p, i) = args5(args);
      return jsExt.tripleDESEncodeArgsBase64Str(d, k, m, p, i);
    });

    // ===== 摘要 / HMAC =====
    _register('digestHex', (args) {
      if (args is List && args.length >= 2) {
        return jsExt.digestHex(
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
        );
      }
      return '';
    });
    _register('digestBase64Str', (args) {
      if (args is List && args.length >= 2) {
        return jsExt.digestBase64Str(
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
        );
      }
      return '';
    });
    // 原项目方法名首字母大写，注册名保持一致
    _register('HMacHex', (args) {
      if (args is List && args.length >= 3) {
        return jsExt.hmacHex(
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
          args[2]?.toString() ?? '',
        );
      }
      return '';
    });
    _register('HMacBase64', (args) {
      if (args is List && args.length >= 3) {
        return jsExt.hmacBase64(
          args[0]?.toString() ?? '',
          args[1]?.toString() ?? '',
          args[2]?.toString() ?? '',
        );
      }
      return '';
    });
    _register('sha256', (args) => jsExt.sha256(_getString(args)));
    _register('sha1', (args) => jsExt.sha1(_getString(args)));

    // URL
    //
    // 原项目里 `encodeURI` 是两个不同的东西，不能混为一谈：
    //
    // 1. 书源 JS **裸写** `encodeURI(x)` -> Rhino 的 ECMAScript 标准全局函数。
    //    因为 `RhinoScriptEngine.getRuntimeScope` 执行了
    //    `bindings.prototype = cx.initStandardObjects()`，标准全局函数可用，
    //    而 bindings 里只有 `java`/`result`/`baseUrl` 等，没有 encodeURI。
    //    legava 的注册方式是 `var encodeURI = function(){}`，会**覆盖**引擎原生
    //    函数，所以这里必须自己实现 ECMAScript 语义，不能沿用
    //    Uri.encodeComponent（后者会把 `/` `:` `?` `&` `=` `#` 全编码掉）。
    _register('encodeURI', (args) => UrlEncoder.jsEncodeUri(_getString(args)));

    // 2. `java.encodeURI(x[, enc])` -> JsExtensions（java.net.URLEncoder 语义）。
    //    原项目 JsExtensions.kt:527/535 有单参和 (str, enc) 两个重载，
    //    Dart 不支持重载，故另起注册名 javaEncodeURI。
    _register('javaEncodeURI', (args) {
      final list = _asArgsList(args);
      if (list.length >= 2) {
        return jsExt.encodeURIWithCharset(
          list[0]?.toString() ?? '',
          list[1]?.toString() ?? 'UTF-8',
        );
      }
      return jsExt.encodeURI(_getString(args));
    });
    // 与 encodeURI 同理：书源 JS 裸写 `decodeURI(x)` 走 ECMAScript 标准全局函数，
    // 语义是「只解 encodeURI 会编码的字符」——`%3B`（`;`）保持原样。
    //
    // 改前注册的是 `jsExt.decodeURI`，而它是 `Uri.decodeComponent`，对应 JS 的
    // **decodeURIComponent**（全部解），会把 encodeURI 保留的 `;,/?:@&=+$#`
    // 一并解开，与上面的 encodeURI 不对称：`decodeURI(encodeURI(x))` 不再等于 x。
    _register('decodeURI', (args) => UrlEncoder.jsDecodeUri(_getString(args)));

    // 部分第三方书源用裸 decode(s) 解 Base64 内容（常见于加密发现规则，
    // 如 JSON.parse(decode(fl_content))）。上游未内置该全局函数，但脚本
    // 自行定义前若被局部作用域遮蔽就会抛 "decode is not a function"。
    // 这里补一个全局兜底：解不出时原样返回，避免把明文也当成错误。
    _register('decode', (args) {
      final s = _getString(args);
      try {
        final decoded = jsExt.base64Decode(s);
        return decoded.isEmpty ? s : decoded;
      } catch (_) {
        return s;
      }
    });

    // escape
    _register('escape', (args) => jsExt.escape(_getString(args)));

    // HTML
    _register('htmlEncode', (args) => jsExt.htmlEncode(_getString(args)));
    _register('htmlDecode', (args) => jsExt.htmlDecode(_getString(args)));

    // Unicode
    _register('unicodeEscape', (args) => jsExt.unicodeEscape(_getString(args)));
    _register(
      'unicodeUnescape',
      (args) => jsExt.unicodeUnescape(_getString(args)),
    );

    // ==================== JSON处理 ====================

    _register('JSONStringify', (args) => jsExt.jsonStringify(args));
    _register('JSONParse', (args) => jsExt.jsonParse(_getString(args)));

    // ==================== 字符串处理 ====================

    _register('isJson', (args) => jsExt.isJson(_getString(args)));
    _register('isJsonObject', (args) => jsExt.isJsonObject(_getString(args)));
    _register('isJsonArray', (args) => jsExt.isJsonArray(_getString(args)));

    // ==================== 工具方法 ====================

    _register('uuid', (args) => jsExt.uuid());
    _register('timestamp', (args) => jsExt.timestamp());

    _register('formatDate', (args) {
      if (args is Map) {
        final ts = _getInt(args['timestamp'] ?? args[0]);
        final format = args['format'] ?? args[1] ?? 'yyyy-MM-dd HH:mm:ss';
        return jsExt.formatDate(ts, format: format);
      }
      return jsExt.formatDate(_getInt(args));
    });

    // 对齐上游 JsExtensions.log：书源里的 java.log(...) 写入调试面板，
    // 供规则排查使用。
    _register('log', (args) {
      final msg = _getArgAt(args, 0)?.toString() ?? '';
      if (msg.isEmpty) return null;
      final sourceUrl = jsExt.source?.bookSourceUrl ?? '';
      Debug.log(sourceUrl: sourceUrl, msg: msg);
      return null;
    });
  }

  /// 注册书源扩展方法（getTag / refresh* / reLoginView / open）
  ///
  /// 这些方法对应上游 JsExtensions.kt 的通用能力，不依赖具体规则上下文，
  /// 因此放在公共桥接层，规则作用域、JS 单文件源、BaseSource.evalJS 都能用。
  void _registerSourceExtensionMethods() {
    // 配置读取 / 内置播放器：上游 JsExtensions 的 @JavascriptInterface，
    // 不依赖规则上下文，任何脚本作用域都能调用。之前只注册在 AnalyzeRule，
    // 发现页/jsLib 里调用会直接 ReferenceError。
    _register('javaGetReadBookConfig', (args) => jsReadBookConfigJson());
    _register('javaGetThemeMode', (args) => jsThemeMode());
    _register('javaGetThemeConfig', (args) => jsThemeConfigJson());
    _register('javaOpenVideoPlayer', (args) {
      final list = args is List ? args : <dynamic>[args];
      if (list.isEmpty) return false;
      return jsExt.openVideoPlayer(
        list[0],
        list.length > 1 ? list[1] : null,
        list.length > 2 ? list[2] : false,
      );
    });

    // java.webView 的全平台同步通道。
    //
    // 上游用 runBlocking 等 Android WebView 渲染完再同步返回 HTML；本端
    // QuickJS 与 WebView 同在主 isolate，阻塞会把渲染的事件循环冻住。
    // 因此同步调用先返回内容（渲染缓存 / HTTP 源码），同时在后台触发一次
    // 真实渲染写入缓存，后续同步调用即可拿到渲染后 HTML。
    _register('syncWebView', (args) {
      final list = args is List ? args : <dynamic>[args];
      String? at(int i) => list.length > i ? list[i]?.toString() : null;
      final url = at(1);
      final javaScript = at(2);
      // worker isolate 求值：主 isolate 事件循环是自由的，可以真正等一次
      // WebView 渲染再回写结果——动态拼出来的 URL 也能在同一次同步调用里
      // 拿到渲染后 HTML，与上游 runBlocking + WebView 严格等价。
      if (SyncWebView.blockingRenderDepth > 0) {
        return WebViewPrerender.renderNow(
          html: at(0),
          url: url,
          javaScript: javaScript,
          sourceUrl: jsExt.source?.getKey?.call()?.toString() ?? '',
        );
      }
      final result = SyncWebView.fetch(
        html: at(0),
        url: url,
        javaScript: javaScript,
        cacheFirst:
            list.length > 3 &&
            (list[3] == true || list[3]?.toString() == 'true'),
        sourceUrl: jsExt.source?.getKey?.call()?.toString() ?? '',
      );
      // 已经命中渲染缓存就不必再弹一次后台 WebView
      final alreadyRendered =
          url != null &&
          (SyncWebView.hasRendered(url, javaScript) ||
              SyncWebView.hasRendered(url, null));
      if (url != null && url.isNotEmpty && !alreadyRendered) {
        unawaited(() async {
          try {
            final rendered = await jsExt.webViewAsync(
              at(0),
              url,
              javaScript,
              cacheFirst: true,
            );
            if (rendered != null &&
                rendered.isNotEmpty &&
                !rendered.startsWith('Error:')) {
              SyncWebView.putRendered(url, javaScript, rendered);
            }
          } catch (_) {
            // 渲染失败不影响本次同步结果
          }
        }());
      }
      return result;
    });

    // 并发工具：状态放在宿主进程全局（source_lock.dart），不会随每次
    // kJavaObjectScript 重新求值而丢失（此前 tick 每次都从 0 开始）。
    _register('javaConcurrencyKey', (args) {
      try {
        final list = args is List ? args : <dynamic>[args];
        final name = list.isNotEmpty ? list[0]?.toString() ?? '' : '';
        final wait = list.length > 1 && list[1] != null
            ? int.tryParse(list[1].toString())
            : null;
        return sourceConcurrencyKey(
          name,
          jsExt.source?.getKey?.call()?.toString() ?? '',
          timeoutMs: wait,
        );
      } catch (e) {
        return 'ERROR: $e';
      }
    });
    _register('javaSingleFlightBegin', (args) {
      final key = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      return sourceSingleFlightBegin(key);
    });
    _register('javaSingleFlightEnd', (args) {
      final list = args is List ? args : <dynamic>[args];
      final key = list.isNotEmpty ? list[0]?.toString() ?? '' : '';
      final ok =
          list.length > 1 && (list[1] == true || list[1]?.toString() == 'true');
      sourceSingleFlightEnd(key, success: ok);
      return null;
    });
    _register('javaTick', (args) {
      final key = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      return sourceTick(key);
    });

    // 登录 UI v2 相关方法（上游 BaseSource.kt:112-200）。
    // Rhino 里 java/source/sourceApi 绑的都是书源实例，这些无注解方法
    // 同样能从 JS 调用；Dart 侧逻辑已存在，这里全局注册转发。
    dynamic loginSource() => jsExt.source;
    _register('sourceGetLoginUiJs', (args) {
      try {
        return loginSource()?.getLoginUiJs?.call() ?? '';
      } catch (_) {
        return '';
      }
    });
    _register('sourceIsLoginUiV2', (args) {
      try {
        return loginSource()?.isLoginUiV2?.call() ?? false;
      } catch (_) {
        return false;
      }
    });
    _register('sourceEvalLoginUiV2', (args) {
      try {
        final list = args is List ? args : <dynamic>[args];
        return loginSource()?.evalLoginUiV2?.call(
              list.isNotEmpty ? list[0]?.toString() ?? '{}' : '{}',
            ) ??
            '';
      } catch (_) {
        return '';
      }
    });
    _register('sourceEvalLoginActionV2', (args) {
      try {
        final list = args is List ? args : <dynamic>[args];
        String at(int i) => list.length > i ? list[i]?.toString() ?? '' : '';
        return loginSource()?.evalLoginActionV2?.call(at(0), at(1), at(2)) ??
            '';
      } catch (_) {
        return '';
      }
    });
    _register('sourceGetLoginJs', (args) {
      try {
        return loginSource()?.getLoginJs?.call() ?? '';
      } catch (_) {
        return '';
      }
    });
    _register('sourceHasLoginForm', (args) {
      try {
        return loginSource()?.hasLoginForm?.call() ?? false;
      } catch (_) {
        return false;
      }
    });
    _register('sourceHasLogin', (args) {
      try {
        return loginSource()?.hasLogin?.call() ?? false;
      } catch (_) {
        return false;
      }
    });

    _register('javaGetKey', (args) {
      try {
        return jsExt.source?.getKey?.call() ?? '';
      } catch (_) {
        return '';
      }
    });

    _register('javaGetTag', (args) {
      try {
        return jsExt.source?.getTag?.call() ?? '';
      } catch (_) {
        return '';
      }
    });

    void postRefresh(String event) {
      try {
        postEvent(event, jsExt.source?.getKey?.call() ?? '');
      } catch (_) {
        // 事件总线不可用时静默忽略，不能中断书源脚本
      }
    }

    _register('javaRefreshBookInfo', (args) {
      postRefresh(EventBus.refreshBookInfo);
      return true;
    });
    // java.refreshExplore() / source.refreshExplore()
    //
    // 上游任何一个脚本作用域都能调用它来要求重新生成发现页分类。
    // 这里注册为全局通道，所有 JsBridge 作用域均可调用；发现页随后会用
    // 更精确的 onRefreshExplore 回调覆盖同名通道。
    _register('javaRefreshExplore', (args) {
      postRefresh(EventBus.refreshExplore);
      return true;
    });
    // java.searchBook(key, source)：用指定书源打开搜索页
    //（对应上游 JsExtensions.searchBook → SearchActivity.start(this, bookSource)）。
    // 苹果 CMS 聚合源这类「接口切换后按当前接口搜」的发现页按钮依赖它。
    _register('javaSearchBook', (args) {
      final list = args is List ? args : <dynamic>[args];
      if (list.isEmpty) return false;
      return jsExt.searchBook(list[0], list.length > 1 ? list[1] : null);
    });
    _register('javaRefreshBookToc', (args) {
      postRefresh(EventBus.refreshBookToc);
      return true;
    });
    _register('javaRefreshContent', (args) {
      postRefresh(EventBus.refreshContent);
      return true;
    });

    _register('javaReLoginView', (args) {
      dynamic deltaUp = false;
      if (args is List && args.isNotEmpty) {
        deltaUp = args[0];
      } else if (args is Map) {
        deltaUp = args['deltaUp'] ?? args[0];
      }
      try {
        postEvent(EventBus.reLoginView, {
          'sourceKey': jsExt.source?.getKey?.call() ?? '',
          'deltaUp': deltaUp == true,
        });
      } catch (_) {
        // 忽略事件投递失败
      }
      return true;
    });

    _register('javaOpen', (args) {
      final url = _getString(args);
      if (url.isEmpty) return false;
      try {
        if (url.toLowerCase().contains('login')) {
          postEvent(EventBus.reLoginView, {
            'sourceKey': jsExt.source?.getKey?.call() ?? '',
            'deltaUp': false,
          });
        } else {
          postEvent(EventBus.openUrl, url);
        }
      } catch (_) {
        // 忽略事件投递失败
      }
      return true;
    });
  }

  /// 注册单个同步方法（公开版本）
  void register(String name, dynamic Function(dynamic) callback) {
    _register(name, callback);
  }

  /// 注销一次性桥回调。
  ///
  /// 普通书源桥常驻不调用；evalJSAsync 每次生成的临时结果通道必须在
  /// 求值结束后注销，避免批量校验时回调表无限增长。
  void unregister(String name) {
    if (_engine is JavascriptRuntime) {
      _syncCallbacks[_engine as Object]?.remove(name);
      _asyncCallbacks[_engine as Object]?.remove(name);
    } else if (_engine is RemoteBridgeCollector) {
      _engine.unregisterBridge(name);
    }
  }

  /// createSymmetricCrypto 返回的加密器句柄表。
  ///
  /// 句柄属于单个引擎；此前用 static 表会随批量校验持续增长。
  final Map<String, SymmetricCrypto> cryptoHandles = {};
  static int _cryptoHandleSeq = 0;

  /// 注册 createSymmetricCrypto 及其对象方法
  ///
  /// 原项目返回的是 Java 对象，JS 可继续调用 `.encryptBase64()` /
  /// `.decryptStr()` 等。本端无法直接暴露 Dart 对象，故返回句柄，
  /// 并在 JS 侧包装成同名对象（见 kJavaObjectScript）。
  void registerSymmetricCryptoFactory(JsExtensions jsExt) {
    register('javaCreateSymmetricCrypto', (args) {
      if (args is List && args.length >= 2) {
        final transformation = args[0]?.toString() ?? '';
        final key = args[1]?.toString() ?? '';
        final iv = args.length > 2 ? args[2]?.toString() ?? '' : '';
        final handle = 'crypto_${_cryptoHandleSeq++}';
        _ownedCryptoHandles.add(handle);
        cryptoHandles[handle] = SymmetricCrypto(
          transformation,
          Uint8List.fromList(utf8.encode(key)),
          iv.isEmpty ? null : Uint8List.fromList(utf8.encode(iv)),
        );
        return handle;
      }
      return '';
    });

    dynamic withHandle(
      dynamic args,
      dynamic Function(SymmetricCrypto, String) fn,
    ) {
      if (args is List && args.length >= 2) {
        final c = cryptoHandles[args[0]?.toString()];
        if (c == null) return null;
        try {
          return fn(c, args[1]?.toString() ?? '');
        } catch (_) {
          return null;
        }
      }
      return null;
    }

    register(
      'javaCryptoEncrypt',
      (args) => withHandle(args, (c, d) => c.encrypt(d)),
    );
    register(
      'javaCryptoEncryptBase64',
      (args) => withHandle(args, (c, d) => c.encryptBase64(d)),
    );
    register(
      'javaCryptoEncryptHex',
      (args) => withHandle(args, (c, d) => c.encryptHex(d)),
    );
    register(
      'javaCryptoDecrypt',
      (args) =>
          withHandle(args, (c, d) => c.decryptBytes(_hexOrBase64Bytes(d))),
    );
    register(
      'javaCryptoDecryptStr',
      (args) => withHandle(args, (c, d) => c.decrypt(d)),
    );
  }

  /// createAsymmetricCrypto 返回的非对称加密器句柄表
  final Map<String, AsymmetricCrypto> asymmetricHandles = {};
  static int _asymmetricHandleSeq = 0;
  final Map<String, Sign> _signHandles = <String, Sign>{};
  int _signHandleSeq = 0;

  /// 注册 createAsymmetricCrypto / createSign 及其对象方法
  void registerAsymmetricCryptoFactory() {
    register('javaCreateAsymmetricCrypto', (args) {
      final algorithm = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? 'RSA'
          : 'RSA';
      final handle = 'asym_${_asymmetricHandleSeq++}';
      _ownedCryptoHandles.add(handle);
      asymmetricHandles[handle] = AsymmetricCrypto(algorithm);
      return handle;
    });
    register('javaAsymSetPublicKey', (args) {
      if (args is List && args.length >= 2) {
        asymmetricHandles[args[0]?.toString()]?.setPublicKey(
          args[1]?.toString() ?? '',
        );
      }
      return true;
    });
    register('javaAsymSetPrivateKey', (args) {
      if (args is List && args.length >= 2) {
        asymmetricHandles[args[0]?.toString()]?.setPrivateKey(
          args[1]?.toString() ?? '',
        );
      }
      return true;
    });
    // 既有 AsymmetricCrypto 的 usePublicKey 为可空布尔，默认公钥
    register(
      'javaAsymEncrypt',
      (args) => _asym(args, (c, d) => c.encrypt(d, usePublicKey: true)),
    );
    register(
      'javaAsymEncryptBase64',
      (args) => _asym(args, (c, d) => c.encryptBase64(d, usePublicKey: true)),
    );
    register(
      'javaAsymEncryptHex',
      (args) => _asym(args, (c, d) => c.encryptHex(d, usePublicKey: true)),
    );
    register(
      'javaAsymDecrypt',
      (args) => _asym(args, (c, d) => c.decrypt(d, usePublicKey: true)),
    );
    register(
      'javaAsymDecryptStr',
      (args) => _asym(args, (c, d) => c.decryptStr(d, usePublicKey: true)),
    );

    // ===== Sign =====
    final signHandles = _signHandles;
    register('javaCreateSign', (args) {
      final algorithm = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? 'SHA256withRSA'
          : 'SHA256withRSA';
      final handle = 'sign_${_signHandleSeq++}';
      _ownedCryptoHandles.add(handle);
      signHandles[handle] = Sign(algorithm);
      return handle;
    });
    register('javaSignSetPrivateKey', (args) {
      if (args is List && args.length >= 2) {
        signHandles[args[0]?.toString()]?.setPrivateKey(
          args[1]?.toString() ?? '',
        );
      }
      return true;
    });
    register('javaSignSetPublicKey', (args) {
      if (args is List && args.length >= 2) {
        signHandles[args[0]?.toString()]?.setPublicKey(
          args[1]?.toString() ?? '',
        );
      }
      return true;
    });
    Uint8List asBytes(dynamic v) {
      if (v is Uint8List) return v;
      if (v is List<int>) return Uint8List.fromList(v);
      return Uint8List.fromList(utf8.encode(v.toString()));
    }

    register('javaSignSign', (args) {
      if (args is List && args.length >= 2) {
        final s = signHandles[args[0]?.toString()];
        if (s == null) return null;
        try {
          return s.sign(asBytes(args[1]));
        } catch (_) {
          return null;
        }
      }
      return null;
    });
    register('javaSignSignBase64', (args) {
      if (args is List && args.length >= 2) {
        final s = signHandles[args[0]?.toString()];
        if (s == null) return null;
        try {
          return s.signBase64(args[1]);
        } catch (_) {
          return null;
        }
      }
      return null;
    });
    // 书源文档 jsHelp.md 的签名一节写的是 `sign.sign(data)` /
    // `sign.signHex(data)`，之前只暴露了 sign / signBase64，
    // 调用 `signHex` 会直接 TypeError，这里补上。
    register('javaSignSignHex', (args) {
      if (args is List && args.length >= 2) {
        final s = signHandles[args[0]?.toString()];
        if (s == null) return null;
        try {
          return s.signHex(args[1]);
        } catch (_) {
          return null;
        }
      }
      return null;
    });
    register('javaSignVerify', (args) {
      if (args is List && args.length >= 3) {
        final s = signHandles[args[0]?.toString()];
        if (s == null) return false;
        try {
          return s.verifyBase64(args[1], args[2]?.toString() ?? '');
        } catch (_) {
          return false;
        }
      }
      return false;
    });
  }

  dynamic _asym(dynamic args, dynamic Function(AsymmetricCrypto, String) fn) {
    if (args is List && args.length >= 2) {
      final c = asymmetricHandles[args[0]?.toString()];
      if (c == null) return null;
      try {
        return fn(c, args[1]?.toString() ?? '');
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// 把十六进制或 Base64 字符串还原为字节
  ///
  /// 与 `SymmetricCrypto.decrypt` 的判定保持一致：**hex 优先**。
  /// 奇数长度的 hex 不再退化成 base64——原项目 `HexUtil.decodeHex` 对它
  /// 直接抛，退化只会把「非法输入」变成「另一种非法输入的报错」，
  /// 反而更难定位。
  static Uint8List _hexOrBase64Bytes(String s) {
    if (RegExp(r'^[0-9a-fA-F]+$').hasMatch(s)) {
      if (s.length % 2 != 0) {
        throw FormatException('Invalid hex string length: ${s.length}');
      }
      final out = Uint8List(s.length ~/ 2);
      for (var i = 0; i < s.length; i += 2) {
        out[i ~/ 2] = int.parse(s.substring(i, i + 2), radix: 16);
      }
      return out;
    }
    return Uint8List.fromList(base64Decode(s));
  }

  /// 注册单个异步方法（公开版本）
  void registerAsync(String name, Future<dynamic> Function(dynamic) callback) {
    _registerAsync(name, callback);
  }

  /// 每个引擎上各通道的**当前**回调
  ///
  /// quickjs_engine 的 `QuickJsRuntime2.setupBridge` 对已注册的同名 channel
  /// 直接返回 false（拒绝覆盖）。共享作用域下同一引擎会先后绑定多个
  /// JsBridge（每个 AnalyzeRule 一个），若不转发，`java.getString` /
  /// `java.getElements` 等会永远算到第一个 AnalyzeRule 的 content 上，
  /// 表现为「换分类/换规则后仍按上一页内容解析」。
  ///
  /// 因此每个引擎每个通道只注册一次转发器，真正的回调放在这里，
  /// 后注册的 JsBridge 覆盖对应项即可。
  static final Expando<Map<String, dynamic Function(dynamic)>> _syncCallbacks =
      Expando('JsBridge.syncCallbacks');
  static final Expando<Map<String, Future<dynamic> Function(dynamic)>>
  _asyncCallbacks = Expando('JsBridge.asyncCallbacks');

  /// 导出某个引擎上**当前**绑定的桥回调，供 worker isolate 转发复用。
  ///
  /// 共享作用域下同一引擎会先后绑定多个 JsBridge 实例（每个 AnalyzeRule
  /// 一个），Expando 里始终保存着最后一次注册的那套回调，因此按引擎导出
  /// 就能拿到当前 result / content 对应的实例级桥（`java.getString`、
  /// `java.getElements` 等），而不只是书源级的全局方法。
  static Map<String, Function> exportCallbacks(Object engine) {
    final callbacks = <String, Function>{};
    final sync = _syncCallbacks[engine];
    if (sync != null) callbacks.addAll(sync);
    final async = _asyncCallbacks[engine];
    if (async != null) callbacks.addAll(async);
    return callbacks;
  }

  /// 桥接方法抛异常时的统一出口
  ///
  /// 之前这里只把 `"ERROR: xxx"` 写进 JS 全局变量，Dart 侧一行日志都没有：
  /// 书源拿到的可能是「正文就是 ERROR: xxx」这种假内容，调试面板里看不到
  /// 任何线索。规则报「没有内容」时，真正的原因往往就在这条被吞掉的异常里。
  ///
  /// [Debug.log] 在没有调试会话时是空操作（只留 debugPrint），不会影响
  /// 正常换源/批量抓取的性能。
  void _reportBridgeError(String name, Object error, StackTrace? stack) {
    final msg = 'java.$name 调用失败: $error';
    try {
      Debug.log(sourceUrl: jsExt.source?.bookSourceUrl ?? '', msg: msg);
    } catch (_) {
      // 调试面板不可用（后台 isolate / 未初始化）时忽略
    }
  }

  /// 注册同步桥接方法
  ///
  /// 适用于不需要异步操作的Dart方法（如编码、哈希等）
  /// JS端通过轮询全局变量获取返回值
  void _register(String name, dynamic Function(dynamic) callback) {
    try {
      if (_engine is JavascriptRuntime) {
        final callbacks = _syncCallbacks[_engine as Object] ??= {};
        callbacks[name] = callback;

        // 注册 Dart 回调，将结果存储在全局变量中。
        // 同名通道已注册时 onMessage 会返回 false，此时旧转发器
        // 仍在，读取上面的 callbacks 就能拿到新回调。
        _engine.onMessage(name, (dynamic args) {
          final current = _syncCallbacks[_engine as Object]?[name];
          if (current == null) return;
          try {
            final result = current(args);

            // 容器结果必须按 JSON 字面量写回。
            //
            // 上游 Rhino 直接返回 Java 对象，JS 里拿到的是真正的
            // List/Map（`.map/.length/[0]` 都能用）。此前一律 toString，
            // List 会变成 "[<a>, <a>]" 这样的字符串，于是
            // `result.select('a')` 返回的 Elements 在 JS 里没有 length、
            // `.map` 也不存在 —— 依赖元素集合的规则全部失败。
            if (result is List || result is Map) {
              try {
                _engine.evaluate(
                  '_bridgeResult_$name = ${jsonEncode(result)};',
                );
                return;
              } catch (_) {
                // 不可 JSON 化的容器退回字符串
              }
            }

            if (result == null && _nullableStringBridges.contains(name)) {
              _engine.evaluate('_bridgeResult_$name = null;');
              return;
            }
            final resultStr = result?.toString() ?? '';

            // 将结果存储到 JS 全局变量中
            _engine.evaluate('_bridgeResult_$name = ${_jsString(resultStr)};');
          } catch (e, stack) {
            _reportBridgeError(name, e, stack);
            try {
              _engine.evaluate('_bridgeResult_$name = "ERROR: $e";');
            } catch (_) {
              // 引擎已销毁等极端情况，忽略
            }
          }
        });

        // 在 JS 中创建同步包装函数（通过轮询全局变量获得返回值）
        _engine.evaluate('''
          var $name = function() {
            var args = Array.prototype.slice.call(arguments);

            // 清空之前的结果
            _bridgeResult_$name = undefined;

            // 调用 Dart 方法
            sendMessage('$name', JSON.stringify(args));

            // 轮询等待结果（最多等待 500ms）
            var startTime = Date.now();
            while (_bridgeResult_$name === undefined) {
              if (Date.now() - startTime > 500) {
                return null;
              }
            }

            return _bridgeResult_$name;
          };
        ''');
      } else {
        _engine.registerBridge(name, callback);
      }
    } catch (e) {
      // 注册失败时静默处理
    }
  }

  /// 注册异步桥接方法
  ///
  /// 适用于需要异步操作的Dart方法（如网络请求、WebView等）
  /// JS端通过Promise获取返回值，需要使用await调用
  ///
  /// 使用方式：
  /// - JS中: `var result = await ajax(url);`
  /// - JS代码预处理会自动将 `java.ajax(url)` 转换为 `await ajax(url)`
  void _registerAsync(String name, Future<dynamic> Function(dynamic) callback) {
    try {
      if (_engine is JavascriptRuntime) {
        final callbacks = _asyncCallbacks[_engine as Object] ??= {};
        callbacks[name] = callback;

        // 注册 Dart 异步回调（同 _register：同名通道只装一次转发器）
        _engine.onMessage(name, (dynamic args) {
          final current = _asyncCallbacks[_engine as Object]?[name];
          if (current == null) return;
          // 启动异步操作，完成后通过 evaluate 解析 Promise
          unawaited(
            current(args)
                .then((result) {
                  // Map/List 结果用 JSON 编码，JS 侧包装层再 parse 成对象。
                  // 直接 toString() 会得到 Dart 的 `{k: v}` 表示，JS 无法取值
                  //（java.connect 因此拿不到 statusCode/callTime）。
                  final resultStr = result is Map || result is List
                      ? jsonEncode(result)
                      : (result?.toString() ?? '');
                  try {
                    _engine.evaluate(
                      '_bridgeResolve_$name(${_jsString(resultStr)});',
                    );
                    // Promise 回调是微任务；evaluate 不会自动执行它们。
                    // 不冲刷的话，JS 侧 await java.ajax(...) 永远挂起。
                    _engine.executePendingJob();
                  } catch (e) {
                    // evaluate 失败时尝试直接设置结果
                    try {
                      _engine.evaluate(
                        '_bridgeResult_$name = ${_jsString(resultStr)};',
                      );
                    } catch (_) {}
                  }
                })
                .catchError((e, stack) {
                  _reportBridgeError(name, e, stack);
                  try {
                    _engine.evaluate(
                      '_bridgeReject_$name(${_jsString('ERROR: $e')});',
                    );
                    _engine.executePendingJob();
                  } catch (err) {
                    try {
                      _engine.evaluate('_bridgeResult_$name = "ERROR: $e";');
                    } catch (_) {}
                  }
                }),
          );
        });

        // 在 JS 中创建返回 Promise 的异步函数
        _engine.evaluate('''
          var $name = function() {
            var args = Array.prototype.slice.call(arguments);
            return new Promise(function(resolve, reject) {
              _bridgeResolve_$name = resolve;
              _bridgeReject_$name = reject;
              sendMessage('$name', JSON.stringify(args));
            });
          };
        ''');
      } else if (_engine is RemoteBridgeCollector) {
        // worker isolate 转发：把原始 Future 回调交给收集器，由主 isolate
        // 执行并等待。序列化按异步桥约定（Map/List → JSON 字符串），
        // 与 kJavaObjectScript 里的 JSON.parse 保持一致。
        final RemoteBridgeCollector collector = _engine;
        collector.registerAsyncBridge(name, callback);
      } else {
        // 其他引擎降级为同步注册
        _engine.registerBridge(name, (args) {
          return callback(args);
        });
      }
    } catch (e) {
      // 异步注册失败时静默处理
    }
  }

  /// 将 Dart 值转换为 JS 字符串字面量
  String _jsString(dynamic value) {
    if (value == null) return 'null';
    if (value is bool) return value ? 'true' : 'false';
    if (value is num) return value.toString();
    // 字符串需要转义
    final str = value.toString();
    return "'${str.replaceAll('\\', '\\\\').replaceAll("'", "\\'").replaceAll('\n', '\\n').replaceAll('\r', '\\r')}'";
  }

  // ==================== 类型转换辅助 ====================

  String _getString(dynamic value) {
    // flutter_js 的 onMessage 回调传递的是 jsonDecode(message) 的结果
    // 当 JS 端调用 sendMessage(name, JSON.stringify(args)) 时，
    // 回调接收的是已解析的 Dart List，例如 ["Hello"]
    if (value is List && value.isNotEmpty) {
      return value[0]?.toString() ?? '';
    }
    if (value is String) {
      // 兼容非 flutter_js 引擎（可能传递原始 JSON 字符串）
      try {
        final decoded = _jsonDecode(value);
        if (decoded is List && decoded.isNotEmpty) {
          return decoded[0]?.toString() ?? '';
        }
        if (decoded is String) return decoded;
      } catch (_) {
        // 不是 JSON，直接返回
      }
      return value;
    }
    if (value is Map && value.containsKey('message')) {
      return value['message'].toString();
    }
    return value.toString();
  }

  /// 把 JS 侧传入的参数规整成 List（兼容「已解析的 List」与「原始 JSON 串」两种形态）
  List<dynamic> _asArgsList(dynamic value) {
    if (value is List) return value;
    if (value is String) {
      try {
        final decoded = _jsonDecode(value);
        if (decoded is List) return decoded;
      } catch (_) {
        // 不是 JSON，退化为单参数
      }
      return [value];
    }
    return [value];
  }

  int _getInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is Map) {
      if (value.containsKey('timestamp')) return _getInt(value['timestamp']);
      if (value.containsKey(0)) return _getInt(value[0]);
    }
    return 0;
  }

  /// 释放本引擎创建的加密句柄。
  ///
  /// 加密对象不持有原生资源，但批量校验会持续创建新引擎；句柄表若随引擎
  /// 一起被回收，就不需要额外的 JS release 桥。
  void dispose() {
    for (final handle in _ownedCryptoHandles) {
      cryptoHandles.remove(handle);
      asymmetricHandles.remove(handle);
      _signHandles.remove(handle);
    }
    _ownedCryptoHandles.clear();
    _objectStore.clear();
  }

  /// 存储 Dart 对象，返回引用 ID 字符串
  ///
  /// 对应原项目 Rhino JS 引擎直接传递 Java 对象的能力。
  /// QuickJS 无法直接传递复杂对象，使用引用 ID 机制替代。
  /// 返回格式: `___OBJ___<id>`，JS 端将其作为不透明字符串传递。
  String _storeObject(dynamic obj) {
    final id = _nextObjectId++;
    _objectStore[id] = obj;
    return '___OBJ___$id';
  }

  /// 从参数中检索 Dart 对象
  ///
  /// 如果参数是 `___OBJ___<id>` 格式的字符串，从 [_objectStore] 检索原始对象。
  /// 否则返回 null。
  dynamic _retrieveObject(dynamic arg) {
    if (arg is String && arg.startsWith('___OBJ___')) {
      final idStr = arg.substring(8);
      final id = int.tryParse(idStr);
      if (id != null) {
        return _objectStore[id];
      }
    }
    return null;
  }

  /// 获取指定索引的原始参数值
  dynamic _getArgAt(dynamic args, int index) {
    List? list;
    if (args is List) {
      list = args;
    } else if (args is String) {
      try {
        final decoded = _jsonDecode(args);
        if (decoded is List) list = decoded;
      } catch (_) {
        if (index == 0) return args;
      }
    }
    if (list == null || index >= list.length) return null;
    return list[index];
  }

  /// 获取指定索引的 int 值
  /// 取第 index 个布尔参数（兼容字符串 "true"/"1"）
  bool _getBoolAt(dynamic args, int index) {
    final value = _getArgAt(args, index);
    if (value is bool) return value;
    if (value is num) return value != 0;
    final text = value?.toString().trim().toLowerCase() ?? '';
    return text == 'true' || text == '1';
  }

  int _getIntAt(dynamic args, int index) {
    final value = _getArgAt(args, index);
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  /// 获取字符串列表（用于 ajaxAll 等方法）
  List<String> _getStringList(dynamic args) {
    dynamic parsed = _parseArgs(args);
    if (parsed is List) {
      return parsed.map((e) => e?.toString() ?? '').toList();
    }
    if (parsed is String) {
      // 尝试解析 JSON 数组字符串
      try {
        final decoded = _jsonDecode(parsed);
        if (decoded is List) {
          return decoded.map((e) => e?.toString() ?? '').toList();
        }
      } catch (_) {}
      return [parsed];
    }
    return [];
  }

  /// 获取请求头 Map（从 JSON 字符串或 Map）
  Map<String, String>? _getHeaderMap(dynamic args, int index) {
    final value = _getArgAt(args, index);
    if (value == null) return null;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    if (value is String) {
      try {
        final decoded = _jsonDecode(value);
        if (decoded is Map) {
          return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
        }
      } catch (_) {}
    }
    return null;
  }

  /// 获取字节数组（从 `List<int>` 或 Base64 字符串）
  List<int>? _getByteArray(dynamic args, int index) {
    final value = _getArgAt(args, index);
    if (value == null) return null;
    if (value is List) {
      return value.cast<int>();
    }
    if (value is String) {
      // 尝试作为 JSON 数组解析
      try {
        final decoded = _jsonDecode(value);
        if (decoded is List) {
          return decoded.cast<int>();
        }
      } catch (_) {}
    }
    return null;
  }

  /// 解析桥接参数，支持 JSON 字符串和直接值
  dynamic _parseArgs(dynamic args) {
    if (args is String) {
      // 尝试解析 JSON 数组
      try {
        final decoded = _jsonDecode(args);
        if (decoded is List && decoded.isNotEmpty) {
          // 单参数时直接返回第一个元素（兼容 java.ajax(url) 调用）
          return decoded.length == 1 ? decoded[0] : decoded;
        }
        return decoded;
      } catch (_) {
        return args;
      }
    }
    return args;
  }

  /// 从参数列表中获取可空字符串
  String? _getNullableString(dynamic args, int index) {
    dynamic parsed;
    if (args is String) {
      try {
        final decoded = _jsonDecode(args);
        if (decoded is List && index < decoded.length) {
          parsed = decoded[index];
        }
      } catch (_) {
        if (index == 0) parsed = args;
      }
    } else if (args is List && index < args.length) {
      parsed = args[index];
    }
    if (parsed == null) return null;
    final str = parsed.toString();
    return (str == 'null' || str.isEmpty) ? null : str;
  }

  /// 简单 JSON 解码（避免额外依赖）
  dynamic _jsonDecode(String str) {
    // 对于简单数组格式 ["arg1","arg2"]，手动解析
    if (str.startsWith('[') && str.endsWith(']')) {
      final inner = str.substring(1, str.length - 1).trim();
      if (inner.isEmpty) return [];
      final result = <dynamic>[];
      var current = StringBuffer();
      var inString = false;
      var escape = false;

      for (var i = 0; i < inner.length; i++) {
        final ch = inner[i];
        if (escape) {
          current.write(ch);
          escape = false;
          continue;
        }
        if (ch == '\\') {
          escape = true;
          continue;
        }
        if (ch == '"') {
          inString = !inString;
          continue;
        }
        if (ch == ',' && !inString) {
          result.add(_parseJsonValue(current.toString().trim()));
          current = StringBuffer();
          continue;
        }
        current.write(ch);
      }
      if (current.isNotEmpty) {
        result.add(_parseJsonValue(current.toString().trim()));
      }
      return result;
    }
    // 对于字符串值，去除引号
    if (str.startsWith('"') && str.endsWith('"')) {
      return str.substring(1, str.length - 1);
    }
    return str;
  }

  /// 解析 JSON 值
  dynamic _parseJsonValue(String value) {
    if (value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    if (value == 'null') return null;
    if (value == 'true') return true;
    if (value == 'false') return false;
    final numValue = num.tryParse(value);
    if (numValue != null) return numValue;
    return value;
  }
}
