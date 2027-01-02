/// 基础源 Mixin
///
/// 对应原项目: io.legado.app.data.entities.BaseSource.kt
///
/// **原项目架构**:
/// - BaseSource 是一个 interface,继承自 JsExtensions
/// - BookSource 和 RssSource 都 implements BaseSource
/// - 提供通用的源操作方法(登录、请求头、变量存储等)
///
/// **Flutter 实现**:
/// - 使用 mixin 模拟 Kotlin interface 的多重继承
/// - BaseSource mixin on JsExtensions,确保使用时已具备 JsExtensions 能力
/// - BookSource 通过 `with JsExtensions, BaseSource` 获得所有功能
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_qjs_next/flutter_qjs.dart'; // JavascriptRuntime

import '../../constants/app_log.dart';
import '../../constants/app_const.dart'; // AppConst
import '../../data/entities/book.dart'; // Book
import '../../data/entities/book_chapter.dart'; // BookChapter
import '../../exceptions/no_stack_trace_exception.dart'; // NoStackTraceException
import '../../helpers/cache_manager.dart'; // cacheGet, cachePut, cacheDelete
import '../../helpers/config/app_config.dart'; // AppConfig（默认 User-Agent）
import '../../helpers/http/http_helper.dart'; // HttpHelper.defaultUserAgent（兜底 UA）
import '../../helpers/http/cookie_store.dart'; // cookieStore
import '../../helpers/js_bridge.dart'; // JsBridge
import '../../helpers/js_extensions.dart';
import '../../helpers/js_packages.dart'; // JsPackages
import '../../helpers/js_source_runtime.dart';
import '../../helpers/crypto/symmetric_crypto.dart'; // SymmetricCrypto
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../../models/analyze_rule/analyze_rule_tool.dart'; // AnalyzeRule
import '../../models/analyze_rule/java_bindings.dart'; // kJavaObjectScript
import '../../utils/json_utils.dart'; // JsonUtils.snakeToCamelKeys
import 'rule/row_ui.dart';

/// 基础源 Mixin
///
/// 可在 JS 里调用: source.xxx()
mixin BaseSource on JsExtensions {
  /// 兼容缺口归属 URL：书源有 URL 字段时用该字段，否则回退 Origin。
  String _missingOwnerUrl(Object source) {
    try {
      final url = (source as dynamic).bookSourceUrl as String?;
      if (url != null && url.isNotEmpty) return url;
    } catch (_) {}
    try {
      return (source as dynamic).origin?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// 并发率
  String? get concurrentRate;

  /// 登录地址
  String? get loginUrl;

  /// 登录UI（JSON 格式）
  String? get loginUi;

  /// 请求头（JSON 格式）
  String? get header;

  /// 启用 CookieJar
  bool get enabledCookieJar;

  /// JS 库名称
  String? get jsLib;

  /// 获取标签（源名称）
  String getTag();

  /// 获取键（唯一标识）
  String getKey();

  /// 获取源（用于 JsExtensions）
  BaseSource? getSource() {
    return this;
  }

  /// 解析登录 UI
  ///
  /// 对应原项目: `fun loginUi(): List<RowUi>?`
  ///
  /// 返回：登录 UI 列表，如果解析失败则返回 null
  ///
  // 平台限制：Dart 语言限制无法对齐原项目 - 原项目方法名为 loginUi()，
  // 但 Dart 不允许 getter（loginUi 字段）和方法（loginUi()）同名，
  // 且 loginUi 字段被 JSON 序列化、数据库、DAO 等多处引用，无法重命名。
  // 因此方法名保留为 parseLoginUi，功能与原项目 loginUi() 一致。
  List<RowUi>? parseLoginUi() {
    if (loginUi == null || loginUi!.isEmpty) {
      return null;
    }
    return parseLoginUiText(loginUi!);
  }

  /// 解析任意来源的 loginUi JSON（动态 `@js:` 脚本求值结果也走这里）
  /// 对应上游 `parseLoginUi(String)` 可被 renderLoginUi 复用的语义。
  List<RowUi>? parseLoginUiText(String text) {
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => RowUi.fromJson(e))
          .toList();
    } catch (e) {
      // 对应原项目 it.printOnDebug()
      AppLog().putDebug('BaseSource.parseLoginUi 解析失败', error: e);
      return null;
    }
  }

  /// 获取 loginUi 里的内联 JS
  ///
  /// 对应上游 `fun getLoginUiJs(): String? = extractInlineJs(loginUi)`：
  /// 只取 `@js:` / `<js>…</js>` 包起来的脚本，普通 JSON 表单返回 null。
  String? getLoginUiJs() {
    final text = loginUi;
    if (text == null || text.isEmpty) return null;
    if (text.startsWith('@js:')) return text.substring(4);
    if (text.startsWith('<js>') && text.contains('</js>')) {
      const start = 4;
      final end = text.lastIndexOf('</js>');
      if (end > start) return text.substring(start, end);
    }
    return null;
  }

  /// 是否存在登录配置
  ///
  /// 对应上游 `fun hasLogin(): Boolean =
  ///   !loginUrl.isNullOrBlank() || hasLoginForm()`
  bool hasLogin() {
    final url = loginUrl?.trim() ?? '';
    return url.isNotEmpty || hasLoginForm();
  }

  /// 是否为登录 UI v2 格式（{"version":2,...}）
  ///
  /// 对应原项目: `fun isLoginUiV2(): Boolean`
  bool isLoginUiV2() {
    final text = loginUi?.trim() ?? '';
    if (!text.startsWith('{')) return false;
    try {
      final obj = jsonDecode(text);
      if (obj is! Map<String, dynamic>) return false;
      return obj['version'] == 2;
    } catch (_) {
      return false;
    }
  }

  /// 是否有**可用的**登录表单
  ///
  /// 对应原项目: `fun hasLoginForm(): Boolean`
  ///
  /// ⚠️ 这里必须比原项目更严格：书源经过多次编辑/导入后，`loginUi` 里
  /// 经常残留空壳（`[]`、`{}`、字符串 `null`、或解析不出任何行）。
  /// 之前只判 `!= '[]'`，于是「有 loginUrl、但 loginUi 是空壳」的源会走
  /// 对话框分支 → 对话框里没有任何表单项 → 显示「无登录配置」，
  /// 而真正可用的登录地址（loginUrl）反而没被使用。
  bool hasLoginForm() {
    final form = (loginUi ?? '').trim();
    if (form.isEmpty) return false;
    final compact = form.replaceAll(RegExp(r'\s'), '');
    // 空壳写法一律视为「没有表单」
    if (compact == '[]' || compact == '{}' || compact == 'null') return false;
    // v2 表单由脚本渲染，静态行数未知：格式正确就算有表单
    if (isLoginUiV2()) return true;
    final rows = parseLoginUi();
    return rows != null && rows.isNotEmpty;
  }

  /// 执行登录 UI v2 渲染脚本
  ///
  /// 对应原项目: `fun evalLoginUiV2(stateJson, book, chapter)`
  String? evalLoginUiV2(String stateJson, {Book? book, BookChapter? chapter}) {
    final loginJs = getLoginJs();
    if (loginJs == null || loginJs.isEmpty) {
      throw const NoStackTraceException('登录UI v2 缺少 loginUi/loginAction 脚本');
    }
    final buffer = StringBuffer();
    buffer.writeln('var __loginState = ${jsonEncode(stateJson)};');
    if (book != null) {
      buffer.writeln(
        'var book = ${jsonEncode(JsonUtils.snakeToCamelKeys(book.toJson()))};',
      );
    }
    if (chapter != null) {
      buffer.writeln(
        'var chapter = ${jsonEncode(JsonUtils.snakeToCamelKeys(chapter.toJson()))};',
      );
    }
    buffer.writeln(loginJs);
    buffer.writeln('loginUi(JSON.parse(String(__loginState)))');
    return evalJS(buffer.toString());
  }

  /// 执行登录 UI v2 动作脚本
  ///
  /// 对应原项目: `fun evalLoginActionV2(action, stateJson, formJson, book, chapter)`
  String? evalLoginActionV2(
    String action,
    String stateJson,
    String formJson, {
    Book? book,
    BookChapter? chapter,
  }) {
    final loginJs = getLoginJs();
    if (loginJs == null || loginJs.isEmpty) {
      throw const NoStackTraceException('登录UI v2 缺少 loginUi/loginAction 脚本');
    }
    final buffer = StringBuffer();
    buffer.writeln('var __loginAction = ${jsonEncode(action)};');
    buffer.writeln('var __loginState = ${jsonEncode(stateJson)};');
    buffer.writeln('var __loginForm = ${jsonEncode(formJson)};');
    if (book != null) {
      buffer.writeln(
        'var book = ${jsonEncode(JsonUtils.snakeToCamelKeys(book.toJson()))};',
      );
    }
    if (chapter != null) {
      buffer.writeln(
        'var chapter = ${jsonEncode(JsonUtils.snakeToCamelKeys(chapter.toJson()))};',
      );
    }
    buffer.writeln(loginJs);
    buffer.writeln(
      'loginAction(String(__loginAction), JSON.parse(String(__loginState)), JSON.parse(String(__loginForm)))',
    );
    return evalJS(buffer.toString());
  }

  /// 获取登录 JS 代码
  ///
  /// 对应原项目: fun getLoginJs(): String?
  ///
  /// 返回：清理后的 JS 代码
  String? getLoginJs() {
    final loginJs = loginUrl;
    if (loginJs == null) {
      return null;
    }

    if (loginJs.startsWith('@js:')) {
      return loginJs.substring(4);
    } else if (loginJs.startsWith('<js>') && loginJs.contains('</js>')) {
      const start = 4;
      final end = loginJs.lastIndexOf('</js>');
      if (end > start) {
        return loginJs.substring(start, end);
      }
    }

    return loginJs;
  }

  /// 调用 login 函数实现登录请求
  ///
  /// 对应原项目: fun login()
  void login() {
    final loginJs = getLoginJs();
    if (loginJs == null || loginJs.isEmpty) {
      return;
    }

    final js =
        '''
$loginJs
if(typeof login=='function'){
    login.apply(this);
} else {
    throw('Function login not implements!!!')
}
''';

    try {
      // 对应原项目 Line 97: evalJS(js)
      evalJS(js);
    } catch (e) {
      // login 失败不记录日志（原项目无日志）
    }
  }

  /// 解析请求头规则
  ///
  /// 对应原项目: fun getHeaderMap(hasLoginHeader: Boolean = false): HashMap< String, String >
  ///
  /// [hasLoginHeader] 是否包含登录头部
  /// 返回：请求头 Map
  Map<String, String> getHeaderMap({bool hasLoginHeader = false}) {
    final headers = <String, String>{};

    if (header != null && header!.isNotEmpty) {
      try {
        String jsonStr = header!;

        // 对应原项目 Line 107-114: 处理 @js: 和 <js> 前缀的 JS 代码
        if (jsonStr.toLowerCase().startsWith('@js:')) {
          jsonStr = evalJS(jsonStr.substring(4)).toString();
        } else if (jsonStr.toLowerCase().startsWith('<js>') &&
            jsonStr.contains('</js>')) {
          const start = 4;
          final end = jsonStr.lastIndexOf('</js>');
          if (end > start) {
            jsonStr = evalJS(jsonStr.substring(start, end)).toString();
          }
        }

        final jsonMap = _decodeHeaderJson(jsonStr);
        headers.addAll(jsonMap.map((k, v) => MapEntry(k, v.toString())));
      } catch (e) {
        // 对应原项目 AppLog.put("执行请求头规则出错\n$e", e)
        AppLog().put('执行请求头规则出错\n$e', error: e);
      }
    }

    // 添加默认 User-Agent
    //
    // 对应原项目 BaseSource.kt: `headers["User-Agent"] = AppConfig.userAgent`。
    // 此前硬编码 'Mozilla/5.0'，一旦 header 规则真正生效（书源/订阅源请求
    // 都会调用本方法），所有书源请求固定发这个残缺 UA，用户在设置里配置的
    // UA 完全失效，不少站点会因此直接回风控页。
    if (!headers.containsKey('User-Agent') &&
        !headers.containsKey('user-agent')) {
      String userAgent = HttpHelper.defaultUserAgent;
      try {
        userAgent = AppConfig.instance.userAgent;
      } catch (_) {
        // AppConfig 尚未 init（如早期导入校验）：退回 HttpHelper 的默认 UA，
        // 不能退回 'Mozilla/5.0'，那正是本次要修掉的残缺 UA。
      }
      headers['User-Agent'] = userAgent;
    }

    // 添加登录头部
    if (hasLoginHeader) {
      final loginHeaderMap = getLoginHeaderMap();
      if (loginHeaderMap != null) {
        headers.addAll(loginHeaderMap);
      }
    }

    return headers;
  }

  /// 解析请求头 JSON：严格失败后按宽容模式重试
  ///
  /// 上游用 Gson（宽容模式），`{'User-Agent':'...'}` 这种 JS 对象字面量
  /// 写法（键值用单引号）在书源里很常见；Dart 的 jsonDecode 是严格 JSON，
  /// 直接 FormatException → 请求头整条丢失，站点风控/防盗链随之失效。
  /// 宽松重试与 SourceRule._parseJsonLenient 的处理一致。
  /// 宽松解析请求头：JSON 对象 / 单引号 JSON / `Key: Value` 行格式；
  /// 非对象（如 @js: 规则返回裸 UA 字符串）按上游 `GSON.fromJsonObject().getOrNull()`
  /// 语义静默返回空 Map，不写「执行请求头规则出错」日志。
  static Map<String, dynamic> _decodeHeaderJson(String jsonStr) {
    final trimmed = jsonStr.trim();
    if (trimmed.isEmpty) return const {};
    for (final candidate in [trimmed, trimmed.replaceAll("'", '"')]) {
      try {
        final decoded = jsonDecode(candidate);
        if (decoded is Map<String, dynamic>) return decoded;
      } catch (_) {
        // 继续尝试下一种格式
      }
    }
    final lines = const LineSplitter().convert(trimmed);
    if (lines.isNotEmpty && lines.every((l) => l.contains(':'))) {
      final map = <String, dynamic>{};
      for (final line in lines) {
        final i = line.indexOf(':');
        if (i <= 0) return const {};
        map[line.substring(0, i).trim()] = line.substring(i + 1).trim();
      }
      return map;
    }
    return const {};
  }

  /// 获取用于登录的头部信息
  ///
  /// 对应原项目: fun getLoginHeader(): String?
  ///
  /// Flutter 最优方案:
  /// - cachePut() 会同时写入内存缓存和数据库
  /// - putLoginHeader() 调用后,getLoginHeader() 从内存缓存立即命中
  /// - 功能效果与原项目完全一致: put() 后 get() 能立即读到
  String? getLoginHeader() {
    // 从内存缓存获取(快速路径)
    final memoryCache = cacheGetFromMemory("loginHeader_${getKey()}");
    if (memoryCache != null) {
      return memoryCache.toString();
    }

    // 内存缓存没有,返回 null
    // 正常流程: putLoginHeader() 已写入内存缓存,这里通常能命中
    return null;
  }

  /// 获取登录头部 Map
  ///
  /// 对应原项目: fun getLoginHeaderMap(): Map< String, String >?
  Map<String, String>? getLoginHeaderMap() {
    final cache = getLoginHeader();
    if (cache == null) {
      return null;
    }

    try {
      final jsonMap = jsonDecode(cache) as Map<String, dynamic>;
      return jsonMap.map((k, v) => MapEntry(k, v.toString()));
    } catch (e) {
      // getLoginHeaderMap 解析失败不记录日志（原项目无日志）
      return null;
    }
  }

  /// 保存登录头部信息
  ///
  /// 对应原项目: fun putLoginHeader(header: String)
  void putLoginHeader(String header) {
    try {
      final headerMap = jsonDecode(header) as Map<String, dynamic>;
      final cookie = headerMap['Cookie'] ?? headerMap['cookie'];

      if (cookie != null) {
        // 对应原项目 Line 154: CookieStore.replaceCookie(getKey(), it)
        cookieStore.replaceCookie(getKey(), cookie.toString());
      }

      // 对应原项目 Line 156: CacheManager.put("loginHeader_${getKey()}", header)
      unawaited(cachePut("loginHeader_${getKey()}", header));
    } catch (e) {
      // putLoginHeader 失败不记录日志（原项目无日志）
    }
  }

  /// 移除登录头部
  void removeLoginHeader() {
    // 对应原项目 Line 160: CacheManager.delete("loginHeader_${getKey()}")
    unawaited(cacheDelete("loginHeader_${getKey()}"));
    // 对应原项目 Line 161: CookieStore.removeCookie(getKey())
    cookieStore.removeCookie(getKey());
  }

  /// 获取用户信息（AES 加密）
  String? getLoginInfo() {
    try {
      // 对应原项目 Line 170-172: AES 解密
      // 原项目: val key = AppConst.androidId.encodeToByteArray(0, 16)
      const keyString = AppConst.appTag; // 使用 appTag 作为密钥替代 androidId
      final keyBytes = Uint8List.fromList(utf8.encode(keyString));
      // 确保密钥长度为 16 字节
      final key = keyBytes.length >= 16
          ? keyBytes.sublist(0, 16)
          : Uint8List.fromList([
              ...keyBytes,
              ...List.filled(16 - keyBytes.length, 0),
            ]);

      // Flutter 最优方案: cachePut 同时写入内存缓存,保证同步读取命中
      final cache = cacheGetFromMemory("userInfo_${getKey()}");
      if (cache == null || cache.toString().isEmpty) return null;

      // 对应原项目: return AES(key).decryptStr(cache)
      final crypto = SymmetricCrypto('AES/ECB/PKCS7', key);
      return crypto.decrypt(cache.toString());
    } catch (e) {
      // 对应原项目 AppLog.put("获取登陆信息出错", e)
      AppLog().put('获取登陆信息出错', error: e);
      return null;
    }
  }

  /// 获取用户信息 Map
  ///
  /// 上游 BaseSource.kt:276-304：无存储时返回空 MutableMap；非 V2 登录 UI
  /// 还会从表单项（过滤 type == button）取默认值并回写。此前本端无数据
  /// 直接返回 null，书源 `map['key']` 会抛 TypeError。
  Map<String, String>? getLoginInfoMap() {
    try {
      final info = getLoginInfo();
      if (info != null && info.isNotEmpty) {
        final jsonMap = jsonDecode(info) as Map<String, dynamic>;
        return jsonMap.map((k, v) => MapEntry(k, v.toString()));
      }
    } catch (_) {
      // 落到默认值推导
    }

    if (isLoginUiV2() || loginUi == null || loginUi!.isEmpty) {
      return <String, String>{};
    }
    try {
      final decoded = jsonDecode(loginUi!);
      if (decoded is! List) return <String, String>{};
      final defaults = <String, String>{};
      for (final item in decoded) {
        if (item is! Map) continue;
        if (item['type']?.toString() == 'button') continue;
        final name = item['name']?.toString() ?? '';
        if (name.isEmpty) continue;
        defaults[name] = item['default']?.toString() ?? '';
      }
      if (defaults.isNotEmpty) {
        putLoginInfo(jsonEncode(defaults));
      }
      return defaults;
    } catch (_) {
      return <String, String>{};
    }
  }

  /// 保存用户信息（AES 加密）
  bool putLoginInfo(String info) {
    try {
      // 对应原项目 Line 188-190: AES 加密
      // 原项目: val key = (AppConst.androidId).encodeToByteArray(0, 16)
      const keyString = AppConst.appTag; // 使用 appTag 作为密钥替代 androidId
      final keyBytes = Uint8List.fromList(utf8.encode(keyString));
      // 确保密钥长度为 16 字节
      final key = keyBytes.length >= 16
          ? keyBytes.sublist(0, 16)
          : Uint8List.fromList([
              ...keyBytes,
              ...List.filled(16 - keyBytes.length, 0),
            ]);

      // 对应原项目: val encodeStr = SymmetricCryptoAndroid("AES", key).encryptBase64(info)
      final crypto = SymmetricCrypto('AES/ECB/PKCS7', key);
      final encodeStr = crypto.encryptBase64(info);

      if (encodeStr.isEmpty) return false;

      // 对应原项目 Line 190: CacheManager.put("userInfo_${getKey()}", encodeStr)
      unawaited(cachePut("userInfo_${getKey()}", encodeStr));
      return true;
    } catch (e) {
      // 对应原项目 AppLog.put("保存登陆信息出错", e)
      AppLog().put('保存登陆信息出错', error: e);
      return false;
    }
  }

  /// 移除用户信息
  void removeLoginInfo() {
    // 对应原项目 Line 199: CacheManager.delete("userInfo_${getKey()}")
    unawaited(cacheDelete("userInfo_${getKey()}"));
  }

  /// 设置自定义变量
  void setVariable(String? variable) {
    // 对应原项目 Line 206-211
    if (variable != null) {
      unawaited(cachePut("sourceVariable_${getKey()}", variable));
    } else {
      unawaited(cacheDelete("sourceVariable_${getKey()}"));
    }
  }

  /// 获取自定义变量
  String getVariable() {
    // 对应原项目 Line 218: return CacheManager.get("sourceVariable_${getKey()}") ?: ""
    // Flutter 最优方案: cachePut 同时写入内存缓存,保证同步读取命中
    final cache = cacheGetFromMemory("sourceVariable_${getKey()}");
    return cache?.toString() ?? '';
  }

  /// 保存数据
  String put(String key, String value) {
    // 对应原项目 Line 225: CacheManager.put("v_${getKey()}_$key", value)
    unawaited(cachePut("v_${getKey()}_$key", value));
    return value;
  }

  /// 获取保存的数据
  String get(String key) {
    // 对应原项目 Line 233: return CacheManager.get("v_${getKey()}_$key") ?: ""
    // Flutter 最优方案: cachePut 同时写入内存缓存,保证同步读取命中
    final cache = cacheGetFromMemory("v_${getKey()}_$key");
    return cache?.toString() ?? '';
  }

  /// 执行 JS（完整版本）- 对应原项目 Line 240-258
  ///
  /// [jsStr] JavaScript 代码
  /// [bindingsConfig] 额外的 bindings 配置回调（对应原项目 bindingsConfig: ScriptBindings.() -> Unit）
  ///   调用方可通过此回调向 JS 环境注入额外的 bindings（如 result、url、book 等）
  ///   回调接收 JsEngine 实例，调用方可通过 engine.evaluate() 注入变量或注册桥接方法
  ///
  /// 对应原项目:
  /// fun evalJS(jsStr: String, bindingsConfig: ScriptBindings.() -> Unit = {}): Any? {
  ///     val bindings = buildScriptBindings { bindings ->
  ///         bindings["java"] = this
  ///         bindings["source"] = this
  ///         bindings["baseUrl"] = getKey()
  ///         bindings["cookie"] = CookieStore
  ///         bindings["cache"] = CacheManager
  ///         bindings.apply(bindingsConfig)
  ///     }
  ///     ...
  /// }
  ///
  /// 保留**同步签名**是有意的：`source_login_dialog.dart` 的三处调用都通过
  /// `bindingsConfig` 注入 `var result = ...` 并注册 loginUi 专用桥，
  /// `evalJSAsync` 目前没有等价能力，直接替换会破坏登录 UI 脚本。上游
  /// `BaseSource.evalJS` 同样只是普通同步 fun（异步性放在外层 Dispatchers.IO
  /// 协程），所以这里不需要改成 Future；worker 求值覆盖的是
  /// `AnalyzeRule.evalJSAsync` 这条主链路。
  dynamic evalJS(
    String jsStr, {
    void Function(JavascriptRuntime engine)? bindingsConfig,
  }) {
    // 原项目 Rhino 在同一个 scope 里注入：
    // java / source / baseUrl / cookie / cache，并先求值 jsLib。
    // 这里手工持有管理器，确保 finally 中关闭运行时；不能直接用
    // withEngine()，因为本方法还要拿到引擎注册 sourceApi 等额外桥接。
    final manager = JsEngineManager.createSync();
    try {
      final engine = manager.createEngine('evalJS', source: this);

      // createEngine 已注册通用 JsExtensions；再注册书源作用域方法。
      final bridge = JsBridge(engine, jsExt: SourceJsExtensions(this));
      JsPackages.registerTo(bridge);
      registerSourceApiBindings(bridge, this);
      registerJavaRuntimeBindings(bridge, this);

      // Packages.java.* 兼容层与 java 对象要先于 jsLib / 用户脚本注入。
      engine.evaluate(JsPackages.jsSource);
      JsPackages.injectMissingOwner(engine, _missingOwnerUrl(this));
      engine.evaluate(kJavaObjectScript);
      injectSourceRuntimeGlobals(engine, this);

      // 同步路径无法下载远程 jsLib；内联 jsLib / 内联 JSON 会在此求值。
      String? jsLib;
      try {
        jsLib = (this as dynamic).jsLib as String?;
      } catch (_) {
        // 部分 BaseSource 实现没有 jsLib 字段
      }
      evaluateInlineJsLib(engine, jsLib);

      // jsLib 可能声明同名全局变量，重新注入以保证以书源实体为准。
      engine.evaluate(kJavaObjectScript);
      injectSourceRuntimeGlobals(engine, this);

      if (bindingsConfig != null) {
        bindingsConfig(engine);
      }

      final result = engine.evaluate(jsStr);
      if (result.isError) {
        throw Exception('JS 执行错误: ${result.stringResult}');
      }
      return result.stringResult;
    } catch (e) {
      // evalJS 执行失败，rethrow（原项目无日志，直接抛出）
      rethrow;
    } finally {
      unawaited(manager.dispose());
    }
  }

  /// 执行 JS（异步版本 - 支持ajax/webView等异步操作）
  ///
  /// 当 JS 脚本中可能包含 java.ajax()、java.webView() 等异步调用时，
  /// 必须使用此异步版本，否则同步版本检测到异步调用会静默返回 null。
  Future<dynamic> evalJSAsync(String jsStr) async {
    try {
      // 使用 AnalyzeRule 的异步 JS 执行能力
      final analyzeRule = AnalyzeRule(source: this);
      return await analyzeRule.evalJSAsync(jsStr);
    } catch (e) {
      // evalJSAsync 执行失败（原项目无日志）
      return null;
    }
  }
}
