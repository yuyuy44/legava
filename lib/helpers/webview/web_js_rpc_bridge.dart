/// `@webjs:` 页面内 Promise RPC 桥。
///
/// 对齐上游 `WebJsExtensions.JS_INJECTION`：页面脚本可直接
/// `await ajaxAwait(...) / webViewGetSourceAwait(...) / getStringAwait(...)`。
/// webview_all 没有同步 JS 接口，这里用 JavaScriptChannel 做请求/响应桥。
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:webview_all/webview_all.dart';

import '../crypto/sign.dart';
import '../http/backstage_webview_helper.dart';
import '../js_encode_utils.dart' hide Sign;
import '../../data/entities/book_source.dart';
import '../../models/analyze_rule/analyze_rule_tool.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../models/analyze_rule/rss_js_actions.dart';
import '../../utils/app_paths.dart';

class WebJsRpcBridge {
  WebJsRpcBridge({
    this.controller,
    required this.content,
    required this.previousResult,
    required this.baseUrl,
    required this.sourceJson,
    required this.tag,
    this.sourceKey,
    this.context,
  });

  WebViewController? controller;
  final BuildContext? context;
  final String content;
  final Object? previousResult;
  final String baseUrl;
  final String sourceJson;
  final String tag;
  final String? sourceKey;

  Object? _parsedSource;
  bool _parsedSourceLoaded = false;

  static const String channelName = 'LegadoWebJsBridge';

  /// 注入到页面的 Promise shim。定义为全局函数，对应上游顶层 `function xxx()`。
  static const String shimJs = r'''
(function () {
  var g = (typeof window !== 'undefined') ? window : globalThis;
  if (g.__legadoWebJsRpc) return;
  g.__legadoWebJsRpc = true;
  var callbacks = {};
  var seq = 0;
  function request(name, args) {
    return new Promise(function (resolve, reject) {
      var id = 'rpc_' + (++seq) + '_' + Date.now();
      callbacks[id] = { resolve: resolve, reject: reject };
      try {
        g.LegadoWebJsBridge.postMessage(JSON.stringify({
          id: id, name: name, args: (args || []).map(function (v) {
            return (v != null && typeof v.toString === 'function') ? v.toString() : null;
          })
        }));
      } catch (e) {
        delete callbacks[id];
        reject(e);
      }
    });
  }
  g.__legadoWebJsResolve = function (id, ok, result) {
    var cb = callbacks[id];
    if (!cb) return;
    delete callbacks[id];
    if (ok) cb.resolve(result); else cb.reject(String(result));
  };
  function make(name) {
    return function () { return request(name, Array.prototype.slice.call(arguments)); };
  }
  g.run = make('run');
  if (!g.java) g.java = {};
  g.java.open = make('open');
  g.ajaxAwait = make('ajaxAwait');
  g.connectAwait = make('connectAwait');
  g.getAwait = make('getAwait');
  g.headAwait = make('headAwait');
  g.postAwait = make('postAwait');
  g.webViewAwait = make('webViewAwait');
  g.webViewGetSourceAwait = make('webViewGetSourceAwait');
  g.decryptStrAwait = make('decryptStrAwait');
  g.encryptBase64Await = make('encryptBase64Await');
  g.encryptHexAwait = make('encryptHexAwait');
  g.createSignHexAwait = make('createSignHexAwait');
  g.downloadFileAwait = make('downloadFileAwait');
  g.readTxtFileAwait = make('readTxtFileAwait');
  g.importScriptAwait = make('importScriptAwait');
  g.getStringAwait = make('getStringAwait');
})();
''';

  Future<void> registerOn(WebViewController value) async {
    controller = value;
    await register();
  }

  Future<void> register() async {
    final activeController = controller;
    if (activeController == null) return;
    await activeController.addJavaScriptChannel(
      channelName,
      onMessageReceived: (message) => unawaited(_onMessage(message.message)),
    );
  }

  Future<void> _onMessage(String raw) async {
    String id = '';
    String name = '';
    List<dynamic> args = const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      id = decoded['id']?.toString() ?? '';
      name = decoded['name']?.toString() ?? '';
      final rawArgs = decoded['args'];
      args = rawArgs is List ? rawArgs : const [];
    } catch (_) {
      return;
    }
    if (id.isEmpty || name.isEmpty) return;

    Object? result;
    var ok = true;
    try {
      result = await _dispatch(name, args);
    } catch (e) {
      ok = false;
      result = e.toString();
    }
    final encoded = jsonEncode(result ?? <String, dynamic>{});
    final activeController = controller;
    if (activeController == null) return;
    await activeController.runJavaScript(
      'window.__legadoWebJsResolve && '
      'window.__legadoWebJsResolve(${jsonEncode(id)}, $ok, $encoded);',
    );
  }

  Future<Object?> _dispatch(String name, List<dynamic> args) async {
    switch (name) {
      case 'open':
        RssJsActions.instance?.openJava(
          _arg(args, 0),
          url: _argOrNull(args, 1),
          title: _argOrNull(args, 2),
          origin: _argOrNull(args, 3),
          currentSourceKey: sourceKey,
          currentSourceType: 'bookSource',
        );
        return null;
      case 'run':
        return _rule().evalJSAsync(_arg(args, 0), result: previousResult);
      case 'getStringAwait':
        return _rule().getStringAsync(
          _arg(args, 0),
          mContent: args.length > 1 ? args[1] : null,
        );
      case 'ajaxAwait':
        return _request(
          _arg(args, 0),
          method: 'GET',
          callTimeout: _timeout(args, 1),
        );
      case 'connectAwait':
        return _request(
          _arg(args, 0),
          method: 'GET',
          headers: _parseHeader(args.length > 1 ? args[1] : null),
          callTimeout: _timeout(args, 2),
        );
      case 'getAwait':
        return _request(
          _arg(args, 0),
          method: 'GET',
          headers: _parseHeader(args.length > 1 ? args[1] : null),
          callTimeout: _timeout(args, 2),
        );
      case 'headAwait':
        return _request(
          _arg(args, 0),
          method: 'HEAD',
          headers: _parseHeader(args.length > 1 ? args[1] : null),
          callTimeout: _timeout(args, 2),
          headersOnly: true,
        );
      case 'postAwait':
        return _request(
          _arg(args, 0),
          method: 'POST',
          body: _arg(args, 1),
          headers: _parseHeader(args.length > 2 ? args[2] : null),
          callTimeout: _timeout(args, 3),
        );
      case 'webViewAwait':
      case 'webViewGetSourceAwait':
        final ctx = context;
        if (ctx == null) throw StateError('无 WebView 上下文');
        final response = await BackstageWebViewHelper.execute(
          context: ctx,
          url: _argOrNull(args, 0),
          html: null,
          javaScript: _argOrNull(args, 1),
          sourceRegex: name == 'webViewGetSourceAwait'
              ? _argOrNull(args, 3)
              : null,
          delayTime:
              _timeout(args, name == 'webViewGetSourceAwait' ? 5 : 2) ?? 0,
        );
        return response.body ?? '';
      case 'decryptStrAwait':
        return JsEncodeUtils.createSymmetricCrypto(
          _arg(args, 0),
          utf8.encode(_arg(args, 1)),
          args.length > 2 && args[2] != null
              ? utf8.encode(args[2].toString())
              : null,
        ).decryptStr(_arg(args, 3));
      case 'encryptBase64Await':
        return JsEncodeUtils.createSymmetricCrypto(
          _arg(args, 0),
          utf8.encode(_arg(args, 1)),
          args.length > 2 && args[2] != null
              ? utf8.encode(args[2].toString())
              : null,
        ).encryptBase64(_arg(args, 3));
      case 'encryptHexAwait':
        return JsEncodeUtils.createSymmetricCrypto(
          _arg(args, 0),
          utf8.encode(_arg(args, 1)),
          args.length > 2 && args[2] != null
              ? utf8.encode(args[2].toString())
              : null,
        ).encryptHex(_arg(args, 3));
      case 'createSignHexAwait':
        return Sign(_arg(args, 0))
            .setPublicKey(_arg(args, 1))
            .setPrivateKey(_arg(args, 2))
            .signHex(_arg(args, 3));
      case 'downloadFileAwait':
        return _download(_arg(args, 0));
      case 'readTxtFileAwait':
        return File(_arg(args, 0)).readAsString();
      case 'importScriptAwait':
        return _download(_arg(args, 0), extension: '.js');
      default:
        throw UnsupportedError('未知 RPC: $name');
    }
  }

  AnalyzeRule _rule() =>
      AnalyzeRule(source: _source()).setContent(content, baseUrl: baseUrl);

  Future<String> _request(
    String url, {
    required String method,
    Map<String, String>? headers,
    String? body,
    int? callTimeout,
    bool headersOnly = false,
  }) async {
    final options = <String, dynamic>{
      'method': method,
      if (headers != null && headers.isNotEmpty) 'headers': headers,
      'body': ?body,
    };
    final ruleUrl = '$url,${jsonEncode(options)}';
    final analyze = AnalyzeUrl(
      mUrl: ruleUrl,
      context: context,
      source: _source(),
      baseUrl: baseUrl,
      callTimeout: callTimeout ?? 9000,
    );
    if (headersOnly) {
      final response = await analyze.getResponseAwait();
      return jsonEncode(
        response.headers.map.map(
          (key, value) => MapEntry(key, value.join(', ')),
        ),
      );
    }
    final response = await analyze.getStrResponseAwait();
    return response.body ?? '';
  }

  dynamic _source() {
    if (_parsedSourceLoaded) return _parsedSource;
    final json = jsonDecode(sourceJson);
    _parsedSource =
        json is Map<String, dynamic> &&
            (json.containsKey('book_source_url') ||
                json.containsKey('bookSourceUrl'))
        ? BookSource.fromJson(json)
        : json;
    _parsedSourceLoaded = true;
    return _parsedSource;
  }

  Future<String> _download(String url, {String extension = ''}) async {
    final bytes = utf8.encode(await _request(url, method: 'GET'));
    final name = p.basename(Uri.tryParse(url)?.path ?? 'download') + extension;
    final dir = await AppPaths.exportDir;
    final file = File(p.join(dir, name));
    await file.writeAsBytes(bytes);
    return file.path;
  }

  Map<String, String>? _parseHeader(Object? value) {
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value.toString());
      if (decoded is! Map) return null;
      return decoded.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return null;
    }
  }

  int? _timeout(List<dynamic> args, int index) {
    if (index >= args.length || args[index] == null) return null;
    return int.tryParse(args[index].toString());
  }

  String _arg(List<dynamic> args, int index) =>
      index < args.length ? (args[index]?.toString() ?? '') : '';

  String? _argOrNull(List<dynamic> args, int index) =>
      index < args.length ? args[index]?.toString() : null;
}
