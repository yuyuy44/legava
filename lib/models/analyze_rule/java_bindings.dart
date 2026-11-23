/// 规则 JS 中 `java` 对象的绑定脚本
///
/// 原项目把 JsExtensions 实例直接作为 `java` 变量注入 Rhino 作用域，
/// 因此 **JsExtensions 上所有公开方法都能用 java.xxx() 调用**。
///
/// 本端需要显式列出映射，早期只暴露了其中一部分，书源里调用
/// 未列出的 java 方法会得到 undefined 而静默失败（如 java.md5Encode、
/// java.htmlFormat、java.unzipFile 等），排查起来极困难。
/// 故集中在此维护，供各 JS 作用域复用。
library;

/// `java` 对象绑定脚本
///
/// 左侧为书源调用的方法名（对齐原项目 JsExtensions），
/// 右侧为 JsBridge 注册的底层函数。
const String kJavaObjectScript = '''
  // ---- HTTP 响应统一包装 ----
  //
  // 上游的 API 全是方法：body() / code() / url() / headers() / header(name) /
  // callTime() / isSuccessful() / statusMessage() / charset() / contentType()。
  // 桥接层给的是 {statusCode, body, headers, url, callTime} 这样的普通对象；
  // 只补 code()/callTime() 会让书源写 result.body() 时报 not a function。
  //
  // 为兼容「属性写法」，body/url 用可调用的函数对象（toString/valueOf 返回
  // 真实值），所以 String(r.body)、r.body + '' 仍能得到响应文本。
  function _legadoWrapHttpResponse(r) {
    if (typeof r === 'string') {
      try { r = JSON.parse(r); } catch (e) { return r; }
    }
    if (!r || typeof r !== 'object') return r;
    if (r.__legadoResponse === true) return r;

    function resolveField(v, fallback) {
      if (typeof v === 'function') {
        try { return v(); } catch (e) { return fallback; }
      }
      return (v === undefined || v === null) ? fallback : v;
    }
    var code = Number(resolveField(r.statusCode, resolveField(r.code, 0)));
    if (isNaN(code)) code = 0;
    var callMs = Number(resolveField(r.callTime, 0));
    if (isNaN(callMs)) callMs = 0;
    var bodyStr = String(resolveField(r.body, '') || '');
    var headersObj = resolveField(r.headers, {}) || {};
    var urlStr = String(resolveField(r.url, '') || '');
    var msg = String(resolveField(r.statusMessage,
      resolveField(r.message, (code >= 200 && code < 300) ? 'OK' : '')) || '');

    // 同一个值既能当方法调用（上游 body()/url()/headers()），也能当属性用
    //（本端既有代码读 r.body / JSON.stringify 整个响应）。toJSON 保证
    // 函数对象在被序列化时输出真实值，而不是被 JSON.stringify 丢掉。
    function callable(v) {
      var f = function () { return v; };
      f.toString = function () { return String(v); };
      f.valueOf = function () { return v; };
      f.toJSON = function () { return v; };
      return f;
    }
    function headerOf(name) {
      var lower = String(name).toLowerCase();
      for (var k in headersObj) {
        if (Object.prototype.hasOwnProperty.call(headersObj, k) &&
            String(k).toLowerCase() === lower) {
          return String(headersObj[k]);
        }
      }
      return '';
    }

    // headers() 是上游方法，r.headers['X'] 是本端既有写法：把键也复制到
    // 函数对象上，两种用法都能取到值。
    var headersFn = callable(headersObj);
    for (var hk in headersObj) {
      if (Object.prototype.hasOwnProperty.call(headersObj, hk)) {
        headersFn[hk] = headersObj[hk];
      }
    }

    return {
      __legadoResponse: true,
      body: callable(bodyStr),
      code: function () { return code; },
      // statusCode 保持数值属性：本端异步桥返回的就是这个字段，
      // 已有书源/测试按属性读取；方法形态用 code() 覆盖上游写法。
      statusCode: code,
      url: callable(urlStr),
      headers: headersFn,
      header: headerOf,
      callTime: function () { return callMs; },
      isSuccessful: function () { return code >= 200 && code < 300; },
      statusMessage: function () { return msg; },
      message: function () { return msg; },
      contentType: function () {
        return headerOf('Content-Type').split(';')[0].trim();
      },
      charset: function () {
        var m = headerOf('Content-Type').match(/charset\\s*=\\s*([^;\\s]+)/i);
        return m ? m[1] : 'UTF-8';
      },
      // 属性形态：JSON 序列化或旧代码直接读字段时用
      raw: {
        code: code, body: bodyStr, headers: headersObj,
        url: urlStr, callTime: callMs
      }
    };
  }

  // 用同步 HTTP 桥发一次请求并包装响应；不可用时返回 null，由调用方回落异步桥。
  // 同步脚本（jsLib 里的普通函数、发现页脚本）拿不到 Promise，异步桥在这些
  // 地方会变成 "[object Promise]"，所以优先走这里。
  function _legadoSyncHttp(method, url, headers, body) {
    if (!url || typeof pkgSyncHttp !== 'function') return null;
    var u = String(url), lower = u.toLowerCase();
    // 回环地址回落异步桥：同进程/同 isolate 的本地 server 在同步阻塞
    // 期间无法响应，会自锁到超时（与 pkgSyncAjax 的处理一致）。
    if (lower.indexOf('http://127.0.0.1') === 0 ||
        lower.indexOf('https://127.0.0.1') === 0 ||
        lower.indexOf('http://localhost') === 0 ||
        lower.indexOf('https://localhost') === 0 ||
        lower.indexOf('http://[::1]') === 0 ||
        lower.indexOf('https://[::1]') === 0) {
      return null;
    }
    try {
      var h = '{}';
      if (headers) {
        try {
          h = (typeof headers === 'string') ? headers : JSON.stringify(headers);
        } catch (e) { h = '{}'; }
      }
      var bodyB64 = '';
      if (body !== undefined && body !== null && String(body).length > 0 &&
          typeof pkgBase64Encode === 'function') {
        var s = String(body), bytes = [];
        for (var i = 0; i < s.length; i++) bytes.push(s.charCodeAt(i) & 0xff);
        bodyB64 = pkgBase64Encode(bytes);
      }
      var started = Date.now();
      var raw = pkgSyncHttp(String(url), method, h, bodyB64, '{}');
      var ms = Date.now() - started;
      var r = typeof raw === 'string' ? JSON.parse(raw) : raw;
      if (!r || typeof r !== 'object') return null;
      var c = Number(r.code);
      return _legadoWrapHttpResponse({
        statusCode: isNaN(c) ? -1 : c,
        body: String(r.body || ''),
        headers: r.headers || {},
        url: String(url),
        callTime: ms
      });
    } catch (e) {
      return null;
    }
  }

  var java = {
    // ===== 变量存取 =====
    put: function(key, value) { return javaPut(key, value); },
    get: function(key) {
      // 对齐上游 JsExtensions 的两个重载：
      //   get(key)                     → 读取变量
      //   get(url, headers[, timeout]) → 发 GET（重定向拦截专用）
      // Rhino 按参数个数分派，这里手动等价处理；否则 `java.get(url, h)`
      // 会被当成读变量返回空串，源静默拿到空响应。
      if (arguments.length >= 2) {
        // 同步脚本优先拿真实响应，不要落到 Promise
        var sync = _legadoSyncHttp('GET', arguments[0], arguments[1]);
        if (sync) return sync;
        var p = get.apply(null, arguments);
        if (p && typeof p.then === 'function') {
          return p.then(function (r) { return _legadoWrapHttpResponse(r); });
        }
        return _legadoWrapHttpResponse(p);
      }
      return javaGet(key);
    },

    // ===== 规则求值（result 为当前内容） =====
    // 上游这几个方法都有重载/额外参数，必须原样透传：
    //   getString(rule, mContent, isUrl) / getString(rule, unescape)
    //   getStringList(rule, mContent, isUrl)
    // 只传 rule 会让 `java.getString('...', false)`（不反转义）
    // 变成默认 unescape=true，HTML 实体被意外解码。
    getString: function() { return javaGetString.apply(null, arguments); },
    getStringList: function() { return javaGetStringList.apply(null, arguments); },
    getElement: function() { return javaGetElement.apply(null, arguments); },
    getElements: function() { return javaGetElements.apply(null, arguments); },
    setContent: function(content, baseUrl) { return javaSetContent(content, baseUrl); },

    // 批量正文回存（对应上游 java.cacheContent）
    // 仅在 contentBatch 规则 / JS 源 getContentBatch 函数里可用，
    // 其它场景调用会抛「java.cacheContent 只能在批量正文规则中调用」。
    cacheContent: function(chapter, content) {
      return javaCacheContent(chapter, content == undefined ? '' : content);
    },

    // createSymmetricCrypto：原项目返回 Java 对象，JS 继续调用其方法。
    // 本端用句柄中转，再在 JS 侧包装成同名对象，调用方式保持一致：
    //   java.createSymmetricCrypto("AES/ECB/PKCS7", key).decryptStr(data)
    createSymmetricCrypto: function(transformation, key, iv) {
      var h = javaCreateSymmetricCrypto(transformation, key, iv == undefined ? '' : iv);
      return {
        encrypt: function(d) { return javaCryptoEncrypt(h, d); },
        encryptBase64: function(d) { return javaCryptoEncryptBase64(h, d); },
        encryptHex: function(d) { return javaCryptoEncryptHex(h, d); },
        decrypt: function(d) { return javaCryptoDecrypt(h, d); },
        decryptStr: function(d) { return javaCryptoDecryptStr(h, d); }
      };
    },
    createAsymmetricCrypto: function(algorithm) {
      var h = javaCreateAsymmetricCrypto(algorithm);
      return {
        setPublicKey: function(k) { javaAsymSetPublicKey(h, k); return this; },
        setPrivateKey: function(k) { javaAsymSetPrivateKey(h, k); return this; },
        encrypt: function(d) { return javaAsymEncrypt(h, d); },
        encryptBase64: function(d) { return javaAsymEncryptBase64(h, d); },
        encryptHex: function(d) { return javaAsymEncryptHex(h, d); },
        decrypt: function(d) { return javaAsymDecrypt(h, d); },
        decryptStr: function(d) { return javaAsymDecryptStr(h, d); }
      };
    },
    createSign: function(algorithm) {
      var h = javaCreateSign(algorithm);
      return {
        setPrivateKey: function(k) { javaSignSetPrivateKey(h, k); return this; },
        setPublicKey: function(k) { javaSignSetPublicKey(h, k); return this; },
        sign: function(d) { return javaSignSign(h, d); },
        signBase64: function(d) { return javaSignSignBase64(h, d); },
        signHex: function(d) { return javaSignSignHex(h, d); },
        verify: function(d, s) { return javaSignVerify(h, d, s); }
      };
    },
    getSource: function() { return typeof source === 'undefined' ? null : source; },
    getKey: function() { return javaGetKey(); },
    getTag: function() { return javaGetTag(); },

    // ===== 上游 JsExtensions 里的配置读取（@JavascriptInterface） =====
    // 书源可据此自适应配色 / 排版，返回值一律是字符串（与上游一致）
    getReadBookConfig: function() { return javaGetReadBookConfig(); },
    getThemeMode: function() { return javaGetThemeMode(); },
    getThemeConfig: function() { return javaGetThemeConfig(); },

    // ===== 刷新 / 登录界面 =====
    refreshBookInfo: function() { return javaRefreshBookInfo(); },
    refreshBookToc: function() { return javaRefreshBookToc(); },
    refreshContent: function() { return javaRefreshContent(); },
    // 用指定书源搜索（对应上游 JsExtensions.searchBook）
    searchBook: function(k, s) { return javaSearchBook(k, s); },

    // 打开内置视频播放器（上游 @JavascriptInterface openVideoPlayer）
    // openVideoPlayer(url, title) / openVideoPlayer(url, title, isFloat)
    // isFloat=true 时以悬浮窗（画中画 / 页内小窗）打开
    openVideoPlayer: function(url, title, isFloat) {
      return javaOpenVideoPlayer(url, title, isFloat === true);
    },
    reLoginView: function(deltaUp) { return javaReLoginView(deltaUp); },
    open: function(url) { return javaOpen(url); },

    // ===== 网络 =====
    //
    // 这些方法在上游签名里还有 timeout / headers / cacheFirst / html 等参数，
    // 逐个硬编码会漏参（如 java.webViewGetSource 一个参数都不转发时恒返回空）。
    // 统一用 `apply(null, arguments)` 原样透传，由 Dart 桥接按需取用。
    // 书源会把 java 作为参数传进工具函数再调用（番茄 FQ_api 的 jv.ajax），
    // 这类间接调用拿不到 _preprocessJsForAsync 补的 await，异步桥会返回
    // Promise 并被 String() 成 "[object Promise]"。
    // Windows 原型里优先走同步 HTTP，与上游 Rhino 语义一致。
    ajax: function() {
      // worker isolate 的桥回调在**主 isolate** 执行：这里若走同步 Rust
      // HTTP，仍会把主 isolate 冻住（发现页内容加载转圈）。worker 的
      // 统一桥包装会 await Future，所以改走异步 ajax 桥，主 isolate
      // 事件循环保持自由。主 isolate 同步求值仍必须用同步通道。
      if (typeof __legadoWorkerIsolate === 'undefined' &&
          typeof pkgSyncAjax === 'function') {
        try {
          var syncResult = pkgSyncAjax.apply(null, arguments);
          // 宿主用 {__async:true} 表示「这条请求走异步桥」（如回环地址）
          if (syncResult && typeof syncResult === 'object' && syncResult.__async) {
            return ajax.apply(null, arguments);
          }
          // 同步通道返回空串 / 错误串，说明本次没拿到内容（HTTP 空 body、
          // 原生库异常、被限流等）。书源常写 JSON.parse(java.ajax(...))，
          // 把空串当成功结果返回会抛语义不明的
          // "Unexpected end of JSON input"；回落到异步桥再取一次。
          if (syncResult === '' ||
              (typeof syncResult === 'string' &&
               syncResult.indexOf('Error:') === 0)) {
            return ajax.apply(null, arguments);
          }
          if (syncResult !== undefined && syncResult !== null) return syncResult;
        } catch (e) {
          // 回落异步桥
        }
      }
      return ajax.apply(null, arguments);
    },
    ajaxAsync: function() { return ajaxAsync.apply(null, arguments); },
    ajaxAll: function() { return ajaxAll.apply(null, arguments); },
    ajaxAllAsync: function() { return ajaxAllAsync.apply(null, arguments); },
    // 对应上游 ajaxTestAll(urlList, timeout[, skipRateLimit])：
    // 返回响应对象数组（可 .body / .code()）
    ajaxTestAll: function() { return ajaxTestAll.apply(null, arguments); },
    connect: function() {
      var sync = _legadoSyncHttp('GET', arguments[0], arguments[1]);
      if (sync) return sync;
      var p = connect.apply(null, arguments);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    connectAsync: function() {
      var p = connectAsync.apply(null, arguments);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    // post(url, body, headers) / head(url, headers)
    post: function() {
      var sync = _legadoSyncHttp('POST', arguments[0], arguments[2], arguments[1]);
      if (sync) return sync;
      var p = post.apply(null, arguments);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    head: function() {
      var sync = _legadoSyncHttp('HEAD', arguments[0], arguments[1]);
      if (sync) return sync;
      var p = head.apply(null, arguments);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    // 上游 AnalyzeUrl.getStrResponse(jsStr, sourceRegex, useWebView)：
    // 用**当前 URL** 再请求一次，同步返回 StrResponse（可 .code() / .body）。
    // 不能靠 _preprocessJsForAsync 补 await——jsLib 里存在同步函数内调用，
    // 替换成 await 会让整段脚本语法错误。Windows 下走同步 HTTP。
    getStrResponse: function(jsStr, sourceRegex, useWebView) {
      var u = (typeof __legadoUrl !== 'undefined' && __legadoUrl) ? __legadoUrl : '';
      if (!u && typeof __legadoRuleUrl !== 'undefined') u = __legadoRuleUrl;
      if (!u) return null;
      // 与其它 HTTP 方法共用同一套同步请求 + 响应包装，callTime() 记真实耗时
      var sync = _legadoSyncHttp('GET', u, null);
      if (sync) return sync;
      return java.connect(u);
    },
    downloadFile: function() { return downloadFile.apply(null, arguments); },
    // 全平台同步通道：任何作用域都能立即拿到字符串，而不是 Promise /
    // "[object Promise]"。有 WebView 引擎的平台会在后台渲染并写缓存，
    // 后续同步调用即可拿到渲染后 HTML；失败才回落异步桥。
    webView: function(html, url, js) {
      if (typeof syncWebView === 'function') {
        // 上游允许省略 url 时用当前书源地址；发现页脚本常这么写
        var u = url || (typeof baseUrl !== 'undefined' ? baseUrl : '');
        var sync = syncWebView(html, u, js, arguments[3]);
        if (sync !== null && sync !== undefined && sync !== '') return sync;
      }
      return webView.apply(null, arguments);
    },
    webViewAsync: function() { return webViewAsync.apply(null, arguments); },
    webViewGetSource: function() { return webViewGetSource.apply(null, arguments); },
    webViewGetOverrideUrl: function() { return webViewGetOverrideUrl.apply(null, arguments); },
    startBrowser: function() { return startBrowser.apply(null, arguments); },
    startBrowserAwait: function() { return startBrowserAwait.apply(null, arguments); },
    // 上游 JsExtensions.showBrowser(url[, html, preloadJs, config])：打开**半屏**
    // 内置浏览器让用户手动操作（登录/过验证/预填表单）。
    // 走独立的 showBrowser 桥，支持 html / preloadJs / 弹窗高度配置；
    // 不再复用 startBrowser（那是全屏验证页，会保存网页源码、成功后重取）。
    showBrowser: function(url, html, preloadJs, config) {
      return showBrowser.apply(null, arguments);
    },
    openUrl: function(url) { return openUrl(url); },

    // ===== 编码 / 摘要 =====
    base64Encode: function() { return base64Encode.apply(null, arguments); },
    base64Decode: function() { return base64Decode.apply(null, arguments); },
    base64DecodeToByteArray: function() { return base64DecodeToByteArray.apply(null, arguments); },
    hexEncodeToString: function(str) { return hexEncodeToString(str); },
    hexDecodeToString: function(str) { return hexDecodeToString(str); },
    hexDecodeToByteArray: function(str) { return hexDecodeToByteArray(str); },
    md5: function(str) { return md5(str); },
    md5Encode: function(str) { return md5Encode(str); },
    md5Encode16: function(str) { return md5Encode16(str); },
    sha1: function(str) { return sha1(str); },
    sha256: function(str) { return sha256(str); },
    encodeURI: function(str, enc) { return javaEncodeURI(str, enc); },
    decodeURI: function(str) { return decodeURI(str); },
    escape: function(str) { return escape(str); },
    htmlEncode: function(str) { return htmlEncode(str); },
    htmlDecode: function(str) { return htmlDecode(str); },
    htmlFormat: function() { return htmlFormat.apply(null, arguments); },
    unicodeEscape: function(str) { return unicodeEscape(str); },
    unicodeUnescape: function(str) { return unicodeUnescape(str); },
    utf8ToGbk: function(str) { return utf8ToGbk(str); },
    aesDecodeToByteArray: function(str, key, transformation, iv) { return aesDecodeToByteArray(str, key, transformation, iv); },
    aesDecodeToString: function(str, key, transformation, iv) { return aesDecodeToString(str, key, transformation, iv); },
    aesBase64DecodeToByteArray: function(str, key, transformation, iv) { return aesBase64DecodeToByteArray(str, key, transformation, iv); },
    aesBase64DecodeToString: function(str, key, transformation, iv) { return aesBase64DecodeToString(str, key, transformation, iv); },
    aesEncodeToByteArray: function(data, key, transformation, iv) { return aesEncodeToByteArray(data, key, transformation, iv); },
    aesEncodeToString: function(data, key, transformation, iv) { return aesEncodeToString(data, key, transformation, iv); },
    aesEncodeToBase64ByteArray: function(data, key, transformation, iv) { return aesEncodeToBase64ByteArray(data, key, transformation, iv); },
    aesEncodeToBase64String: function(data, key, transformation, iv) { return aesEncodeToBase64String(data, key, transformation, iv); },
    aesDecodeArgsBase64Str: function(data, key, mode, padding, iv) { return aesDecodeArgsBase64Str(data, key, mode, padding, iv); },
    aesEncodeArgsBase64Str: function(data, key, mode, padding, iv) { return aesEncodeArgsBase64Str(data, key, mode, padding, iv); },
    desDecodeToString: function(data, key, transformation, iv) { return desDecodeToString(data, key, transformation, iv); },
    desBase64DecodeToString: function(data, key, transformation, iv) { return desBase64DecodeToString(data, key, transformation, iv); },
    desEncodeToString: function(data, key, transformation, iv) { return desEncodeToString(data, key, transformation, iv); },
    desEncodeToBase64String: function(data, key, transformation, iv) { return desEncodeToBase64String(data, key, transformation, iv); },
    tripleDESDecodeStr: function(data, key, mode, padding, iv) { return tripleDESDecodeStr(data, key, mode, padding, iv); },
    tripleDESDecodeArgsBase64Str: function(data, key, mode, padding, iv) { return tripleDESDecodeArgsBase64Str(data, key, mode, padding, iv); },
    tripleDESEncodeBase64Str: function(data, key, mode, padding, iv) { return tripleDESEncodeBase64Str(data, key, mode, padding, iv); },
    tripleDESEncodeArgsBase64Str: function(data, key, mode, padding, iv) { return tripleDESEncodeArgsBase64Str(data, key, mode, padding, iv); },
    digestHex: function(data, algorithm) { return digestHex(data, algorithm); },
    digestBase64Str: function(data, algorithm) { return digestBase64Str(data, algorithm); },
    HMacHex: function(data, algorithm, key) { return HMacHex(data, algorithm, key); },
    HMacBase64: function(data, algorithm, key) { return HMacBase64(data, algorithm, key); },
    strToBytes: function() { return strToBytes.apply(null, arguments); },
    bytesToStr: function() { return bytesToStr.apply(null, arguments); },

    // ===== 中文繁简 =====
    t2s: function(str) { return t2s(str); },
    s2t: function(str) { return s2t(str); },

    // ===== 时间 =====
    timeFormat: function(ts) { return timeFormat(ts); },
    timeFormatUTC: function(ts, fmt, sh) { return timeFormatUTC(ts, fmt, sh); },
    timestamp: function() { return timestamp(); },
    formatDate: function(ts, fmt) { return formatDate(ts, fmt); },

    // ===== cookie =====
    getCookie: function() { return cookieGetCookie.apply(null, arguments); },
    setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); },

    // ===== 文件 / 压缩包 =====
    getFile: function(path) { return getFile(path); },
    readFile: function(path) { return readFile(path); },
    readTxtFile: function(path, charsetName) { return readTxtFile(path, charsetName); },
    deleteFile: function(path) { return deleteFile(path); },
    cacheFile: function(url, saveTime) { return cacheFile(url, saveTime); },
    unzipFile: function(path) { return unzipFile(path); },
    un7zFile: function(path) { return un7zFile(path); },
    unrarFile: function(path) { return unrarFile(path); },
    unArchiveFile: function(path) { return unArchiveFile(path); },
    getTxtInFolder: function(path) { return getTxtInFolder(path); },
    getZipStringContent: function() { return getZipStringContent.apply(null, arguments); },
    getZipByteArrayContent: function() { return getZipByteArrayContent.apply(null, arguments); },
    get7zStringContent: function() { return get7zStringContent.apply(null, arguments); },
    get7zByteArrayContent: function() { return get7zByteArrayContent.apply(null, arguments); },
    getRarStringContent: function() { return getRarStringContent.apply(null, arguments); },
    getRarByteArrayContent: function() { return getRarByteArrayContent.apply(null, arguments); },

    // ===== 字体 =====
    queryTTF: function() { return queryTTF.apply(null, arguments); },
    queryTTFAsync: function() { return queryTTFAsync.apply(null, arguments); },
    queryBase64TTF: function() { return queryBase64TTF.apply(null, arguments); },
    replaceFont: function() { return replaceFont.apply(null, arguments); },

    // ===== 其它 =====
    log: function(msg) { return log(msg); },
    logType: function(msg, type) { return logType(msg, type); },
    toast: function(msg) { return toast(msg); },
    longToast: function(msg) { return longToast(msg); },
    isJson: function(str) { return isJson(str); },
    isJsonArray: function(str) { return isJsonArray(str); },
    isJsonObject: function(str) { return isJsonObject(str); },
    JSONParse: function(str) { return JSONParse(str); },
    JSONStringify: function(obj) { return JSONStringify(obj); },
    toNumChapter: function(name) { return toNumChapter(name); },
    toURL: function(url, baseUrl) {
      var r = toURL(url, baseUrl);
      if (typeof r === 'string' && r.indexOf('ERROR:') === 0) {
        throw new Error(r.substring(6));
      }
      return r;
    },
    uuid: function() { return uuid(); },
    randomUUID: function() { return randomUUID(); },
    androidId: function() { return androidId(); },
    getWebViewUA: function() { return getWebViewUA(); },
    // 上游只有 imageUrl 一个参数；透传 arguments 让多余参数由桥侧忽略，
    // 之前写死 3 参会漏传书源给的单个图片地址之外的调用形态。
    getVerificationCode: function() { return getVerificationCode.apply(null, arguments); },
    importScript: function(url) { return importScript(url); },
    reGetBook: function() { return javaReGetBook(); },
    refreshTocUrl: function() { return javaRefreshTocUrl(); },
    refreshExplore: function() { return javaRefreshExplore(); }
  };

  // ===== AnalyzeUrl 实例状态 =====
  // 上游的 `java` 就是 AnalyzeUrl 本身（class AnalyzeUrl(...) : JsExtensions），
  // 因此规则可以直接读 java.ruleUrl / java.url / java.headerMap，
  // 或调用 java.getUserAgent()。本端 java 是独立对象，改由宿主在求值前注入
  // __legado* 变量，这里用 getter 转发。
  // 未注入时（普通 AnalyzeRule.evalJS 路径）回退空值，不抛错。
  Object.defineProperty(java, 'ruleUrl', {
    get: function () {
      return typeof __legadoRuleUrl === 'undefined' ? '' : __legadoRuleUrl;
    },
    configurable: true
  });
  Object.defineProperty(java, 'url', {
    get: function () {
      return typeof __legadoUrl === 'undefined' ? '' : __legadoUrl;
    },
    configurable: true
  });
  Object.defineProperty(java, 'type', {
    get: function () {
      return typeof __legadoType === 'undefined' ? '' : __legadoType;
    },
    configurable: true
  });
  // 上游 java.headerMap 是 AnalyzeUrl 的可变 LinkedHashMap，书源会
  // `java.headerMap.put('Cookie', ...)` 直接影响本次请求。
  // 这里用普通对象承载：初始值来自 __legadoHeaderMapJson，put 通过
  // javaHeaderMapPut 记到宿主，求值结束后由 AnalyzeUrl 合并回 headerMap。
  var _legadoHeaderMap = {};
  if (typeof __legadoHeaderMapJson !== 'undefined' && __legadoHeaderMapJson) {
    try {
      var _legadoParsed = JSON.parse(__legadoHeaderMapJson);
      for (var _legadoKey in _legadoParsed) {
        if (Object.prototype.hasOwnProperty.call(_legadoParsed, _legadoKey)) {
          _legadoHeaderMap[_legadoKey] = _legadoParsed[_legadoKey];
        }
      }
    } catch (e) {
      // 解析失败按空表处理，不影响规则执行
    }
  }
  // 方法用 defineProperty 挂成不可枚举，避免污染 for...in / Object.keys
  Object.defineProperty(_legadoHeaderMap, 'put', {
    value: function (k, v) {
      var key = String(k);
      var val = v === undefined || v === null ? '' : String(v);
      this[key] = val;
      if (typeof javaHeaderMapPut === 'function') {
        try { javaHeaderMapPut(key, val); } catch (e) { /* 宿主未注册时忽略 */ }
      }
      return val;
    },
    enumerable: false, writable: true, configurable: true
  });
  Object.defineProperty(_legadoHeaderMap, 'get', {
    value: function (k) { return this[String(k)]; },
    enumerable: false, writable: true, configurable: true
  });
  Object.defineProperty(_legadoHeaderMap, 'containsKey', {
    value: function (k) {
      return Object.prototype.hasOwnProperty.call(this, String(k));
    },
    enumerable: false, writable: true, configurable: true
  });
  Object.defineProperty(_legadoHeaderMap, 'remove', {
    value: function (k) { delete this[String(k)]; },
    enumerable: false, writable: true, configurable: true
  });
  Object.defineProperty(java, 'headerMap', {
    get: function () { return _legadoHeaderMap; },
    configurable: true
  });
  java.getUserAgent = function () {
    // 规则作用域会注入 __legadoUserAgent（取自书源 header）。其它作用域
    // 没注入时回退到 WebView UA 桥，避免恒返回空串——书源常用它拼
    // 自定义请求头，空 UA 会被站点直接拒绝。
    if (typeof __legadoUserAgent !== 'undefined' && __legadoUserAgent) {
      return String(__legadoUserAgent);
    }
    try {
      if (typeof getWebViewUA === 'function') {
        return String(getWebViewUA() || '');
      }
    } catch (e) {}
    return '';
  };
  // 上游 initUrl() 是 AnalyzeUrl 的内部方法：重置并重新解析 ruleUrl，
  // 返回 Unit（在 JS 里即 undefined）。本端 URL 在求值前已解析完，
  // 无需二次解析，但保持返回 undefined 才与上游一致——这不是缺失实现。
  java.initUrl = function () { return undefined; };

  // ===== QueryTTF 对象包装 =====
  // 上游 queryTTF / queryBase64TTF 返回可直接调方法的 QueryTTF 对象；
  // 本端桥返回的是不透明句柄，书源写 ttf.getGlyfByUnicode(...) 会报
  // not a function。这里把句柄包成带 5 个方法的对象，replaceFont 仍需要
  // 原始句柄，调用前拆回去（兼顾直接传句柄的老写法）。
  function _legadoWrapQueryTTF(h) {
    if (h === null || h === undefined || h === '') return null;
    return {
      __legadoTTFHandle: h,
      getGlyfById: function (id) { return ttfGetGlyfById(h, id); },
      // 桥把 int 序列化成字符串；不转回数字的话书源里的数值比较会失败
      getGlyfIdByUnicode: function (u) {
        return Number(ttfGetGlyfIdByUnicode(h, u));
      },
      getGlyfByUnicode: function (u) { return ttfGetGlyfByUnicode(h, u); },
      getUnicodeByGlyf: function (g) {
        return Number(ttfGetUnicodeByGlyf(h, String(g)));
      },
      isBlankUnicode: function (u) {
        var v = ttfIsBlankUnicode(h, u);
        return v === true || String(v) === 'true';
      }
    };
  }
  function _legadoTTFHandle(v) {
    if (v && typeof v === 'object' && v.__legadoTTFHandle !== undefined) {
      return v.__legadoTTFHandle;
    }
    return v;
  }
  var _legadoRawQueryTTF = java.queryTTF;
  var _legadoRawQueryBase64TTF = java.queryBase64TTF;
  var _legadoRawReplaceFont = java.replaceFont;
  java.queryTTF = function () {
    return _legadoWrapQueryTTF(_legadoRawQueryTTF.apply(null, arguments));
  };
  java.queryBase64TTF = function () {
    return _legadoWrapQueryTTF(_legadoRawQueryBase64TTF.apply(null, arguments));
  };
  java.replaceFont = function (text, err, correct, filter) {
    return _legadoRawReplaceFont.call(
      null, text, _legadoTTFHandle(err), _legadoTTFHandle(correct), filter);
  };

  // ===== 并发工具（对应上游 JsExtensions.singleFlight / lock / tick + SourceLock）=====
  //
  // 状态在**宿主进程全局**（source_lock.dart），key 是 sourceKey@name。
  // 之前落在 JS 局部变量里，而 kJavaObjectScript 每次 eval 前都重新求值：
  // tick 每次都从 0 开始、singleFlight 的 epoch 无法跨调用保持。
  // 上游这两个方法返回 Unit，这里也统一返回 undefined，不再把 action 的
  // 返回值透出去。
  function _legadoConcurrencyKey(name, timeoutMs) {
    var key = javaConcurrencyKey(name, timeoutMs);
    if (typeof key === 'string' && key.indexOf('ERROR:') === 0) {
      throw new Error(key.substring(6));
    }
    return key;
  }
  function _legadoBridgeBool(v) {
    return v === true || String(v) === 'true';
  }

  java.singleFlight = function (name, action, timeoutMs) {
    var key = _legadoConcurrencyKey(name, timeoutMs);
    // 重入 / 等待期间已有一次成功执行 → 合并丢弃
    if (!_legadoBridgeBool(javaSingleFlightBegin(key))) return undefined;
    var ok = false;
    try {
      action();
      ok = true;
    } finally {
      javaSingleFlightEnd(key, ok);
    }
    return undefined;
  };

  java.lock = function (name, action, timeoutMs) {
    _legadoConcurrencyKey(name, timeoutMs);
    // 单 isolate 同步串行下，串行化的结果就是依次执行；每个调用者都执行，
    // 与上游 SourceLock.lock 的「非合并」语义一致。
    action();
    return undefined;
  };

  java.tick = function (name) {
    var key = _legadoConcurrencyKey(name);
    var v = Number(javaTick(key));
    return isNaN(v) ? 0 : v;
  };

  // ===== 配置的 Map 版本（对应上游 getReadBookConfigMap / getThemeConfigMap）=====
  // 上游返回 Map，规则里常写 java.getReadBookConfigMap().xxx；
  // 本端底层给的是 JSON 串，这里解析成对象，解析失败退化为空对象。
  // 颜色字符串 -> Int（上游 ReadBookConfig.toMap() 里的 textColorInt 等
  // 是计算属性，本端 toJson() 只持久化了字符串形式，需要补出来）。
  function _legadoColorInt(s) {
    if (typeof s !== 'string') return null;
    var h = s.trim().replace(/^#/, '');
    if (!/^[0-9a-fA-F]{6}\$/.test(h) && !/^[0-9a-fA-F]{8}\$/.test(h)) {
      return null;
    }
    var v = parseInt(h, 16);
    return isNaN(v) ? null : v;
  }
  java.getReadBookConfigMap = function () {
    try {
      var m = JSON.parse(java.getReadBookConfig());
      // 上游 toMap() 有、本端 toJson() 未持久化的计算键
      if (m.textColorInt === undefined) m.textColorInt = _legadoColorInt(m.textColor);
      if (m.textColorIntNight === undefined) m.textColorIntNight = _legadoColorInt(m.textColorNight);
      if (m.textColorIntEInk === undefined) m.textColorIntEInk = _legadoColorInt(m.textColorEInk);
      if (m.textAccentColor === undefined) m.textAccentColor = m.textColor;
      if (m.textAccentColorNight === undefined) m.textAccentColorNight = m.textColorNight;
      if (m.textAccentColorEInk === undefined) m.textAccentColorEInk = m.textColorEInk;
      if (m.textAccentColorInt === undefined) m.textAccentColorInt = _legadoColorInt(m.textAccentColor);
      if (m.textAccentColorIntNight === undefined) m.textAccentColorIntNight = _legadoColorInt(m.textAccentColorNight);
      if (m.textAccentColorIntEInk === undefined) m.textAccentColorIntEInk = _legadoColorInt(m.textAccentColorEInk);
      if (m.underlineMode === undefined) m.underlineMode = 0;
      if (m.underlineConfigVersion === undefined) m.underlineConfigVersion = 0;
      return m;
    } catch (e) { return {}; }
  };
  java.getThemeConfigMap = function () {
    try { return JSON.parse(java.getThemeConfig()); } catch (e) { return {}; }
  };

  // 部分第三方书源（尤其加密的发现规则）用裸 decode(s) 解 Base64，
  // 典型写法 JSON.parse(decode(fl_content))。若脚本自身没定义该函数，
  // 上游 Rhino 也没有内置，调用即抛 "decode is not a function"。
  // 提供全局兜底：解失败时原样返回，不遮蔽脚本后续自定义的同名函数。
  if (typeof decode !== 'function') {
    decode = function (s) {
      try { return java.base64Decode(String(s)); } catch (e) { return String(s); }
    };
  }
''';
