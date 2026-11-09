/// `java.webView` 的同步通道（全平台一致）
///
/// 上游 `JsExtensions.webView` 用 `runBlocking` 阻塞 Rhino 线程，Android
/// WebView 在 UI 线程渲染，因此书源拿到的是**同步返回的渲染后 HTML**。
/// 本端 QuickJS 与 Flutter WebView 都在主 isolate：阻塞 JS 线程会把
/// WebView 需要的事件循环一起冻住（自锁），所以直接照搬不可行。
///
/// 这里把「同步返回内容」这一半做成全平台等价，并补上渲染结果缓存：
/// - 已有 WebView 渲染结果 → 直接返回（对应上游 `cacheFirst`）
/// - 否则同步 HTTP 取页面源码；同时由调用方在后台触发一次真实 WebView
///   渲染并写回缓存，后续同步调用即可拿到渲染后 HTML
/// - 没有 WebView 引擎的平台始终返回 HTTP 源码，行为一致，不会拿到
///   Promise / "[object Promise]"
///
/// ## 为什么不照搬上游的 `isMainThread` 抛错
///
/// 上游 `JsExtensions.webView` 开头有
/// `if (isMainThread) error("webView must be called on a background thread")`，
/// 但那是**永不触发的防御性断言**：上游所有 Rhino eval 都在 Dispatchers.IO
/// 后台协程，主线程只负责 WebView 渲染。本端仍有同步求值跑在主 isolate
/// （登录 UI、URL 规则等），照搬抛错会真实且频繁触发，把「降级仍可用」
/// 变成书源直接报错。历史提交 c8bb04ef 明确选择「渲染失败不影响本次
/// 结果」，正是为了避免主 isolate 自锁导致界面冻结（279e76d2 的耗时画像
/// 里 1 秒同步桥就让发现页卡住）。
///
/// 因此这里保留降级：真正产生行为差异的场景（显式传了页面 JS 却没执行）
/// 由 `_noteSyncFallback` 写调试日志，其余场景返回 HTTP 源码本身是有效
/// 内容。worker 求值通道已能在同一次调用内等到真实渲染，降级只发生在仍
/// 留在主 isolate 的同步路径上。
library;

import '../models/debug.dart';
import '../utils/sync_http_rust.dart';
import 'cache_manager.dart';

class SyncWebView {
  /// 当前有多少个 worker isolate 求值正在等待 `syncWebView` 的结果。
  ///
  /// >0 时主 isolate 的事件循环是自由的（worker 阻塞、主 isolate await），
  /// 桥回调可以 `await` 一次真实 WebView 渲染；=0 时仍是原来的同步降级
  /// 路径，返回 Future 会破坏同 isolate 求值，故由 `JsBridge` 分流。
  static int blockingRenderDepth = 0;

  static const Duration _timeout = Duration(seconds: 30);

  /// 渲染结果缓存时长（秒）：页面结构短期内不会变，避免每次都重新渲染
  static const int _cacheSeconds = 60;

  static String _key(String url, String? javaScript) =>
      'syncWebView_${url}_${javaScript ?? ''}';

  /// 同步取页面内容
  ///
  /// [html] 非空时上游是在该 HTML 上执行 [javaScript]，同步通道没有渲染
  /// 引擎，按发现页既有做法原样返回（不丢内容）。
  static String? fetch({
    String? html,
    String? url,
    String? javaScript,
    bool cacheFirst = false,
    String sourceUrl = '',
  }) {
    if (html != null && html.isNotEmpty) {
      _noteSyncFallback('传入的 HTML', javaScript, sourceUrl);
      return html;
    }
    final target = url?.trim() ?? '';
    if (target.isEmpty) return null;

    final key = _key(target, javaScript);
    // 后台渲染完成后写入的缓存优先（上游 cacheFirst 的语义）。
    // 预渲染阶段不知道脚本会传什么 js 参数，因此它写的是 url+null；
    // 这里在精确 key 未命中时回落到该 URL 的无-js 渲染结果。
    var rendered = cacheGetFromMemory(key)?.toString();
    if (rendered == null || rendered.isEmpty) {
      rendered = cacheGetFromMemory(_key(target, null))?.toString();
    }
    if (rendered != null && rendered.isNotEmpty) return rendered;
    // 磁盘缓存由 cacheGet 异步读取，同步求值不能等待；内存未命中时继续走
    // HTTP，下一次即可命中。cacheFirst 影响降级日志，不改变同步语义。

    final response = RustSyncHttp.request(target, timeout: _timeout);
    if (response == null) return null;
    _noteSyncFallback(
      cacheFirst ? '缓存未命中后的 HTTP 源码' : 'HTTP 源码',
      javaScript,
      sourceUrl,
    );
    return response.body;
  }

  /// 后台 WebView 渲染完成后写缓存，供后续同步调用命中
  static void putRendered(String url, String? javaScript, String html) {
    if (url.isEmpty || html.isEmpty) return;
    cachePutSync(_key(url, javaScript), html, saveTime: _cacheSeconds);
    // 同时写一份按 URL 索引的结果，供传了不同 js 参数的调用兜底
    if (javaScript != null) {
      cachePutSync(_key(url, null), html, saveTime: _cacheSeconds);
    }
  }

  /// 是否已有该页面的渲染结果（预渲染阶段用来跳过重复渲染）
  static bool hasRendered(String url, String? javaScript) {
    final cached = cacheGetFromMemory(_key(url, javaScript))?.toString();
    return cached != null && cached.isNotEmpty;
  }

  /// 只在「显式传了页面 JS」时记录降级：没传 JS 时返回 HTTP 源码本身是
  /// 有效内容（只是未经渲染），记日志只会刷屏；传了 JS 却没执行才是真实
  /// 的行为差异，必须让调试面板可见。
  static void _noteSyncFallback(
    String what,
    String? javaScript,
    String sourceUrl,
  ) {
    if (javaScript == null || javaScript.isEmpty) return;
    Debug.log(
      sourceUrl: sourceUrl,
      msg: '≡JS兼容提示: java.webView 同步通道返回$what，未执行页面 JS 渲染',
      print: false,
    );
  }
}
