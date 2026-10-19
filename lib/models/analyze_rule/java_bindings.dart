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
  // 上游 connect/head 返回 StrResponse 对象，调用方常用 result.callTime()
  // 测速；桥接层传入的是普通对象 + 数值字段，这里补同名方法。
  function _legadoWrapHttpResponse(r) {
    if (typeof r === 'string') {
      try { r = JSON.parse(r); } catch (e) { return r; }
    }
    if (r && typeof r === 'object' && r.callTime !== undefined &&
        typeof r.callTime !== 'function') {
      var t = Number(r.callTime);
      if (isNaN(t)) t = 0;
      r.callTime = function() { return t; };
    }
    return r;
  }

  var java = {
    // ===== 变量存取 =====
    put: function(key, value) { return javaPut(key, value); },
    get: function(key) { return javaGet(key); },

    // ===== 规则求值（result 为当前内容） =====
    getString: function(rule) { return javaGetString(rule); },
    getStringList: function(rule) { return javaGetStringList(rule); },
    getElement: function(rule) { return javaGetElement(rule); },
    getElements: function(rule) { return javaGetElements(rule); },
    setContent: function(content, baseUrl) { return javaSetContent(content, baseUrl); },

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

    // ===== 刷新 / 登录界面 =====
    refreshBookInfo: function() { return javaRefreshBookInfo(); },
    refreshBookToc: function() { return javaRefreshBookToc(); },
    refreshContent: function() { return javaRefreshContent(); },
    reLoginView: function(deltaUp) { return javaReLoginView(deltaUp); },
    open: function(url) { return javaOpen(url); },

    // ===== 网络 =====
    ajax: function(url) { return ajax(url); },
    ajaxAsync: function(url) { return ajaxAsync(url); },
    ajaxAll: function(list) { return ajaxAll(list); },
    ajaxAllAsync: function(list) { return ajaxAllAsync(list); },
    connect: function(url) {
      var p = connect(url);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    connectAsync: function(url) {
      var p = connectAsync(url);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    post: function(url, body, headers) { return post(url, body, headers); },
    head: function(url, headers) {
      var p = head(url, headers);
      if (p && typeof p.then === 'function') {
        return p.then(function(r) { return _legadoWrapHttpResponse(r); });
      }
      return _legadoWrapHttpResponse(p);
    },
    downloadFile: function(content, url) { return downloadFile(content, url); },
    webView: function(html, url, js) { return webView(html, url, js); },
    webViewAsync: function(html, url, js) { return webViewAsync(html, url, js); },
    webViewGetSource: function() { return webViewGetSource(); },
    webViewGetOverrideUrl: function() { return webViewGetOverrideUrl(); },
    startBrowser: function(url, title) { return startBrowser(url, title); },
    startBrowserAwait: function(url, title) { return startBrowserAwait(url, title); },
    openUrl: function(url) { return openUrl(url); },

    // ===== 编码 / 摘要 =====
    base64Encode: function(str) { return base64Encode(str); },
    base64Decode: function(str) { return base64Decode(str); },
    base64DecodeToByteArray: function(str) { return base64DecodeToByteArray(str); },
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
    htmlFormat: function(str) { return htmlFormat(str); },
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
    strToBytes: function(str) { return strToBytes(str); },
    bytesToStr: function(bytes) { return bytesToStr(bytes); },

    // ===== 中文繁简 =====
    t2s: function(str) { return t2s(str); },
    s2t: function(str) { return s2t(str); },

    // ===== 时间 =====
    timeFormat: function(ts) { return timeFormat(ts); },
    timeFormatUTC: function(ts, fmt, sh) { return timeFormatUTC(ts, fmt, sh); },
    timestamp: function() { return timestamp(); },
    formatDate: function(ts, fmt) { return formatDate(ts, fmt); },

    // ===== cookie =====
    getCookie: function(tag) { return cookieGetCookie(tag); },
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
    getZipStringContent: function(url, path) { return getZipStringContent(url, path); },
    getZipByteArrayContent: function(url, path) { return getZipByteArrayContent(url, path); },
    get7zStringContent: function(url, path) { return get7zStringContent(url, path); },
    get7zByteArrayContent: function(url, path) { return get7zByteArrayContent(url, path); },
    getRarStringContent: function(url, path) { return getRarStringContent(url, path); },
    getRarByteArrayContent: function(url, path) { return getRarByteArrayContent(url, path); },

    // ===== 字体 =====
    queryTTF: function(str) { return queryTTF(str); },
    queryTTFAsync: function(str) { return queryTTFAsync(str); },
    queryBase64TTF: function(str) { return queryBase64TTF(str); },
    replaceFont: function(text, f1, f2) { return replaceFont(text, f1, f2); },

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
    toURL: function(url, baseUrl) { return toURL(url, baseUrl); },
    uuid: function() { return uuid(); },
    randomUUID: function() { return randomUUID(); },
    androidId: function() { return androidId(); },
    getWebViewUA: function() { return getWebViewUA(); },
    getVerificationCode: function(url, body, headers) { return getVerificationCode(url, body, headers); },
    importScript: function(url) { return importScript(url); },
    reGetBook: function() { return javaReGetBook(); },
    refreshTocUrl: function() { return javaRefreshTocUrl(); },
    refreshExplore: function() { return javaRefreshExplore(); }
  };
''';
