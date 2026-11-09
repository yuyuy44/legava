//! 跨平台同步 HTTP（供 Flutter 通过 dart:ffi 调用）
//!
//! 书源规则大量依赖「同步 HTTP」语义（原项目 Rhino 用 runBlocking 实现），
//! 而 Dart 的 HTTP 栈是异步的。这里用 Rust 的 `reqwest::blocking`
//!（内部 tokio current-thread runtime + rustls）提供一份三端通用的实现，
//! 避免为 Windows / iOS / Android 各写一套原生代码。
//!
//! 选 reqwest 而不是 ureq：只有 reqwest 支持 HTTP/2——发现页十几张封面
//! 同域并发时，h2 用一条连接多路复用，省掉十几次 TCP+TLS 握手。
//!
//! 设计约定（与上游 OkHttp 对齐）：
//!
//! 1. **原样回字节**。不按 charset 转码、不按 `Content-Encoding` 解压。
//!    番茄系书源的 jsLib（`FQ_hget`）自己读 `Content-Encoding` 再套
//!    `GZIPInputStream`，宿主一旦替它解压就会二次解压失败。
//! 2. **4xx/5xx 也回正文**。上游 OkHttp 对所有状态码都返回 Response，
//!    书源要靠错误正文判断风控/登录态。
//! 3. **进程内共享 cookie jar**。对应上游 `CookieManager` 的全局 CookieJar。
//! 4. **并发有上限**。同步调用会在 JS 线程上阻塞，不设上限会打满 fd。
//!
//! 所有导出函数均为 C ABI，且不 unwind（panic = "abort"）。

use std::cell::RefCell;
use std::collections::HashMap;
use std::ffi::{CStr, CString};
use std::io::Read;
use std::os::raw::c_char;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Condvar, Mutex, OnceLock};
use std::time::Duration;

use cookie_store::{CookieStore, RawCookie};

mod chinese;
mod compress;
mod encoding;

// 返回码
pub(crate) const OK: i32 = 0;
pub(crate) const ERR_NULL_PTR: i32 = -1;
pub(crate) const ERR_INVALID_UTF8: i32 = -2;
pub(crate) const ERR_REQUEST: i32 = -3;
pub(crate) const ERR_EMPTY_URL: i32 = -5;
pub(crate) const ERR_BAD_OPTIONS: i32 = -6;
/// 流式下载：句柄不存在 / 已关闭
pub(crate) const ERR_BAD_HANDLE: i32 = -7;
/// 流式下载：调用方取消
pub(crate) const ERR_CANCELLED: i32 = -8;

const DEFAULT_TIMEOUT_MS: u64 = 30_000;
const DEFAULT_MAX_REDIRECTS: u32 = 5;
const DEFAULT_MAX_BODY_BYTES: u64 = 32 * 1024 * 1024;

/// 同时进行的同步请求上限。
///
/// 每次 `java.ajax` / `openConnection` 都会占住一条 JS 求值线程，
/// 批量换源、批量正文时并发数很容易上两位数；不限流会打满 fd 并拖慢
/// 整个进程（TLS 握手是最贵的部分）。
const MAX_CONCURRENCY: usize = 16;

// ==================== 请求选项 ====================

#[derive(Clone, PartialEq, Eq, Hash)]
struct Opts {
    timeout_ms: u64,
    follow_redirects: bool,
    max_redirects: u32,
    cookies: bool,
    proxy: Option<String>,
    max_body_bytes: u64,
    /// 仅在调用方没显式给 `User-Agent` 时补上（对应上游 AppConfig.userAgent）
    user_agent: Option<String>,
    /// 取消句柄（可选）。不参与 agent 缓存键——它每个请求都不同，
    /// 混进去会让每次请求都新建 agent、连接池全失效。
    cancel_id: Option<u64>,
    /// 自定义 DNS：URL option 的 `dnsIp`（别名 `resolveIp`），
    /// 多个 IP 用逗号分隔。对应上游 Cronet 的 dnsAddresses。
    dns_ip: Option<String>,
}

impl Default for Opts {
    fn default() -> Self {
        Self {
            timeout_ms: DEFAULT_TIMEOUT_MS,
            follow_redirects: true,
            max_redirects: DEFAULT_MAX_REDIRECTS,
            cookies: true,
            proxy: None,
            max_body_bytes: DEFAULT_MAX_BODY_BYTES,
            user_agent: None,
            cancel_id: None,
            dns_ip: None,
        }
    }
}

impl Opts {
    /// 解析 JSON 选项。空 / 缺省一律用默认值；解析失败报错而不是静默降级，
    /// 否则「代理没生效」这类问题会查很久。
    fn from_json(raw: Option<&str>) -> Result<Self, String> {
        let mut o = Opts::default();
        let Some(text) = raw else { return Ok(o) };
        if text.trim().is_empty() {
            return Ok(o);
        }
        let value: serde_json::Value =
            serde_json::from_str(text).map_err(|e| format!("options 不是合法 JSON: {e}"))?;
        let obj = value
            .as_object()
            .ok_or_else(|| "options 必须是 JSON 对象".to_string())?;

        if let Some(v) = obj.get("timeoutMs").and_then(|v| v.as_u64()) {
            if v > 0 {
                o.timeout_ms = v;
            }
        }
        if let Some(v) = obj.get("followRedirects").and_then(|v| v.as_bool()) {
            o.follow_redirects = v;
        }
        if let Some(v) = obj.get("maxRedirects").and_then(|v| v.as_u64()) {
            o.max_redirects = v.min(u32::MAX as u64) as u32;
        }
        if let Some(v) = obj.get("cookies").and_then(|v| v.as_bool()) {
            o.cookies = v;
        }
        if let Some(v) = obj.get("proxy").and_then(|v| v.as_str()) {
            if !v.trim().is_empty() {
                o.proxy = Some(v.trim().to_string());
            }
        }
        // 上游 @SerializedName(value = "dnsIp", alternate = ["resolveIp"])
        let dns = obj
            .get("dnsIp")
            .or_else(|| obj.get("resolveIp"))
            .and_then(|v| v.as_str());
        if let Some(v) = dns {
            if !v.trim().is_empty() {
                o.dns_ip = Some(v.trim().to_string());
            }
        }
        if let Some(v) = obj.get("maxBodyBytes").and_then(|v| v.as_u64()) {
            if v > 0 {
                o.max_body_bytes = v;
            }
        }
        if let Some(v) = obj.get("userAgent").and_then(|v| v.as_str()) {
            if !v.trim().is_empty() {
                o.user_agent = Some(v.trim().to_string());
            }
        }
        if let Some(v) = obj.get("cancelId").and_then(|v| v.as_u64()) {
            o.cancel_id = Some(v);
        }
        Ok(o)
    }

    /// agent 缓存键。`user_agent` 是请求头，不影响连接池，故不参与。
    fn cache_key(&self) -> String {
        format!(
            "{}|{}|{}|{}|{}|{}|{}|{}",
            self.timeout_ms,
            self.follow_redirects,
            self.max_redirects,
            self.cookies,
            self.max_body_bytes,
            self.proxy.as_deref().unwrap_or(""),
            // dnsIp 会改变 ClientBuilder.resolve，必须参与缓存键，
            // 否则不同 IP 的请求会复用同一个 agent 而解析不生效。
            self.dns_ip.as_deref().unwrap_or(""),
            // 全局 customHosts 同样改变 DNS 映射；配置变更后必须让
            // agent 缓存失效，否则用户改了 Hosts 却仍连旧 IP。
            current_custom_hosts(),
        )
    }
}

// ==================== 全局状态 ====================

/// 全局 cookie jar（对应上游 `CookieManager` 的全局 CookieJar）。
///
/// 不用客户端自带的 cookie jar：它是每个 client 私有的，而这里会
/// 按超时/代理等选项缓存多个 agent，登录态会分裂成几份。
fn cookie_store() -> &'static Mutex<CookieStore> {
    static JAR: OnceLock<Mutex<CookieStore>> = OnceLock::new();
    JAR.get_or_init(|| Mutex::new(CookieStore::default()))
}

// ==================== 请求取消 ====================

/// 普通请求的取消标志。
///
/// 与流式下载的取消不同，这里不持有响应状态，只放一个 AtomicBool：
/// Dart 侧（主 isolate）随时可以翻它，worker isolate 正阻塞在 socket 上也能生效。
/// 只能中断「读响应体」阶段——建连 / 等响应头是同步阻塞的，
/// 无法从外部打断。
fn cancel_flags() -> &'static Mutex<HashMap<u64, Arc<AtomicBool>>> {
    static FLAGS: OnceLock<Mutex<HashMap<u64, Arc<AtomicBool>>>> = OnceLock::new();
    FLAGS.get_or_init(|| Mutex::new(HashMap::new()))
}

fn register_cancel(id: u64) -> Arc<AtomicBool> {
    let flag = Arc::new(AtomicBool::new(false));
    let mut map = cancel_flags().lock().unwrap_or_else(|e| e.into_inner());
    map.insert(id, flag.clone());
    flag
}

fn unregister_cancel(id: u64) {
    let mut map = cancel_flags().lock().unwrap_or_else(|e| e.into_inner());
    map.remove(&id);
}

/// 请求取消（Dart 侧主 isolate 直接调用，不需要经过 worker）
#[no_mangle]
pub extern "C" fn legava_http_cancel_request(id: u64) {
    let map = cancel_flags().lock().unwrap_or_else(|e| e.into_inner());
    if let Some(flag) = map.get(&id) {
        flag.store(true, Ordering::Relaxed);
    }
}

/// 保证无论从哪条路径返回都会摘掉取消标志
struct CancelGuard(Option<u64>);

impl Drop for CancelGuard {
    fn drop(&mut self) {
        if let Some(id) = self.0 {
            unregister_cancel(id);
        }
    }
}

/// agent 缓存：连接池 + TLS 会话都在 agent 里，每次请求重建会让
/// rustls 重新解析根证书（毫秒级），批量抓取时非常明显。
fn agent_cache() -> &'static Mutex<HashMap<String, reqwest::blocking::Client>> {
    static CACHE: OnceLock<Mutex<HashMap<String, reqwest::blocking::Client>>> =
        OnceLock::new();
    CACHE.get_or_init(|| Mutex::new(HashMap::new()))
}

/// 解析 dnsIp（允许 "1.2.3.4"、"1.2.3.4:443"、逗号/竖线分隔多个 IP）
fn parse_dns_addresses(raw: &str, port: u16) -> Result<Vec<std::net::SocketAddr>, String> {
    let mut out = Vec::new();
    for part in raw.split(|c| c == ',' || c == '|' || c == ';') {
        let s = part.trim();
        if s.is_empty() {
            continue;
        }
        let addr = if let Ok(sock) = s.parse::<std::net::SocketAddr>() {
            sock
        } else if let Ok(ip) = s.parse::<std::net::IpAddr>() {
            std::net::SocketAddr::new(ip, port)
        } else {
            return Err(format!("dnsIp 不是合法 IP: {s}"));
        };
        out.push(addr);
    }
    if out.is_empty() {
        return Err("dnsIp 为空".to_string());
    }
    Ok(out)
}

/// 全局自定义 Hosts（JSON 字符串），由 Dart 主 isolate 在启动 / 配置变更时写入。
///
/// Rust 的静态状态是**进程级**的，因此主 isolate 设置一次后，所有 worker
/// isolate 里的请求都能读到，不必把整张表塞进每次请求的 options。
fn custom_hosts_store() -> &'static Mutex<String> {
    static STORE: OnceLock<Mutex<String>> = OnceLock::new();
    STORE.get_or_init(|| Mutex::new(String::new()))
}

fn current_custom_hosts() -> String {
    custom_hosts_store()
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .clone()
}

/// 展开 `{"域名": "ip1,ip2"}` 或 `{"域名": ["ip1","ip2"]}`。
///
/// 对应上游 AppConfig.addressCache / String.parseIpsFromString：
/// 值可以是逗号分隔字符串或数组；非法 IP 只跳过该条，不影响其它域名。
/// 用 `resolve_to_addrs` 而不是替换 URL host —— 这样请求 Host、TLS SNI
/// 和证书校验仍用原域名，与上游 OkHttp 的 Dns 覆盖等价。
fn parse_custom_hosts(raw: &str, port: u16) -> Vec<(String, Vec<std::net::SocketAddr>)> {
    let mut out = Vec::new();
    if raw.trim().is_empty() {
        return out;
    }
    let value: serde_json::Value = match serde_json::from_str(raw) {
        Ok(v) => v,
        Err(_) => return out,
    };
    let Some(obj) = value.as_object() else {
        return out;
    };
    for (host, entry) in obj {
        let domain = host.trim();
        if domain.is_empty() {
            continue;
        }
        let joined = match entry {
            serde_json::Value::String(text) => text.clone(),
            serde_json::Value::Array(items) => items
                .iter()
                .filter_map(|v| v.as_str())
                .collect::<Vec<_>>()
                .join(","),
            _ => continue,
        };
        // 复用 dnsIp 的解析：支持逗号 / 竖线 / 分号、裸 IP 自动补端口
        if let Ok(addrs) = parse_dns_addresses(&joined, port) {
            if !addrs.is_empty() {
                out.push((domain.to_string(), addrs));
            }
        }
    }
    out
}

/// 设置全局自定义 Hosts。
///
/// `raw` 为 JSON 对象字符串；传 null / 空串表示清空。只校验「是 JSON
/// 对象」（对齐上游 isJsonObject），单条 IP 是否合法由 parse 时自行跳过。
/// 返回 0 成功，非 0 表示 UTF-8 或 JSON 格式错误，Dart 侧据此提示用户。
#[no_mangle]
pub extern "C" fn legava_http_set_custom_hosts(raw: *const c_char) -> i32 {
    let text = if raw.is_null() {
        String::new()
    } else {
        match unsafe { CStr::from_ptr(raw) }.to_str() {
            Ok(value) => value.to_string(),
            Err(_) => return ERR_INVALID_UTF8,
        }
    };
    if !text.trim().is_empty() {
        let is_object = serde_json::from_str::<serde_json::Value>(&text)
            .map(|v| v.is_object())
            .unwrap_or(false);
        if !is_object {
            return ERR_BAD_OPTIONS;
        }
    }
    *custom_hosts_store()
        .lock()
        .unwrap_or_else(|e| e.into_inner()) = text;
    OK
}

fn build_agent(o: &Opts, url: &url::Url) -> Result<reqwest::blocking::Client, String> {
    // 连接超时单独设短：这个 FFI 调用是**同步阻塞**调用方 isolate 的
    //（书源规则要求 `String(jv.ajax(...))` 立即拿到字符串），连接阶段卡住
    // 会让整个 UI 线程冻住。连接阶段快速失败，把时间留给真正的传输。
    let connect_ms = o.timeout_ms.min(8_000);
    let mut builder = reqwest::blocking::Client::builder()
        .connect_timeout(Duration::from_millis(connect_ms))
        // reqwest 的 timeout 是「从建连到响应体读完」的总预算，与 ureq 的
        // `timeout` 语义一致。
        .timeout(Duration::from_millis(o.timeout_ms))
        .redirect(if o.follow_redirects {
            reqwest::redirect::Policy::limited(o.max_redirects as usize)
        } else {
            reqwest::redirect::Policy::none()
        })
        // 每个 host 的空闲连接数。h2 下同一 host 只会用 1 条连接，
        // 但 h1 回退（服务端不支持 ALPN h2 / MITM 代理）时仍然要靠多连接，
        // 所以保留与并发上限同量级的池。
        .pool_max_idle_per_host(MAX_CONCURRENCY)
        .use_rustls_tls();
    if let Some(proxy) = &o.proxy {
        let proxy = reqwest::Proxy::all(proxy)
            .map_err(|e| format!("代理地址无效({proxy}): {e}"))?;
        builder = builder.proxy(proxy);
    }
    // 全局自定义 Hosts：先应用整张表，再让 per-URL 的 dnsIp 覆盖同域名
    // （后者更具体）。两者都只改 DNS 解析结果，不动 Host / SNI。
    let hosts = current_custom_hosts();
    if !hosts.trim().is_empty() {
        let port = url.port_or_known_default().unwrap_or(443);
        for (domain, addrs) in parse_custom_hosts(&hosts, port) {
            builder = builder.resolve_to_addrs(&domain, &addrs);
        }
    }
    if let Some(raw) = &o.dns_ip {
        let host = url
            .host_str()
            .ok_or_else(|| "dnsIp 需要合法的 HTTP URL".to_string())?;
        let port = url.port_or_known_default().unwrap_or(443);
        let addrs = parse_dns_addresses(raw, port)?;
        // 与上游 Cronet 的 dnsAddresses 等价：只改 DNS 解析结果，
        // 请求 Host / TLS SNI / 证书校验仍用原域名。
        builder = builder.resolve_to_addrs(host, &addrs);
    }
    builder
        .build()
        .map_err(|e| format!("创建 HTTP 客户端失败: {e}"))
}

fn agent_for(o: &Opts, url: &url::Url) -> Result<reqwest::blocking::Client, String> {
    let key = o.cache_key();
    {
        let cache = agent_cache().lock().unwrap_or_else(|e| e.into_inner());
        if let Some(agent) = cache.get(&key) {
            return Ok(agent.clone());
        }
    }
    let agent = build_agent(o, url)?;
    let mut cache = agent_cache().lock().unwrap_or_else(|e| e.into_inner());
    // 多源场景下选项组合很容易超过几种（不同源的 timeout/proxy/重定向不同）。
    // 之前 `len >= 8 就 clear()`：全清会让**所有**源的 TLS 会话同时失效，
    // 切一个源就重新握手一次（每次 200~500ms），多源切换时非常明显。
    // 改为容量放大 + 淘汰一半：Agent 本身很轻，会话损失也可控。
    if cache.len() >= 24 {
        let evict: Vec<String> = cache.keys().take(12).cloned().collect();
        for k in evict {
            cache.remove(&k);
        }
    }
    cache.insert(key, agent.clone());
    Ok(agent)
}

/// 计数信号量：同步请求在 JS 线程上阻塞，必须限流。
struct Semaphore {
    free: Mutex<usize>,
    cv: Condvar,
}

impl Semaphore {
    fn new(n: usize) -> Self {
        Self {
            free: Mutex::new(n),
            cv: Condvar::new(),
        }
    }

    fn acquire(&self) -> Permit<'_> {
        let mut free = self.free.lock().unwrap_or_else(|e| e.into_inner());
        while *free == 0 {
            free = self.cv.wait(free).unwrap_or_else(|e| e.into_inner());
        }
        *free -= 1;
        Permit { sem: self }
    }
}

struct Permit<'a> {
    sem: &'a Semaphore,
}

impl Drop for Permit<'_> {
    fn drop(&mut self) {
        let mut free = self.sem.free.lock().unwrap_or_else(|e| e.into_inner());
        *free += 1;
        self.sem.cv.notify_one();
    }
}

fn limiter() -> &'static Semaphore {
    static SEM: OnceLock<Semaphore> = OnceLock::new();
    SEM.get_or_init(|| Semaphore::new(MAX_CONCURRENCY))
}

thread_local! {
    /// 最近一次失败的详细信息（供 Dart 侧取回，避免只有错误码查不出原因）
    static LAST_ERROR: RefCell<CString> = RefCell::new(CString::new("").unwrap());
}

pub(crate) fn set_last_error(msg: &str) {
    // 内嵌 NUL 会让 CString::new 失败，此时退化成截断
    let sanitized = msg.replace('\0', " ");
    LAST_ERROR.with(|slot| {
        if let Ok(s) = CString::new(sanitized) {
            *slot.borrow_mut() = s;
        }
    });
}

// ==================== 请求 ====================

struct Response {
    status: i32,
    body: Vec<u8>,
    headers: String,
    /// 重定向后的最终 URL（未重定向时等于请求 URL）
    final_url: String,
    /// 是否发生过重定向。
    ///
    /// 只判定「有没有」而不给完整跳转链——够用：
    /// 调用方（`web_book` / `rss`）只关心 `redirects.isNotEmpty`。
    redirected: bool,
}

/// 建请求并发送，返回响应 + 解析后的 URL + 并发许可
///
/// 抽出来给「一次性读取」（[`perform`]）和「流式读取」（[`legava_http_open`]）
/// 共用：两者在建请求、补 UA/Cookie、限流、处理 4xx/5xx 这些行为上必须完全一致，
/// 否则下载和页面请求会出现「一个能通一个不通」。
///
/// 返回的 [`Permit`] 必须活到读取结束——流式路径把它存进句柄，
/// 保证同时打开的下载数也受 [`MAX_CONCURRENCY`] 限制。
fn send_request(
    url: &str,
    method: &str,
    headers: &[(String, String)],
    body: Option<&[u8]>,
    opts: &Opts,
) -> Result<(reqwest::blocking::Response, url::Url, Permit<'static>), String> {
    // cookie 的作用域判定与 dnsIp 的 resolve 都需要解析后的 URL。
    let parsed_url =
        url::Url::parse(url).map_err(|e| format!("url 解析失败({url}): {e}"))?;
    let client = agent_for(opts, &parsed_url)?;

    let method_upper = method.to_uppercase();
    let http_method = reqwest::Method::from_bytes(method_upper.as_bytes())
        .map_err(|e| format!("不支持的请求方法 {method_upper}: {e}"))?;
    let mut request = client.request(http_method, url);

    let mut has_user_agent = false;
    let mut has_cookie = false;
    let mut skipped: Vec<String> = Vec::new();
    for (key, value) in headers {
        if key.eq_ignore_ascii_case("user-agent") {
            has_user_agent = true;
        }
        if key.eq_ignore_ascii_case("cookie") {
            has_cookie = true;
        }
        // 非法头名（含非 ASCII / 空格）会让整个请求失败。书源里偶有脏头，
        // 这里跳过并记一笔，比整条请求报错更接近上游 OkHttp 的行为
        //（OkHttp 对非法头名是抛异常，但那会让整本书打不开）。
        match (
            reqwest::header::HeaderName::from_bytes(key.as_bytes()),
            reqwest::header::HeaderValue::from_str(value),
        ) {
            (Ok(name), Ok(val)) => request = request.header(name, val),
            _ => skipped.push(format!("{key}={value}")),
        }
    }
    if !skipped.is_empty() {
        // 只在调试构建里提示，不能写 last_error：那是失败原因，
        // 成功请求上置错会让 Dart 侧把正常响应误判成失败。
        #[cfg(debug_assertions)]
        eprintln!("已跳过非法请求头: {}", skipped.join("; "));
    }
    // 书源大多自带 UA；没带时补应用设置里的默认值，避免露出 reqwest/x.y
    if !has_user_agent {
        if let Some(ua) = &opts.user_agent {
            request = request.header(reqwest::header::USER_AGENT, ua.as_str());
        }
    }
    // 书源显式给了 Cookie 头就以它为准（上游也是 setRequestProperty 覆盖）
    if opts.cookies && !has_cookie {
        if let Some(cookie_header) = cookie_header_for(&parsed_url) {
            request = request.header(reqwest::header::COOKIE, cookie_header);
        }
    }

    let _permit = limiter().acquire();

    // reqwest 把 4xx/5xx 当作正常响应（不像 ureq 的 Err(Status)），
    // 正好符合书源需求：错误正文里常有风控提示/登录跳转，要原样交给规则。
    let response = match body {
        Some(bytes) => request.body(bytes.to_vec()).send(),
        None => request.send(),
    }
    .map_err(|e| format!("请求失败: {e}"))?;

    // Set-Cookie 必须在读 body 之前收集（Response 读完就没了）
    if opts.cookies {
        store_response_cookies(&response, &parsed_url);
    }

    Ok((response, parsed_url, _permit))
}

/// 把响应头原样拼成 `Key: Value\n`（同名多值重复出现）
///
/// 书源要按它决定是否解压、是否跳转，所以不能丢任何一条。
fn collect_headers(response: &reqwest::blocking::Response) -> String {
    let mut header_text = String::new();
    // iter() 会逐条给出同名多值（Set-Cookie 等），不能只取第一条
    for (name, value) in response.headers() {
        header_text.push_str(name.as_str());
        header_text.push_str(": ");
        header_text.push_str(&String::from_utf8_lossy(value.as_bytes()));
        header_text.push('\n');
    }
    header_text
}

/// 一次性读取响应体
fn perform(
    url: &str,
    method: &str,
    headers: &[(String, String)],
    body: Option<&[u8]>,
    opts: &Opts,
) -> Result<Response, String> {
    // 注册取消标志。CancelGuard 在函数任意返回路径上都会摘掉它，
    // 否则 map 会随请求数无限增长。
    let cancel = opts.cancel_id.map(register_cancel);
    let _guard = CancelGuard(opts.cancel_id);

    if let Some(flag) = &cancel {
        if flag.load(Ordering::Relaxed) {
            return Err("请求已取消".to_string());
        }
    }

    let (response, _parsed_url, _permit) =
        send_request(url, method, headers, body, opts)?;

    let status = response.status().as_u16() as i32;
    let final_url = response.url().as_str().to_string();
    let redirected = final_url != url;
    let header_text = collect_headers(&response);

    // 诊断开关：`LEGAVA_HTTP_TRACE=1` 时把协议版本打到 stderr。
    // 用来确认 h2 是否真的协商成功（服务端不支持 ALPN h2 或走 MITM 代理时
    // 会静默退回 HTTP/1.1，从 Dart 侧完全看不出来）。
    if std::env::var_os("LEGAVA_HTTP_TRACE").is_some() {
        eprintln!(
            "[legava_http] {} {} -> {:?}",
            url,
            status,
            response.version()
        );
    }

    // 分块读：每块之间检查取消标志。
    // `read_to_end` 是一次性阻塞，无法中断；分块后「离屏的封面」能在
    // 下一个 64KB 边界立刻放弃，把 worker 让给视口内的请求。
    // 建连 / 等响应头阶段仍无法打断（同步阻塞模型）。
    let mut bytes = Vec::new();
    // reqwest 的 blocking Response 实现了 Read，直接当 reader 用
    let mut reader = std::io::Read::take(response, opts.max_body_bytes);
    let mut buf = [0u8; 64 * 1024];
    loop {
        if let Some(flag) = &cancel {
            if flag.load(Ordering::Relaxed) {
                return Err("请求已取消".to_string());
            }
        }
        let n = reader
            .read(&mut buf)
            .map_err(|e| format!("读取响应体失败: {e}"))?;
        if n == 0 {
            break;
        }
        bytes.extend_from_slice(&buf[..n]);
    }

    Ok(Response {
        status,
        body: bytes,
        headers: header_text,
        final_url,
        redirected,
    })
}

/// 取本次请求要带的 `Cookie` 头（`k=v; k2=v2`），无匹配返回 None。
fn cookie_header_for(url: &url::Url) -> Option<String> {
    let jar = cookie_store().lock().unwrap_or_else(|e| e.into_inner());
    let pairs: Vec<String> = jar
        .get_request_values(url)
        .map(|(name, value)| format!("{name}={value}"))
        .collect();
    if pairs.is_empty() {
        None
    } else {
        Some(pairs.join("; "))
    }
}

/// 把响应里的 `Set-Cookie` 写进全局 jar。
///
/// 存到**重定向后的最终 URL**：登录接口常先 302 到带 cookie 的地址，
/// 按原始 URL 存会让作用域算错。
fn store_response_cookies(response: &reqwest::blocking::Response, requested: &url::Url) {
    let final_url = url::Url::parse(response.url().as_str())
        .unwrap_or_else(|_| requested.clone());
    let cookies: Vec<RawCookie<'static>> = response
        .headers()
        .get_all(reqwest::header::SET_COOKIE)
        .iter()
        .filter_map(|value| value.to_str().ok())
        .filter_map(|value| RawCookie::parse(value.to_string()).ok())
        .map(|c| c.into_owned())
        .collect();
    if cookies.is_empty() {
        return;
    }
    let mut jar = cookie_store().lock().unwrap_or_else(|e| e.into_inner());
    jar.store_response_cookies(cookies.into_iter(), &final_url);
}

/// 写入输出缓冲：空正文写空指针，非空则移交所有权给调用方（用
/// [`legava_bytes_free`] 释放）。
pub(crate) unsafe fn write_out(ptr: *mut *mut u8, len_ptr: *mut usize, data: Vec<u8>) {
    if data.is_empty() {
        *ptr = std::ptr::null_mut();
        *len_ptr = 0;
        return;
    }
    let boxed = data.into_boxed_slice();
    *len_ptr = boxed.len();
    *ptr = Box::into_raw(boxed) as *mut u8;
}

pub(crate) unsafe fn cstr<'a>(ptr: *const c_char) -> Option<&'a str> {
    if ptr.is_null() {
        return None;
    }
    CStr::from_ptr(ptr).to_str().ok()
}

// ==================== 导出：请求 ====================

/// 同步发起一次 HTTP 请求（带选项）。
///
/// # 参数
/// - `url`：请求地址（UTF-8）
/// - `method`：GET / POST / PUT / DELETE / HEAD / PATCH，为空则按 GET
/// - `headers`：请求头，格式 `Key: Value`，多个用 `\n` 分隔；可为空
/// - `body_ptr` / `body_len`：请求体字节；`body_ptr` 为空或 `body_len` 为 0 时无 body
/// - `options_json`：JSON 选项，可为空。字段：
///   `timeoutMs` / `followRedirects` / `maxRedirects` / `cookies` /
///   `proxy`（`http://` 或 `socks5://`）/ `maxBodyBytes` / `userAgent`
/// - `out_status`：接收 HTTP 状态码
/// - `out_body` / `out_body_len`：接收响应体原始字节；用完必须
///   [`legava_bytes_free`]
/// - `out_headers` / `out_headers_len`：接收响应头（`Key: Value\n`），
///   同名多值会重复出现；同样需要 [`legava_bytes_free`]
///
/// # 返回
/// 0 成功（注意：HTTP 4xx/5xx 也算成功，状态码在 `out_status`），负数为错误码。
#[no_mangle]
pub unsafe extern "C" fn legava_http_request_ex2(
    url: *const c_char,
    method: *const c_char,
    headers: *const c_char,
    body_ptr: *const u8,
    body_len: usize,
    options_json: *const c_char,
    out_status: *mut i32,
    out_body: *mut *mut u8,
    out_body_len: *mut usize,
    out_headers: *mut *mut u8,
    out_headers_len: *mut usize,
    out_final_url: *mut *mut u8,
    out_final_url_len: *mut usize,
    out_redirected: *mut i32,
) -> i32 {
    if url.is_null()
        || out_status.is_null()
        || out_body.is_null()
        || out_body_len.is_null()
        || out_headers.is_null()
        || out_headers_len.is_null()
    {
        return ERR_NULL_PTR;
    }
    *out_body = std::ptr::null_mut();
    *out_body_len = 0;
    *out_headers = std::ptr::null_mut();
    *out_headers_len = 0;
    *out_status = 0;
    if !out_final_url.is_null() {
        *out_final_url = std::ptr::null_mut();
    }
    if !out_final_url_len.is_null() {
        *out_final_url_len = 0;
    }
    if !out_redirected.is_null() {
        *out_redirected = 0;
    }

    let url = match cstr(url) {
        Some(s) if !s.is_empty() => s,
        Some(_) => {
            set_last_error("url 为空");
            return ERR_EMPTY_URL;
        }
        None => {
            set_last_error("url 不是合法 UTF-8");
            return ERR_INVALID_UTF8;
        }
    };

    let method = cstr(method).unwrap_or("GET");

    let mut header_list: Vec<(String, String)> = Vec::new();
    if let Some(raw) = cstr(headers) {
        for line in raw.split('\n') {
            if let Some(idx) = line.find(':') {
                let key = line[..idx].trim();
                let value = line[idx + 1..].trim();
                if !key.is_empty() {
                    header_list.push((key.to_string(), value.to_string()));
                }
            }
        }
    }

    let opts = match Opts::from_json(cstr(options_json)) {
        Ok(o) => o,
        Err(e) => {
            set_last_error(&e);
            return ERR_BAD_OPTIONS;
        }
    };

    let body: Option<&[u8]> = if body_ptr.is_null() || body_len == 0 {
        None
    } else {
        Some(std::slice::from_raw_parts(body_ptr, body_len))
    };

    match perform(url, method, &header_list, body, &opts) {
        Ok(response) => {
            *out_status = response.status;
            write_out(out_body, out_body_len, response.body);
            write_out(out_headers, out_headers_len, response.headers.into_bytes());
            if !out_final_url.is_null() && !out_final_url_len.is_null() {
                write_out(
                    out_final_url,
                    out_final_url_len,
                    response.final_url.into_bytes(),
                );
            }
            if !out_redirected.is_null() {
                *out_redirected = if response.redirected { 1 } else { 0 };
            }
            OK
        }
        Err(msg) => {
            set_last_error(&msg);
            ERR_REQUEST
        }
    }
}

/// 旧签名（不取最终 URL / 重定向标记），内部转发到
/// [`legava_http_request_ex2`]。
#[no_mangle]
pub unsafe extern "C" fn legava_http_request_ex(
    url: *const c_char,
    method: *const c_char,
    headers: *const c_char,
    body_ptr: *const u8,
    body_len: usize,
    options_json: *const c_char,
    out_status: *mut i32,
    out_body: *mut *mut u8,
    out_body_len: *mut usize,
    out_headers: *mut *mut u8,
    out_headers_len: *mut usize,
) -> i32 {
    legava_http_request_ex2(
        url,
        method,
        headers,
        body_ptr,
        body_len,
        options_json,
        out_status,
        out_body,
        out_body_len,
        out_headers,
        out_headers_len,
        std::ptr::null_mut(),
        std::ptr::null_mut(),
        std::ptr::null_mut(),
    )
}

// ==================== 导出：流式下载 ====================
//
// 为什么不用「一次性读完再写盘」：书籍文件动辄几十上百 MB，整包进内存会
// 在低端机上直接 OOM；而且没有中间进度，取消也只能等整包读完。
//
// 为什么不用 FFI 回调上报进度：Rust 线程回调 Dart 需要 native port，
// 而调用方 isolate 正阻塞在这个 FFI 里，收不到消息。改成「句柄 + 分块读」，
// 进度和取消都由 Dart 侧在两次 read 之间决定，简单且可测。

struct StreamState {
    reader: Box<dyn Read + Send>,
    /// 下载期间一直持有并发许可，避免同时打开过多下载把 fd 打满
    _permit: Permit<'static>,
    cancel: Arc<AtomicBool>,
}

type StreamSlot = Arc<Mutex<StreamState>>;

/// 注册表同时存取消标志的克隆。
///
/// 取消必须**不碰流的 Mutex**：`read` 可能正卡在 socket 上（最长到读超时），
/// 若取消要等它释放锁，用户点了取消也要等好几秒才生效。
fn streams() -> &'static Mutex<HashMap<u64, (StreamSlot, Arc<AtomicBool>)>> {
    static S: OnceLock<Mutex<HashMap<u64, (StreamSlot, Arc<AtomicBool>)>>> =
        OnceLock::new();
    S.get_or_init(|| Mutex::new(HashMap::new()))
}

fn next_stream_id() -> u64 {
    static N: AtomicU64 = AtomicU64::new(1);
    N.fetch_add(1, Ordering::Relaxed)
}

fn take_stream(id: u64) -> Option<(StreamSlot, Arc<AtomicBool>)> {
    streams()
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .get(&id)
        .cloned()
}

/// 打开一个流式响应，返回句柄。
///
/// 除 `out_id` 外的出参与 [`legava_http_request_ex2`] 含义相同；
/// `out_total_len` 取 `Content-Length`，未知时写 -1。
///
/// # 返回
/// 0 成功（4xx/5xx 也算成功，状态码在 `out_status`），负数为错误码。
/// 成功后必须调用 [`legava_http_close`] 释放句柄，否则并发许可不会归还。
#[no_mangle]
pub unsafe extern "C" fn legava_http_open(
    url: *const c_char,
    method: *const c_char,
    headers: *const c_char,
    body_ptr: *const u8,
    body_len: usize,
    options_json: *const c_char,
    out_id: *mut u64,
    out_status: *mut i32,
    out_headers: *mut *mut u8,
    out_headers_len: *mut usize,
    out_total_len: *mut i64,
    out_final_url: *mut *mut u8,
    out_final_url_len: *mut usize,
) -> i32 {
    if url.is_null() || out_id.is_null() || out_status.is_null() {
        return ERR_NULL_PTR;
    }
    *out_id = 0;
    *out_status = 0;
    if !out_total_len.is_null() {
        *out_total_len = -1;
    }

    let url = match cstr(url) {
        Some(s) if !s.is_empty() => s,
        Some(_) => {
            set_last_error("url 为空");
            return ERR_EMPTY_URL;
        }
        None => {
            set_last_error("url 不是合法 UTF-8");
            return ERR_INVALID_UTF8;
        }
    };
    let method = cstr(method).unwrap_or("GET");

    let mut header_list: Vec<(String, String)> = Vec::new();
    if let Some(raw) = cstr(headers) {
        for line in raw.split('\n') {
            if let Some(idx) = line.find(':') {
                let key = line[..idx].trim();
                let value = line[idx + 1..].trim();
                if !key.is_empty() {
                    header_list.push((key.to_string(), value.to_string()));
                }
            }
        }
    }

    let opts = match Opts::from_json(cstr(options_json)) {
        Ok(o) => o,
        Err(e) => {
            set_last_error(&e);
            return ERR_BAD_OPTIONS;
        }
    };

    let body: Option<&[u8]> = if body_ptr.is_null() || body_len == 0 {
        None
    } else {
        Some(std::slice::from_raw_parts(body_ptr, body_len))
    };

    let (response, _parsed_url, permit) =
        match send_request(url, method, &header_list, body, &opts) {
            Ok(v) => v,
            Err(msg) => {
                set_last_error(&msg);
                return ERR_REQUEST;
            }
        };

    let status = response.status().as_u16() as i32;
    let final_url = response.url().as_str().to_string();
    let header_text = collect_headers(&response);
    let total = response
        .headers()
        .get(reqwest::header::CONTENT_LENGTH)
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.parse::<i64>().ok())
        .unwrap_or(-1);

    let id = next_stream_id();
    let cancel = Arc::new(AtomicBool::new(false));
    let state = StreamState {
        reader: Box::new(response),
        _permit: permit,
        cancel: cancel.clone(),
    };
    streams()
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .insert(id, (Arc::new(Mutex::new(state)), cancel));

    *out_id = id;
    *out_status = status;
    if !out_total_len.is_null() {
        *out_total_len = total;
    }
    if !out_headers.is_null() && !out_headers_len.is_null() {
        write_out(out_headers, out_headers_len, header_text.into_bytes());
    }
    if !out_final_url.is_null() && !out_final_url_len.is_null() {
        write_out(out_final_url, out_final_url_len, final_url.into_bytes());
    }
    OK
}

/// 从流里读一块。
///
/// # 返回
/// - `> 0`：读到的字节数
/// - `0`：结束（EOF）
/// - [`ERR_BAD_HANDLE`]：句柄不存在（已关闭）
/// - [`ERR_CANCELLED`]：调用方已取消
/// - [`ERR_REQUEST`]：读失败，详情见 [`legava_http_last_error`]
#[no_mangle]
pub unsafe extern "C" fn legava_http_read(id: u64, buf: *mut u8, cap: usize) -> i32 {
    if buf.is_null() || cap == 0 {
        return ERR_NULL_PTR;
    }
    let Some((slot, cancel)) = take_stream(id) else {
        return ERR_BAD_HANDLE;
    };
    if cancel.load(Ordering::Relaxed) {
        return ERR_CANCELLED;
    }
    // 只锁这一条流，别把整个注册表锁住——否则并行下载会互相阻塞
    let mut state = slot.lock().unwrap_or_else(|e| e.into_inner());
    if state.cancel.load(Ordering::Relaxed) {
        return ERR_CANCELLED;
    }
    let slice = std::slice::from_raw_parts_mut(buf, cap);
    match state.reader.read(slice) {
        Ok(n) => n as i32,
        Err(e) => {
            set_last_error(&format!("读取失败: {e}"));
            ERR_REQUEST
        }
    }
}

/// 请求取消（下一次 [`legava_http_read`] 会返回 [`ERR_CANCELLED`]）
#[no_mangle]
pub extern "C" fn legava_http_cancel(id: u64) {
    // 只翻标志，不碰流的锁：read 可能正阻塞在 socket 上
    if let Some((_, cancel)) = take_stream(id) {
        cancel.store(true, Ordering::Relaxed);
    }
}

/// 关闭句柄并归还并发许可。重复关闭返回 [`ERR_BAD_HANDLE`]。
#[no_mangle]
pub extern "C" fn legava_http_close(id: u64) -> i32 {
    let removed = streams()
        .lock()
        .unwrap_or_else(|e| e.into_inner())
        .remove(&id);
    if removed.is_some() {
        OK
    } else {
        ERR_BAD_HANDLE
    }
}

/// 同步发起一次 HTTP 请求（全默认选项）。
///
/// 保留旧签名，内部转发到 [`legava_http_request_ex`]。
#[no_mangle]
pub unsafe extern "C" fn legava_http_request(
    url: *const c_char,
    method: *const c_char,
    headers: *const c_char,
    body_ptr: *const u8,
    body_len: usize,
    out_status: *mut i32,
    out_body: *mut *mut u8,
    out_body_len: *mut usize,
    out_headers: *mut *mut u8,
    out_headers_len: *mut usize,
) -> i32 {
    legava_http_request_ex(
        url,
        method,
        headers,
        body_ptr,
        body_len,
        std::ptr::null(),
        out_status,
        out_body,
        out_body_len,
        out_headers,
        out_headers_len,
    )
}

// ==================== 导出：辅助 ====================

/// 释放 [`legava_http_request`] / [`legava_http_request_ex`] 分配的缓冲
#[no_mangle]
pub unsafe extern "C" fn legava_bytes_free(ptr: *mut u8, len: usize) {
    if ptr.is_null() {
        return;
    }
    let slice = std::slice::from_raw_parts_mut(ptr, len);
    let _ = Box::from_raw(slice as *mut [u8]);
}

/// 取本线程最近一次失败的详细信息。
///
/// 返回的指针归库所有，**下次调用即失效**，调用方应立刻复制成 Dart 字符串。
#[no_mangle]
pub extern "C" fn legava_http_last_error() -> *const c_char {
    LAST_ERROR.with(|slot| slot.borrow().as_ptr())
}

/// 清空进程内 cookie jar（对应上游「清除 Cookie」）。
#[no_mangle]
pub extern "C" fn legava_http_clear_cookies() {
    let mut jar = cookie_store().lock().unwrap_or_else(|e| e.into_inner());
    jar.clear();
}

/// 库版本号（诊断用，确认加载的是哪一份产物）
#[no_mangle]
pub extern "C" fn legava_http_version() -> *const c_char {
    static VERSION: OnceLock<CString> = OnceLock::new();
    VERSION
        .get_or_init(|| CString::new(env!("CARGO_PKG_VERSION")).unwrap())
        .as_ptr()
}

#[cfg(test)]
mod tests {
    use super::parse_custom_hosts;

    #[test]
    fn parse_string_and_array_values() {
        let out = parse_custom_hosts(
            r#"{"a.example":"1.2.3.4,5.6.7.8","b.example":["9.10.11.12"]}"#,
            443,
        );
        assert_eq!(out.len(), 2);
        let a = out.iter().find(|(host, _)| host == "a.example").unwrap();
        assert_eq!(a.1.len(), 2);
        assert_eq!(a.1[0].ip().to_string(), "1.2.3.4");
        assert_eq!(a.1[0].port(), 443);
        let b = out.iter().find(|(host, _)| host == "b.example").unwrap();
        assert_eq!(b.1[0].ip().to_string(), "9.10.11.12");
    }

    #[test]
    fn skips_invalid_entries_and_non_objects() {
        assert!(parse_custom_hosts("[]", 443).is_empty());
        assert!(parse_custom_hosts("not json", 443).is_empty());
        assert!(parse_custom_hosts("", 443).is_empty());
        let out = parse_custom_hosts(
            r#"{"good":"1.2.3.4","bad":"not-an-ip","num":123,"empty":[]}"#,
            443,
        );
        assert_eq!(out.len(), 1);
        assert_eq!(out[0].0, "good");
    }

    #[test]
    fn explicit_port_is_kept() {
        let out = parse_custom_hosts(r#"{"v6":"[::1]:8443"}"#, 443);
        assert_eq!(out.len(), 1);
        assert_eq!(out[0].1[0].port(), 8443);
    }
}
