part of 'analyze_rule_tool.dart';

/// HTML 实体解码组（从 `analyze_rule_tool.dart` 拆出）
///
/// `AnalyzeRule` 是普通类：没有生成基类，mixin 的 `on` 约束用不上，
/// 这里用 **extension**——方法体一字不改，`this` 与私有成员照常可用
///（Dart 的私有是 library 级，part 文件同属一个 library）。
/// `static` 成员 extension 不支持，改为同 library 的顶层私有声明。

/// HTML4 命名实体映射表（对应 org.apache.commons.text.StringEscapeUtils.unescapeHtml4 支持的实体集）
const Map<String, int> _htmlEntityMap = {
  // ISO 8859-1 symbols
  'nbsp': 0x00A0,
  'iexcl': 0x00A1,
  'cent': 0x00A2,
  'pound': 0x00A3,
  'curren': 0x00A4,
  'yen': 0x00A5,
  'brvbar': 0x00A6,
  'sect': 0x00A7,
  'uml': 0x00A8,
  'copy': 0x00A9,
  'ordf': 0x00AA,
  'laquo': 0x00AB,
  'not': 0x00AC,
  'shy': 0x00AD,
  'reg': 0x00AE,
  'macr': 0x00AF,
  'deg': 0x00B0,
  'plusmn': 0x00B1,
  'sup2': 0x00B2,
  'sup3': 0x00B3,
  'acute': 0x00B4,
  'micro': 0x00B5,
  'para': 0x00B6,
  'middot': 0x00B7,
  'cedil': 0x00B8,
  'sup1': 0x00B9,
  'ordm': 0x00BA,
  'raquo': 0x00BB,
  'frac14': 0x00BC,
  'frac12': 0x00BD,
  'frac34': 0x00BE,
  'iquest': 0x00BF,
  // ISO 8859-1 characters
  'Agrave': 0x00C0,
  'Aacute': 0x00C1,
  'Acirc': 0x00C2,
  'Atilde': 0x00C3,
  'Auml': 0x00C4,
  'Aring': 0x00C5,
  'AElig': 0x00C6,
  'Ccedil': 0x00C7,
  'Egrave': 0x00C8,
  'Eacute': 0x00C9,
  'Ecirc': 0x00CA,
  'Euml': 0x00CB,
  'Igrave': 0x00CC,
  'Iacute': 0x00CD,
  'Icirc': 0x00CE,
  'Iuml': 0x00CF,
  'ETH': 0x00D0,
  'Ntilde': 0x00D1,
  'Ograve': 0x00D2,
  'Oacute': 0x00D3,
  'Ocirc': 0x00D4,
  'Otilde': 0x00D5,
  'Ouml': 0x00D6,
  'times': 0x00D7,
  'Oslash': 0x00D8,
  'Ugrave': 0x00D9,
  'Uacute': 0x00DA,
  'Ucirc': 0x00DB,
  'Uuml': 0x00DC,
  'Yacute': 0x00DD,
  'THORN': 0x00DE,
  'szlig': 0x00DF,
  'agrave': 0x00E0,
  'aacute': 0x00E1,
  'acirc': 0x00E2,
  'atilde': 0x00E3,
  'auml': 0x00E4,
  'aring': 0x00E5,
  'aelig': 0x00E6,
  'ccedil': 0x00E7,
  'egrave': 0x00E8,
  'eacute': 0x00E9,
  'ecirc': 0x00EA,
  'euml': 0x00EB,
  'igrave': 0x00EC,
  'iacute': 0x00ED,
  'icirc': 0x00EE,
  'iuml': 0x00EF,
  'eth': 0x00F0,
  'ntilde': 0x00F1,
  'ograve': 0x00F2,
  'oacute': 0x00F3,
  'ocirc': 0x00F4,
  'otilde': 0x00F5,
  'ouml': 0x00F6,
  'divide': 0x00F7,
  'oslash': 0x00F8,
  'ugrave': 0x00F9,
  'uacute': 0x00FA,
  'ucirc': 0x00FB,
  'uuml': 0x00FC,
  'yacute': 0x00FD,
  'thorn': 0x00FE,
  'yuml': 0x00FF,
  // Math symbols (HTML4)
  'fnof': 0x0192,
  'Alpha': 0x0391,
  'Beta': 0x0392,
  'Gamma': 0x0393,
  'Delta': 0x0394,
  'Epsilon': 0x0395,
  'Zeta': 0x0396,
  'Eta': 0x0397,
  'Theta': 0x0398,
  'Iota': 0x0399,
  'Kappa': 0x039A,
  'Lambda': 0x039B,
  'Mu': 0x039C,
  'Nu': 0x039D,
  'Xi': 0x039E,
  'Omicron': 0x039F,
  'Pi': 0x03A0,
  'Rho': 0x03A1,
  'Sigma': 0x03A3,
  'Tau': 0x03A4,
  'Upsilon': 0x03A5,
  'Phi': 0x03A6,
  'Chi': 0x03A7,
  'Psi': 0x03A8,
  'Omega': 0x03A9,
  'alpha': 0x03B1,
  'beta': 0x03B2,
  'gamma': 0x03B3,
  'delta': 0x03B4,
  'epsilon': 0x03B5,
  'zeta': 0x03B6,
  'eta': 0x03B7,
  'theta': 0x03B8,
  'iota': 0x03B9,
  'kappa': 0x03BA,
  'lambda': 0x03BB,
  'mu': 0x03BC,
  'nu': 0x03BD,
  'xi': 0x03BE,
  'omicron': 0x03BF,
  'pi': 0x03C0,
  'rho': 0x03C1,
  'sigmaf': 0x03C2,
  'sigma': 0x03C3,
  'tau': 0x03C4,
  'upsilon': 0x03C5,
  'phi': 0x03C6,
  'chi': 0x03C7,
  'psi': 0x03C8,
  'omega': 0x03C9,
  'thetasym': 0x03D1,
  'upsih': 0x03D2,
  'piv': 0x03D6,
  // General punctuation
  'bull': 0x2022,
  'hellip': 0x2026,
  'prime': 0x2032,
  'Prime': 0x2033,
  'oline': 0x203E,
  'frasl': 0x2044,
  // Letterlike symbols
  'weierp': 0x2118,
  'image': 0x2111,
  'real': 0x211C,
  'trade': 0x2122,
  'alefsym': 0x2135,
  // Arrows
  'larr': 0x2190,
  'uarr': 0x2191,
  'rarr': 0x2192,
  'darr': 0x2193,
  'harr': 0x2194,
  'crarr': 0x21B5,
  'lArr': 0x21D0,
  'uArr': 0x21D1,
  'rArr': 0x21D2,
  'dArr': 0x21D3,
  'hArr': 0x21D4,
  // Mathematical operators
  'forall': 0x2200,
  'part': 0x2202,
  'exist': 0x2203,
  'empty': 0x2205,
  'nabla': 0x2207,
  'isin': 0x2208,
  'notin': 0x2209,
  'ni': 0x220B,
  'prod': 0x220F,
  'sum': 0x2211,
  'minus': 0x2212,
  'lowast': 0x2217,
  'radic': 0x221A,
  'prop': 0x221D,
  'infin': 0x221E,
  'ang': 0x2220,
  'and': 0x2227,
  'or': 0x2228,
  'cap': 0x2229,
  'cup': 0x222A,
  'int': 0x222B,
  'there4': 0x2234,
  'sim': 0x223C,
  'cong': 0x2245,
  'asymp': 0x2248,
  'ne': 0x2260,
  'equiv': 0x2261,
  'le': 0x2264,
  'ge': 0x2265,
  'sub': 0x2282,
  'sup': 0x2283,
  'nsub': 0x2284,
  'sube': 0x2286,
  'supe': 0x2287,
  'oplus': 0x2295,
  'otimes': 0x2297,
  'perp': 0x22A5,
  'sdot': 0x22C5,
  // Miscellaneous technical
  'lceil': 0x2308,
  'rceil': 0x2309,
  'lfloor': 0x230A,
  'rfloor': 0x230B,
  'lang': 0x2329,
  'rang': 0x232A,
  // Geometric shapes
  'loz': 0x25CA,
  // Miscellaneous symbols
  'spades': 0x2660,
  'clubs': 0x2663,
  'hearts': 0x2665,
  'diams': 0x2666,
  // Latin Extended-B
  'OElig': 0x0152,
  'oelig': 0x0153,
  'Scaron': 0x0160,
  'scaron': 0x0161,
  'Yuml': 0x0178,
  // Spacing Modifier Letters
  'circ': 0x02C6,
  'tilde': 0x02DC,
  // General Punctuation
  'ensp': 0x2000,
  'emsp': 0x2001,
  'thinsp': 0x2009,
  'zwnj': 0x200C,
  'zwj': 0x200D,
  'lrm': 0x200E,
  'rlm': 0x200F,
  'ndash': 0x2013,
  'mdash': 0x2014,
  'lsquo': 0x2018,
  'rsquo': 0x2019,
  'sbquo': 0x201A,
  'ldquo': 0x201C,
  'rdquo': 0x201D,
  'bdquo': 0x201E,
  'dagger': 0x2020,
  'Dagger': 0x2021,
  'permil': 0x2030,
  'lsaquo': 0x2039,
  'rsaquo': 0x203A,
  // XML predefined entities
  'lt': 0x003C,
  'gt': 0x003E,
  'amp': 0x0026,
  'apos': 0x0027,
  'quot': 0x0022,
};

/// 解码单个HTML实体
String? _decodeEntity(String entity) {
  if (entity.length < 3 || !entity.endsWith(';')) return null;

  final content = entity.substring(1, entity.length - 1); // 去掉 & 和 ;

  // 数字实体引用 &#123; 或 &#x1A;
  if (content.startsWith('#')) {
    final numPart = content.substring(1);
    if (numPart.isEmpty) return null;
    int? codePoint;
    if (numPart.toLowerCase().startsWith('x')) {
      // 十六进制 &#x1A;
      codePoint = int.tryParse(numPart.substring(1), radix: 16);
    } else {
      // 十进制 &#123;
      codePoint = int.tryParse(numPart, radix: 10);
    }
    if (codePoint != null && codePoint > 0 && codePoint <= 0x10FFFF) {
      return String.fromCharCode(codePoint);
    }
    return null;
  }

  // 命名实体引用 - 查表
  final codePoint = _htmlEntityMap[content];
  if (codePoint != null) {
    return String.fromCharCode(codePoint);
  }
  return null;
}

/// HTML 实体解码（extension：方法体与原实现完全一致）
extension _AnalyzeRuleHtmlEntityX on AnalyzeRule {
  /// HTML实体解码（对应原项目 StringEscapeUtils.unescapeHtml4）
  ///
  /// 支持完整的 HTML4 实体集：
  /// - 数字实体引用：&#123; 和 &#x1A;
  /// - 命名实体引用：&nbsp;, &lt;, &gt;, &amp;, &quot;, &apos;, &copy; 等 200+ 个 HTML4 实体
  String _htmlUnescape(String str) {
    final result = StringBuffer();
    int i = 0;
    while (i < str.length) {
      if (str[i] == '&' && i + 1 < str.length) {
        // 尝试找到分号结束
        int semiIndex = str.indexOf(';', i + 1);
        if (semiIndex != -1 && semiIndex - i <= 12) {
          // 实体长度一般不超过12
          final entity = str.substring(i, semiIndex + 1);
          final decoded = _decodeEntity(entity);
          if (decoded != null) {
            result.write(decoded);
            i = semiIndex + 1;
            continue;
          }
        }
      }
      result.write(str[i]);
      i++;
    }
    return result.toString();
  }
}

/// result 元素桥接 + JS 绑定脚本（_bridgeElement* / _buildBindingsScript）
extension _AnalyzeRuleBridgeX on AnalyzeRule {
  /// 解析 HTML 字符串，返回文本内容（对齐 JSoup Element.text()）
  String _bridgeElementText(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 移除 script 和 style 标签内容（对齐 JSoup Element.text() 行为）
      body.querySelectorAll('script').forEach((el) => el.remove());
      body.querySelectorAll('style').forEach((el) => el.remove());
      final text = body.text.trim();
      return text;
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，返回直接文本内容（对齐 JSoup Element.ownText()）
  String _bridgeElementOwnText(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // ownText 返回元素直接文本节点（不含子元素的文本）
      // body 的直接子节点中，第一个元素是原始元素，需从该元素获取 ownText
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        final directTexts = rootElement.nodes
            .whereType<html.Text>()
            .map((n) => n.text.trim())
            .where((t) => t.isNotEmpty);
        return directTexts.join(' ');
      }
      // 没有子元素，返回 body 的直接文本
      final directTexts = body.nodes
          .whereType<html.Text>()
          .map((n) => n.text.trim())
          .where((t) => t.isNotEmpty);
      return directTexts.join(' ');
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，应用 CSS 选择器，返回匹配元素的外部 HTML 列表
  /// （对齐 JSoup Element.select() 返回 Elements 对象）
  ///
  /// JSoup 的 Element.select() 搜索元素的后代（不含元素自身），
  /// 因此从根元素的第一个子元素开始搜索，而非从 body 开始。
  List<String> _bridgeElementSelect(String htmlStr, String cssSelector) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return <String>[];
      // 从根元素（body 的第一个元素子节点）搜索后代，对齐 JSoup Element.select()
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        final elements = rootElement.querySelectorAll(cssSelector);
        return elements.map((e) => e.outerHtml).toList();
      }
      // 没有根元素（纯文本内容），返回空
      return <String>[];
    } catch (e) {
      return <String>[];
    }
  }

  /// 解析 HTML 字符串，返回第一个元素的属性值
  /// （对齐 JSoup Element.attr()）
  String _bridgeElementAttr(String htmlStr, String attrName) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 从根元素获取属性
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        return rootElement.attributes[attrName] ?? '';
      }
      return '';
    } catch (e) {
      return '';
    }
  }

  /// 解析 HTML 字符串，返回内部 HTML（对齐 JSoup Element.html()）
  String _bridgeElementHtml(String htmlStr) {
    try {
      final doc = parser.parse(htmlStr);
      final body = doc.body;
      if (body == null) return '';
      // 返回根元素的内部 HTML
      final rootElement = body.children.isNotEmpty ? body.children.first : null;
      if (rootElement != null) {
        return rootElement.innerHtml;
      }
      return body.innerHtml;
    } catch (e) {
      return '';
    }
  }

  /// 构建 bindings 脚本（对齐原项目 buildScriptBindings）
  ///
  /// [extraBindings] 由调用方追加的变量（如 AnalyzeUrl.evalJS 里的
  /// page/key/speakText）。原项目是把 AnalyzeUrl 自己的 bindings 交给
  /// Rhino 作用域；Flutter 侧没有共享作用域，只能把缺的量逐条拼进脚本。
  /// 其中 `result` 一律跳过：它由 [result] 参数专门注入，否则调用方
  /// 传进来的整张 Map 会被当作 result 写成字符串（loginCheckJs 因此失效）。
  String _buildBindingsScript(
    dynamic result, {
    Map<String, dynamic>? extraBindings,
    String? script,
  }) {
    final bindingsScript = StringBuffer();

    // 按需注入 src / result：
    //
    // 发现页 HTML 常 100KB+，注入它们意味着每次求值都要在同步桥上
    // 拷一次 142KB 字符串。实测这会破坏同一脚本内 IIFE 的完成值
    // （番茄发现页：数据全对，但 evalJSAsync 恒返回 null）。
    // 脚本里根本不提这两个变量的（绝大多数列表规则）直接跳过，
    // 只在真正引用时才注入。
    //
    // 用**词边界**而不是 `contains`：`contains('result')` 会被
    // `results` / `myresult` 这类无关标识符命中，白白注入大字符串；
    // 而 `String(result)`、`result.select(...)`、`result[0]` 都能匹配到
    // `\bresult\b`。漏注入的代价比多注入小得多，但两者都要避免。
    final needsSrc = script == null || RegExp(r'\bsrc\b').hasMatch(script);
    final needsResult =
        script == null || RegExp(r'\bresult\b').hasMatch(script);

    // 补齐引擎缺失的内置对象。
    //
    // structuredClone：QuickJS-ng 未提供（实测 typeof 为 undefined）。
    // 这里用 JSON 深拷贝近似——足以覆盖书源规则里常见的纯数据对象，
    // 不支持循环引用、Date/Map/Set 等类型（原项目 Rhino 亦无此函数，
    // 书源规则极少使用）。
    bindingsScript.writeln('''
      if (typeof structuredClone === 'undefined') {
        var structuredClone = function(v) {
          return (v === null || typeof v !== 'object')
            ? v : JSON.parse(JSON.stringify(v));
        };
      }
    ''');

    // bindings["java"] = JsExtensions 实例
    // 对齐原项目：java 变量提供所有 JsExtensions 方法
    //
    // 其中 getString 以当前 result 为内容求值一条规则，
    // 供书源里 java.getString('...') 这类写法使用。
    // java 对象绑定统一由 kJavaObjectScript 提供，
    // 各 JS 作用域（规则求值、发现页）共用同一份，避免遗漏方法。
    // 作用域私有方法（依赖当前 result 的规则求值等）随后附加到 java 上。
    bindingsScript.writeln(kJavaObjectScript);

    // 对齐原项目 ReadRssActivity.shouldOverrideUrlLoading：
    // `source.evalJS(js) { put("java", rssJsExtensions); put("url", ...) }`
    // —— RSS 作用域下 java 除 JsExtensions 方法外还有 searchBook / addBook。
    if (_source is RssSource) {
      bindingsScript.writeln('''
      java.searchBook = function(key) { return javaSearchBook(key); };
      java.addBook = function(bookUrl) { return javaAddBook(bookUrl); };
      java.getTag = function() { return javaGetTag(); };
      java.showPhoto = function(src) { return javaShowPhoto(src); };
      java.setBaseUrl = function(url) { return javaSetBaseUrl(url); };
      java.setRedirectUrl = function(url) { return javaSetRedirectUrl(url); };
      // 上游 open 有两个重载：JsExtensions.open(url) 与
      // RssJsExtensions.open(name, url, title, origin)，按参数个数分派。
      java.open = function(name, url, title, origin) {
        if (arguments.length >= 2) {
          return javaOpenRss(name, url, title, origin);
        }
        return javaOpen(name);
      };
    ''');
    }

    bindingsScript.writeln('''
      // 必须 apply 透传参数：getString(rule, mContent, isUrl) /
      // getString(rule, unescape) 等重载只转发首参会丢参数。
      java.getString = function() { return javaGetString.apply(null, arguments); };
      java.getStringList = function() { return javaGetStringList.apply(null, arguments); };
      // getElement/getElements 的桥接层只能把 Element 转成 outerHtml 文本
      //（QuickJS 拿不到 Dart 对象），这里再包成 JSoup 风格的 Element/Elements，
      // 否则规则里的 `.text()/.select()/.forEach()` 全部不可用。
      java.getElement = function() {
        var __r = javaGetElement.apply(null, arguments);
        // AnalyzeRule.getElement 的默认模式目前走 getElements（返回数组），
        // 上游 getElement 语义是单个元素，这里取第一项。
        if (Array.isArray(__r)) __r = __r.length ? __r[0] : null;
        if (__r === null || __r === undefined || __r === '') return null;
        if (typeof __r === 'string' && __r.charAt(0) === '<') return _wrapElement(__r);
        return __r;
      };
      java.getElements = function() {
        var __r = javaGetElements.apply(null, arguments);
        if (typeof __r === 'string') {
          try { __r = JSON.parse(__r); } catch (__e) { __r = []; }
        }
        if (!Array.isArray(__r)) return _wrapElements([]);
        // JSON 规则会返回 Map 数组，只有 HTML 字符串才需要包装。
        for (var __i = 0; __i < __r.length; __i++) {
          if (typeof __r[__i] !== 'string' || __r[__i].charAt(0) !== '<') {
            return __r;
          }
        }
        return _wrapElements(__r);
      };
      java.setContent = function(content, baseUrl) { return javaSetContent(content, baseUrl); };
    ''');
    // 注：曾有一份 `javaExtra` 对象但从未合并进 java（死代码），
    // 方法清单统一由 kJavaObjectScript 维护，避免两套定义漂移。

    // bindings["cookie"] = CookieStore（getCookie / getKey / setCookie / removeCookie）
    //
    // `removeCookie` 是源里常见的「搜索前清登录态」写法：
    // `{{cookie.removeCookie(source.key)}}`。
    //
    // `getKey(url, name)` 取单个 Cookie 的**值**（不含 name=），上游 JsExtensions
    // 直接暴露 CookieStore.getKey。此前只绑了 getCookie/setCookie，凡是
    // `ck.getKey(...)` 的 jsLib 都会抛 TypeError 被 catch 成空串——典型如
    // zzbook 的 zzJar()，导致「缓存 Cookie 续期」整条逻辑失效。
    bindingsScript.writeln('''
      var cookie = {
        getCookie: function(domain) { return cookieGetCookie(domain); },
        getKey: function(url, key) { return cookieGetKey(url, key); },
        setCookie: function(url, cookie) { return cookieSetCookie(url, cookie); },
        replaceCookie: function(url, cookie) { return cookieReplaceCookie(url, cookie); },
        removeCookie: function(url) { return cookieRemoveCookie(url); }
      };
    ''');

    // bindings["cache"] = CacheManager（对齐原项目 bindings["cache"] = CacheManager）
    // 通过桥接方法调用 Dart 端的 CacheManager 实现
    bindingsScript.writeln('''
      var cache = {
        get: function(key, onlyDisk) {
          var args = Array.prototype.slice.call(arguments);
          return cacheGet(args);
        },
        put: function(key, value) {
          var args = Array.prototype.slice.call(arguments);
          return cachePut(args);
        },
        getFile: function(key) {
          var args = Array.prototype.slice.call(arguments);
          return cacheGetFile(args);
        },
        putFile: function(key, value) {
          var args = Array.prototype.slice.call(arguments);
          return cachePutFile(args);
        },
        delete: function(key) {
          var args = Array.prototype.slice.call(arguments);
          return cacheDelete(args);
        }
      };
    ''');

    // bindings["baseUrl"] = baseUrl
    if (_baseUrl != null && _baseUrl!.isNotEmpty) {
      bindingsScript.writeln('var baseUrl = ${_toJsonString(_baseUrl)};');
      // java.getStrResponse() 用「当前请求 URL」重发一次。正文/目录解析
      // 不经过 AnalyzeUrl 的 _evalJsAsync，这里用 baseUrl 兜底；
      // AnalyzeUrl 路径随后由 extraBindings 用真实 url 覆盖。
      bindingsScript.writeln(
        'var __legadoUrl = ${_toJsonString(_baseUrl)};',
      );
    }

    // 局部变量注入（对应上游 buildScriptBindings 里的 localBindings）：
    // 段评规则常用 paraIndex/paraData/page 作为 JS 变量，
    // 其中 page 按上游转成数字（能转则转）。
    final paraIndexLocal = _localBindings['paraIndex'];
    if (paraIndexLocal != null) {
      bindingsScript.writeln(
        'var paraIndex = ${_toJsonString(paraIndexLocal)};',
      );
    }
    final paraDataLocal = _localBindings['paraData'];
    if (paraDataLocal != null) {
      bindingsScript.writeln('var paraData = ${_toJsonString(paraDataLocal)};');
    }
    final pageLocal = _localBindings['page'];
    if (pageLocal != null) {
      final pageInt = int.tryParse(pageLocal.trim());
      bindingsScript.writeln(
        'var page = ${pageInt != null ? pageInt.toString() : _toJsonString(pageLocal)};',
      );
    }

    // bindings["source"] = source
    //
    // 不能只注入 JSON：jsLib 里的 bhost() 等函数会调用
    // source.getVariable() / source.setVariable()，缺少方法时直接抛
    // “is not a function”。这里序列化字段并补齐与桥接同名的方法。
    if (_source != null) {
      try {
        final sourceScript = buildSourceObjectScript(_source);
        bindingsScript.writeln(sourceScript);
        if (kDebugMode && sourceScript.length > 20000) {
          debugPrint('[bindings] sourceScript=${sourceScript.length}');
        }
      } catch (_) {
        bindingsScript.writeln('var source = {};');
      }
    }

    // bindings["book"] = ruleData as? Book
    //
    // 原项目是安全类型转换（类型不符即为 null），此前这里对任意 ruleData
    // 都注入：ruleData 为 RuleData/RssArticle 时 encodeCompact 返回空串，
    // 拼出 `var book = ;` 使脚本整体语法错误。
    final book = _ruleData;
    if (book is Book) {
      var bookJson = JsonExtensions.encodeCompact(book);
      if (bookJson.isEmpty) bookJson = 'null';
      // 字段 + 方法（getVariable/putVariable 等），对齐上游
      // bindings["book"] = book —— 否则脚本里 book.getVariable() 会报
      // TypeError: not a function
      bindingsScript.writeln(buildBookObjectScript(bookJson));
    }

    // bindings["result"] = result
    //
    // 对齐原项目：原项目 bindings["result"] = result 直接将 JSoup Element/Elements Java 对象传入 JS，
    // JS 代码可调用 result.text()、result.select()、result.attr() 等方法。
    // Flutter 的 QuickJS 无法直接暴露 Dart 对象，因此：
    // - 当 result 是 html.Element 时，创建 JS 包装对象提供 JSoup Element 接口
    // - 当 result 是 List<html.Element> 时，创建 JS 包装数组提供 JSoup Elements 接口
    // - 其他类型直接序列化（对齐原项目行为）
    bindingsScript.writeln('''
      // JSoup Element 包装函数（对齐 JSoup org.jsoup.nodes.Element）
      function _wrapElement(htmlStr) {
        var _h = htmlStr;
        var obj = {
          // 注意：桥接函数按**平铺参数**取值（Dart 侧读 args[0]、args[1]）。
          // 写成 `_resultText([_h])` 会把整个数组当成第一个参数，
          // Dart 收到 [[html]] → toString() 变成 "[<div>…]"，
          // 于是 text() 返回 "[一二]"、select() 恒为空集合。
          text: function() { return _resultText(_h); },
          ownText: function() { return _resultOwnText(_h); },
          select: function(cssSelector) { return _wrapElements(_resultSelect(_h, cssSelector)); },
          attr: function(name) { return _resultAttr(_h, name); },
          html: function() { return _resultHtml(_h); },
          outerHtml: function() { return _h; },
          toString: function() { return _h; },
          valueOf: function() { return _h; }
        };
        return obj;
      }
      // JSoup Elements 包装函数（对齐 JSoup org.jsoup.select.Elements，继承 ArrayList<Element>）
      function _wrapElements(htmlStrs) {
        var arr = htmlStrs || [];
        var elements = arr.map(function(h) { return _wrapElement(h); });
        // 添加 JSoup Elements 方法
        elements.text = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; }).join('');
        };
        elements.eachText = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; });
        };
        elements.select = function(cssSelector) {
          var results = [];
          for (var i = 0; i < this.length; i++) {
            var subs = this[i].select(cssSelector);
            for (var j = 0; j < subs.length; j++) {
              results.push(subs[j]);
            }
          }
          return _wrapElementsFromWrappers(results);
        };
        elements.attr = function(name) {
          if (this.length === 0) return '';
          return this[0].attr(name);
        };
        elements.html = function() {
          return this.map(function(e) { return e.html(); }).join('');
        };
        elements.outerHtml = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.first = function() {
          return this.length > 0 ? this[0] : null;
        };
        elements.size = function() {
          return this.length;
        };
        elements.isEmpty = function() {
          return this.length === 0;
        };
        elements.toString = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.valueOf = function() {
          return this.toString();
        };
        return elements;
      }
      // 从已包装的 Element 数组创建 Elements（内部使用）
      function _wrapElementsFromWrappers(wrappers) {
        var elements = wrappers || [];
        elements.text = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; }).join('');
        };
        elements.eachText = function() {
          return this.map(function(e) { return e.text(); }).filter(function(t) { return t.length > 0; });
        };
        elements.select = function(cssSelector) {
          var results = [];
          for (var i = 0; i < this.length; i++) {
            var subs = this[i].select(cssSelector);
            for (var j = 0; j < subs.length; j++) {
              results.push(subs[j]);
            }
          }
          return _wrapElementsFromWrappers(results);
        };
        elements.attr = function(name) {
          if (this.length === 0) return '';
          return this[0].attr(name);
        };
        elements.html = function() {
          return this.map(function(e) { return e.html(); }).join('');
        };
        elements.outerHtml = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.first = function() {
          return this.length > 0 ? this[0] : null;
        };
        elements.size = function() {
          return this.length;
        };
        elements.isEmpty = function() {
          return this.length === 0;
        };
        elements.toString = function() {
          return this.map(function(e) { return e.outerHtml(); }).join('');
        };
        elements.valueOf = function() {
          return this.toString();
        };
        return elements;
      }
    ''');

    if (needsResult && result is html.Element) {
      // 单个 html.Element：创建 JSoup Element 包装
      final htmlStr = jsonEncode(result.outerHtml);
      bindingsScript.writeln('var result = _wrapElement($htmlStr);');
    } else if (needsResult &&
        result is List &&
        result.isNotEmpty &&
        result.every((e) => e is html.Element)) {
      // List<html.Element>：创建 JSoup Elements 包装
      final htmlStrs = jsonEncode(
        result.map((e) => (e as html.Element).outerHtml).toList(),
      );
      bindingsScript.writeln('var result = _wrapElements($htmlStrs);');
    } else if (needsResult && result is StrResponse) {
      // 注入为对象而非字符串。
      //
      // 原项目（Rhino）把响应对象直接放入 bindings，书源规则普遍通过
      // `result.body` 访问响应体（尤其 loginCheckJs，如「77读书」源）。
      // 而通用的 _toJsonString 分支会把对象转成其 toString() 字符串，
      // 导致 `result.body` 取到 undefined，规则失效。
      bindingsScript.writeln(
        'var result = ${jsonEncode(result.toJsonBindings())};',
      );
      // 上游 StrResponse 暴露 callTime() 方法（不是字段），规则里常见
      // `result.callTime() > 1000` 的测速分支；这里补一个同名函数。
      bindingsScript.writeln(
        'result.callTime = function() { return ${result.callTime}; };',
      );
    } else if (needsResult && result is String && result.length > 8192) {
      // 超大文本（发现页 HTML 常 100KB+）不在脚本里写字面量：
      // 无论单字面量还是分块 `+` 拼接，都会让整个脚本膨胀到数百 KB，
      // QuickJS 在这种规模的脚本里会静默丢掉 IIFE 的完成值
      //（evalJSAsync 返回 null 但 isError 为 false）。
      // 改为运行时经桥接取一次，脚本本身保持很小。
      if (kDebugMode) {
        debugPrint('[bindings] result 走桥接 len=${result.length}');
      }
      bindingsScript.writeln('var result = __legadoContent();');
    } else if (needsResult) {
      if (kDebugMode && result is String && result.length > 1024) {
        debugPrint('[bindings] result 走字面量 len=${result.length}');
      }
      bindingsScript.writeln('var result = ${_toJsonString(result)};');
    }

    // 响应对象结果的 JS 侧规范化。
    //
    // QuickJS 把对象结果转成 `{body: xxx, code: 401}` 这种**非 JSON** 文本
    // （键不带引号、嵌套对象也是这种格式），Dart 侧无法还原成响应对象，
    // 于是 loginCheckJs 里 `return result` 永远拿不回新响应。
    // 这里在 JS 内先 JSON.stringify，Dart 侧再解析成 StrResponse，
    // 对齐原项目 Rhino「返回同一个 StrResponse 对象」的语义。
    bindingsScript.writeln('''
      function __legadoNormalizeScriptResult(r) {
        if (r === null || typeof r !== 'object' || Array.isArray(r)) {
          return r;
        }
        if (typeof r.body === 'undefined' || typeof r.code === 'undefined') {
          return r;
        }
        var __callTime = (typeof r.callTime === 'function') ? r.callTime() : r.callTime;
        try {
          return JSON.stringify({
            body: r.body,
            url: r.url,
            code: r.code,
            message: r.message,
            headers: r.headers,
            callTime: __callTime
          });
        } catch (e) {
          return r;
        }
      }
    ''');

    // 同步脚本结果的 JS 侧规范化。
    //
    // 上游 Rhino 的 evalJS 返回 `Any?`：脚本返回 Elements/Element 时，
    // 调用方按对象用（getStringList 取多个、getString 取文本）。
    // QuickJS 的 evaluate 只给字符串：
    // - Elements（数组）会变成 `a,b,c`（逗号拼接，getStringList 只剩 1 项）
    // - Element（对象）会变成 `[object Object]`
    // 这里统一转成「单个 outerHtml 字符串」或「带标记的 JSON 数组」，
    // Dart 侧按标记还原成 List，从而让 `@js: result.select('a')` 这类
    // 规则能正确返回多值。
    bindingsScript.writeln('''
      var __legadoJsonResultMarker = '$_jsJsonResultMarker';
      function __legadoNormalizeSyncResult(r) {
        function __conv(x) {
          if (x !== null && typeof x === 'object' &&
              typeof x.outerHtml === 'function') {
            return x.outerHtml();
          }
          return x;
        }
        if (r === null || r === undefined) return r;
        if (Array.isArray(r)) {
          var out = [];
          for (var i = 0; i < r.length; i++) { out.push(__conv(r[i])); }
          try {
            return __legadoJsonResultMarker + JSON.stringify(out);
          } catch (e) {
            return __conv(r);
          }
        }
        return __conv(r);
      }
    ''');

    // 对齐原项目 ReadRssActivity.shouldOverrideUrlLoading 的
    // `put("url", url.toString())`：RSS 跳转拦截规则的 JS 用 url 取当前地址。
    if (_source is RssSource && result is String) {
      bindingsScript.writeln('var url = ${_toJsonString(result)};');
    }

    // bindings["chapter"] = chapter
    if (_chapter != null) {
      try {
        final chapterJson = JsonExtensions.encodeCompact(_chapter);
        bindingsScript.writeln('var chapter = $chapterJson;');
      } catch (e) {
        bindingsScript.writeln('var chapter = {};');
      }
    }

    // bindings["title"] = chapter?.title
    if (_chapter != null && _chapter!.title.isNotEmpty) {
      bindingsScript.writeln('var title = ${_toJsonString(_chapter!.title)};');
    }

    // bindings["src"] = content
    //
    // 发现页 HTML 常 100KB+，直接写成字面量会让整段脚本膨胀到 190KB，
    // QuickJS 在这种规模下会静默丢掉 IIFE 的完成值（番茄发现页恒为 null）。
    // 大文本改为运行时经桥接取，脚本自身保持很小。
    if (_content != null && needsSrc) {
      final src = _content.toString();
      if (src.length > 8192) {
        if (kDebugMode) {
          debugPrint('[bindings] src 走桥接 len=${src.length}');
        }
        bindingsScript.writeln('var src = __legadoSrc();');
      } else {
        bindingsScript.writeln('var src = ${_toJsonString(src)};');
      }
    }

    // bindings["nextChapterUrl"] = nextChapterUrl
    if (_nextChapterUrl != null && _nextChapterUrl!.isNotEmpty) {
      bindingsScript.writeln(
        'var nextChapterUrl = ${_toJsonString(_nextChapterUrl)};',
      );
    }

    // bindings["rssArticle"] = ruleData as? RssArticle
    //
    // 原项目此处为安全类型转换。解析**订阅源列表**时 ruleData 是 RuleData，
    // 不是 RssArticle，encodeCompact 会返回空串，此前拼出
    // `var rssArticle = ;` 使整个包装脚本语法错误 → evalJS 返回 null。
    // 于是任何规则里含 <js>/@js: 的订阅源，列表都恒为空且无任何报错。
    // 只有解析单篇文章（ruleData 为 RssArticle）时才需要注入。
    final rssArticle = _ruleData;
    if (rssArticle is RssArticle) {
      var articleJson = JsonExtensions.encodeCompact(rssArticle);
      if (articleJson.isEmpty) articleJson = 'null';
      bindingsScript.writeln('var rssArticle = $articleJson;');
    }

    // 调用方追加的 bindings（对应原项目 AnalyzeUrl.evalJS 里的
    // page/key/speakText/speakSpeed/baseUrl 等）
    if (extraBindings != null && extraBindings.isNotEmpty) {
      for (final entry in extraBindings.entries) {
        // result 由上面的专用分支注入（StrResponse/Element 等需要特殊包装），
        // 这里跳过，避免被字符串化后覆盖掉。
        if (entry.key == 'result') continue;
        final value = entry.value;
        if (value == null) continue;
        bindingsScript.writeln('var ${entry.key} = ${_toJsLiteral(value)};');
      }
    }

    if (kDebugMode) {
      final total = bindingsScript.length;
      if (total > 60000) {
        debugPrint(
          '[bindings] total=$total '
          'java=${kJavaObjectScript.length} '
          'resultType=${result.runtimeType} '
          'extra=${extraBindings?.keys.toList() ?? const []}',
        );
      }
    }
    return bindingsScript.toString();
  }

  /// 把 Dart 值转成 JS 字面量
  ///
  /// 容器按 JSON 序列化（Map/List 才能被 JS 直接当对象用），
  /// 其余不可序列化的对象退回 [_toJsonString] 的字符串形式。
  String _toJsLiteral(dynamic value) {
    if (value is String) return jsonEncode(value);
    if (value is num || value is bool) return value.toString();
    final encoded = JsonExtensions.encodeCompact(value);
    if (encoded.isNotEmpty) return encoded;
    return _toJsonString(value);
  }
}

/// 读取源的 jsLib
///
/// `_source` 是 dynamic：可能是 BookSource/RssSource 实体，也可能是
/// JS 单文件源的 Map 形式。直接 `_source?.jsLib` 对 Map 会抛
/// NoSuchMethodError，故统一在此做兼容。
String? _sourceJsLibOf(dynamic source) {
  if (source == null) return null;
  if (source is Map) return source['jsLib']?.toString();
  try {
    return (source as dynamic).jsLib?.toString();
  } catch (_) {
    return null;
  }
}

/// 异步脚本执行失败时回传的标记前缀
///
/// JS 侧 catch 到异常时用它把错误信息带回 Dart，由 Dart 记到调试面板，
/// 调用方仍按原语义拿到 null（上游 Rhino 是直接抛异常）。
const String _asyncJsErrorMarker = '__LEGADO_ASYNC_JS_ERROR__';

/// 同步脚本返回数组时的标记前缀
///
/// JS 侧把 Elements / 数组 JSON 化后加上该前缀；Dart 侧据此还原成 List，
/// 对齐上游 Rhino「evalJS 返回 Any」的语义（否则只剩逗号拼接的字符串）。
const String _jsJsonResultMarker = '__LEGADO_JSON__';

/// 解析同步 JS 的字符串结果
///
/// 带 [_jsJsonResultMarker] 前缀时还原成 Dart List（对齐上游 Rhino
/// 「evalJS 返回 Any，可为 Elements/数组」）；其余原样返回。
dynamic _decodeJsStringResult(String text) {
  // debug 诊断标记：脚本求值结果为 null/undefined 时由
  // _wrapScriptForSyncResult 编码进来，形如 `__LEGADO_NULL__:fn:undefined`
  const nullMarker = '__LEGADO_NULL__:';
  if (text.startsWith(nullMarker)) {
    if (kDebugMode) {
      debugPrint(
        '[js result] 脚本返回空 —— path/type=${text.substring(nullMarker.length)}',
      );
    }
    return null;
  }
  if (!text.startsWith(_jsJsonResultMarker)) return text;
  final payload = text.substring(_jsJsonResultMarker.length);
  try {
    final decoded = jsonDecode(payload);
    if (decoded is List) return decoded;
  } catch (_) {
    // 解码失败退回字符串
  }
  return payload;
}

/// 去掉脚本末尾的分号
///
/// 把脚本包成 `return (脚本)` 时要先处理结尾的 `;`：
/// `return (foo();)` 是语法错误，`return (foo())` 才对。
String _stripTrailingSemicolons(String script) {
  var body = script.trimRight();
  while (body.endsWith(';')) {
    body = body.substring(0, body.length - 1).trimRight();
  }
  return body;
}

/// 为异步脚本的最后一条表达式补 `return`
///
/// Rhino 的 `eval` 返回脚本的**完成值**，所以 `@js:` 规则常写成：
///
/// ```js
/// let list = ...;
/// list.map(x => JSON.stringify(x))
/// ```
///
/// 异步路径必须把脚本包进 `async function` 才能 `await java.ajax(...)`，
/// 而函数体的完成值恒为 `undefined`，最后一条表达式不会自动返回。
/// 结果就是所有「含 java.ajax + 末尾表达式」的列表规则都拿到 null。
///
/// 这里扫描顶层语句，若最后一条是表达式（不是 let/const/if/for 等声明或
/// 控制语句），在它前面补 `return`。扫描会跳过字符串、模板字符串、注释和
/// 正则字面量，避免把其中的 `;` / `{}` 当成语句边界。
String _withImplicitAsyncReturn(String body) {
  if (body.trim().isEmpty) return body;

  var lastStart = 0;
  var braceDepth = 0;
  var parenDepth = 0;
  var bracketDepth = 0;
  final braceIsObject = <bool>[];
  var i = 0;

  while (i < body.length) {
    final c = body.codeUnitAt(i);

    // 注释 / 正则
    if (c == 0x2F /* / */ && i + 1 < body.length) {
      final next = body.codeUnitAt(i + 1);
      if (next == 0x2F) {
        final nl = body.indexOf('\n', i + 2);
        if (nl < 0) break;
        i = nl + 1;
        continue;
      }
      if (next == 0x2A) {
        final end = body.indexOf('*/', i + 2);
        if (end < 0) break;
        i = end + 2;
        continue;
      }
      if (_isRegexLiteralStart(body, i)) {
        i = _skipRegexLiteral(body, i);
        continue;
      }
    }

    // 字符串 / 模板字符串
    if (c == 0x27 || c == 0x22) {
      i = _skipQuotedString(body, i);
      continue;
    }
    if (c == 0x60 /* ` */ ) {
      i = _skipTemplateString(body, i);
      continue;
    }

    if (c == 0x7B /* { */ ) {
      braceIsObject.add(_looksLikeObjectLiteral(body, i));
      braceDepth++;
      i++;
      continue;
    }
    if (c == 0x7D /* } */ ) {
      braceDepth--;
      final wasObject = braceIsObject.isNotEmpty
          ? braceIsObject.removeLast()
          : false;
      if (!wasObject &&
          braceDepth == 0 &&
          parenDepth == 0 &&
          bracketDepth == 0) {
        final nextWord = _nextWord(body, i + 1);
        if (nextWord == null || !_isContinuationWord(nextWord)) {
          lastStart = i + 1;
        }
      }
      i++;
      continue;
    }
    if (c == 0x28 /* ( */ ) {
      parenDepth++;
      i++;
      continue;
    }
    if (c == 0x29 /* ) */ ) {
      parenDepth--;
      i++;
      continue;
    }
    if (c == 0x5B /* [ */ ) {
      bracketDepth++;
      i++;
      continue;
    }
    if (c == 0x5D /* ] */ ) {
      bracketDepth--;
      i++;
      continue;
    }
    if (c == 0x3B /* ; */ &&
        braceDepth == 0 &&
        parenDepth == 0 &&
        bracketDepth == 0) {
      lastStart = i + 1;
      i++;
      continue;
    }
    i++;
  }

  final start = _skipWhitespaceAndComments(body, lastStart);
  if (start >= body.length) return body;

  final rest = body.substring(start);
  if (_isNonExpressionStatement(rest)) return body;

  return '${body.substring(0, start)}return $rest';
}

bool _isIdentifierChar(int c) =>
    (c >= 0x30 && c <= 0x39) ||
    (c >= 0x41 && c <= 0x5A) ||
    (c >= 0x61 && c <= 0x7A) ||
    c == 0x5F ||
    c == 0x24;

int _skipQuotedString(String s, int i) {
  final quote = s.codeUnitAt(i);
  i++;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x5C /* \ */ ) {
      i += 2;
      continue;
    }
    if (c == quote) return i + 1;
    i++;
  }
  return s.length;
}

int _skipTemplateString(String s, int i) {
  i++; // skip `
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x5C) {
      i += 2;
      continue;
    }
    if (c == 0x60) return i + 1;
    if (c == 0x24 && i + 1 < s.length && s.codeUnitAt(i + 1) == 0x7B) {
      i = _skipBalancedBraces(s, i + 2);
      continue;
    }
    i++;
  }
  return s.length;
}

int _skipBalancedBraces(String s, int i) {
  var depth = 1;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x27 || c == 0x22) {
      i = _skipQuotedString(s, i);
      continue;
    }
    if (c == 0x60) {
      i = _skipTemplateString(s, i);
      continue;
    }
    if (c == 0x2F && i + 1 < s.length) {
      final next = s.codeUnitAt(i + 1);
      if (next == 0x2F) {
        final nl = s.indexOf('\n', i + 2);
        if (nl < 0) return s.length;
        i = nl + 1;
        continue;
      }
      if (next == 0x2A) {
        final end = s.indexOf('*/', i + 2);
        if (end < 0) return s.length;
        i = end + 2;
        continue;
      }
    }
    if (c == 0x7B) depth++;
    if (c == 0x7D) {
      depth--;
      if (depth == 0) return i + 1;
    }
    i++;
  }
  return s.length;
}

bool _isRegexLiteralStart(String s, int i) {
  var j = i - 1;
  while (j >= 0) {
    final c = s.codeUnitAt(j);
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
      j--;
      continue;
    }
    break;
  }
  if (j < 0) return true;

  final p = s.codeUnitAt(j);
  if (_isIdentifierChar(p)) {
    // 关键字后面的 / 是正则；普通标识符/数字后面是除法。
    var k = j;
    while (k >= 0 && _isIdentifierChar(s.codeUnitAt(k))) {
      k--;
    }
    final word = s.substring(k + 1, j + 1);
    const regexKeywords = {
      'return',
      'typeof',
      'case',
      'delete',
      'void',
      'instanceof',
      'in',
      'of',
      'new',
      'do',
      'else',
      'yield',
      'await',
      'throw',
    };
    return regexKeywords.contains(word);
  }

  // ) ] } 后面是除法；其余运算符/分隔符后面是正则。
  return p != 0x29 && p != 0x5D && p != 0x7D;
}

int _skipRegexLiteral(String s, int i) {
  i++; // skip /
  var inClass = false;
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x5C) {
      i += 2;
      continue;
    }
    if (c == 0x0A || c == 0x0D) break;
    if (c == 0x5B) {
      inClass = true;
    } else if (c == 0x5D) {
      inClass = false;
    } else if (c == 0x2F && !inClass) {
      i++;
      break;
    }
    i++;
  }
  while (i < s.length && _isIdentifierChar(s.codeUnitAt(i))) {
    i++;
  }
  return i;
}

/// 从 [i] 开始跳过空白与注释，返回第一个有效字符下标
int _skipWhitespaceAndComments(String s, int i) {
  while (i < s.length) {
    final c = s.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
      i++;
      continue;
    }
    if (c == 0x2F && i + 1 < s.length) {
      final next = s.codeUnitAt(i + 1);
      if (next == 0x2F) {
        final nl = s.indexOf('\n', i + 2);
        if (nl < 0) return s.length;
        i = nl + 1;
        continue;
      }
      if (next == 0x2A) {
        final end = s.indexOf('*/', i + 2);
        if (end < 0) return s.length;
        i = end + 2;
        continue;
      }
    }
    break;
  }
  return i;
}

/// 读取 [i] 之后的下一个单词（标识符/关键字），没有则返回 null
String? _nextWord(String s, int i) {
  i = _skipWhitespaceAndComments(s, i);
  if (i >= s.length || !_isIdentifierChar(s.codeUnitAt(i))) return null;
  final start = i;
  while (i < s.length && _isIdentifierChar(s.codeUnitAt(i))) {
    i++;
  }
  return s.substring(start, i);
}

bool _isContinuationWord(String word) =>
    word == 'else' || word == 'catch' || word == 'finally' || word == 'while';

/// `{` 是对象字面量还是语句块
bool _looksLikeObjectLiteral(String s, int braceIndex) {
  var i = braceIndex - 1;
  while (i >= 0) {
    final c = s.codeUnitAt(i);
    if (c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D) {
      i--;
      continue;
    }
    break;
  }
  if (i < 0) return false;

  final p = s.codeUnitAt(i);
  if (_isIdentifierChar(p)) {
    var k = i;
    while (k >= 0 && _isIdentifierChar(s.codeUnitAt(k))) {
      k--;
    }
    final word = s.substring(k + 1, i + 1);
    const objectKeywords = {
      'return',
      'yield',
      'await',
      'case',
      'typeof',
      'in',
      'of',
      'new',
      'delete',
      'void',
      'instanceof',
    };
    return objectKeywords.contains(word);
  }

  // 赋值/参数/数组/三元/箭头等位置后面的 { 视为对象字面量。
  return p == 0x3D || // =
      p == 0x28 || // (
      p == 0x5B || // [
      p == 0x2C || // ,
      p == 0x3A || // :
      p == 0x3F || // ?
      p == 0x7C || // |
      p == 0x26 || // &
      p == 0x2B || // +
      p == 0x2D || // -
      p == 0x2A || // *
      p == 0x2F || // /
      p == 0x25 || // %
      p == 0x5E || // ^
      p == 0x7E || // ~
      p == 0x21 || // !
      p == 0x3C || // <
      p == 0x3E; // >
}

/// 最后一条语句是否不是表达式（声明/控制语句/标签）
bool _isNonExpressionStatement(String rest) {
  if (rest.startsWith('{') ||
      rest.startsWith('}') ||
      rest.startsWith(')') ||
      rest.startsWith(']') ||
      rest.startsWith(';') ||
      rest.startsWith('=')) {
    return true;
  }

  final keyword = RegExp(
    r'^(?:let|const|var|function|class|if|for|while|do|switch|try|throw|'
    r'import|export|return|break|continue|debugger|with|yield|async\s+function)\b',
  ).firstMatch(rest);
  if (keyword != null) return true;

  // 标签语句 `label: ...`
  if (RegExp(r'^[A-Za-z_$][\w$]*\s*:').hasMatch(rest)) return true;

  return false;
}

/// JS 引擎与求值（_evalJS / evalJSAsync / _ensureJsEngine / 异步缓存触发）
extension _AnalyzeRuleJsEngineX on AnalyzeRule {
  /// 执行JavaScript（同步 - 与原项目Rhino完全对齐）
  ///
  /// [script] JavaScript脚本
  /// [result] 传入的结果对象
  ///
  /// 返回: 脚本执行结果
  ///
  /// 对齐原项目 AnalyzeRule.evalJS 的 bindings：
  /// java, cookie, cache, source, book, result, baseUrl,
  /// chapter, title, src, nextChapterUrl, rssArticle
  dynamic _evalJS(
    String script,
    dynamic result, {
    Map<String, dynamic>? extraBindings,
    bool normalizeResponseResult = false,
  }) {
    try {
      // 懒初始化：首次使用时创建引擎并注册JsExtensions
      _ensureJsEngine();

      // 共享作用域正被别人的异步求值占用（bindings 处于中间态）：
      // 同步求值无法等待锁，切回私有引擎以保证结果正确。
      final scopeKey = _jsScopeKeyCache;
      if (scopeKey != null && SharedJsScope.isRuleScopeBusy(scopeKey)) {
        _usePrivateRuntime(scopeKey);
      }
      _ensureBridgeBound();

      // 注入所有 bindings 变量（对齐原项目 buildScriptBindings）
      _lastJsResult = result; // 供 java.getString 按当前结果求值
      final bindingsScript = _buildBindingsScript(
        result,
        extraBindings: extraBindings,
        script: script,
      );

      // 检测脚本是否包含异步操作（ajax/webView等）
      final needsAsync = _containsAsyncCall(script);

      if (needsAsync) {
        // 包含异步操作的脚本：
        // 由于 _evalJS 是同步方法，无法真正 await 异步结果，
        // 这里将脚本包装为 async IIFE 执行，但同步返回值会是 Promise 对象。
        // 调用方如需获取异步结果，应使用 evalJSAsync() 方法。
        final preprocessed = _preprocessJsForAsync(script);
        final wrappedScript = '$bindingsScript$preprocessed';

        // 将脚本包装在 async IIFE 中以支持 await 语法
        final asyncWrappedScript = '(async function() { $wrappedScript })();';

        // 执行异步脚本（evaluate 会立即返回，结果为 Promise）
        _jsRuntime!.evaluate(asyncWrappedScript);

        // 同步上下文下无法等待 Promise 完成
        // 返回 null，调用方应使用 evalJSAsync() 获取异步结果
        return null;
      }

      // 同步脚本：直接执行
      final wrappedScript = normalizeResponseResult
          ? _wrapScriptForResponseResult(bindingsScript, script)
          : _wrapScriptForSyncResult(bindingsScript, script);
      final jsResult = _jsRuntime!.evaluate(wrappedScript);

      // 获取返回值
      // flutter_js 的 evaluate 不会抛出异常，而是通过 isError 标记错误
      // 对齐原项目：JS 执行错误时返回 null
      if (jsResult.isError) {
        _logJsError(jsResult);
        // 诊断详情：受设置项 jsErrorDetail 控制（默认关闭）
        if (AppConfig.instance.jsErrorDetail) {
          _logJsErrorDetail(jsResult, script: script);
        }
        return null;
      }
      // 对齐原项目 Rhino 行为：JS 返回 null/undefined 时应返回 Dart null
      // flutter_js 的 stringResult 对 null/undefined 返回字面字符串 "null"，
      // 需通过 rawResult 判断真实 null，避免搜索解析出现 "null" 字面条目
      if (jsResult.rawResult == null) {
        return null;
      }
      // 数组结果（Elements / JS 数组）：还原成 Dart List，
      // 让 getStringList 等多值规则拿到逐项结果（对齐上游 Rhino）。
      return _decodeJsStringResult(jsResult.stringResult);
    } catch (e) {
      return null;
    }
  }

  /// 包装脚本：求值后规范化结果（Element → outerHtml、数组 → 带标记 JSON）
  String _wrapScriptForSyncResult(String bindingsScript, String script) {
    // debug 下把「走了哪个求值分支 + 原始结果类型」编码进返回值。
    // 求值成功时这段不生效，不影响正常规则；一旦结果为 null/undefined，
    // 能直接看出是 new Function 还是 fallback eval 返回了空。
    const diagnostic = kDebugMode
        ? '''
  if (__legadoNorm === null || __legadoNorm === undefined) {
    return '__LEGADO_NULL__:' + __legadoPath + ':' + (typeof __legadoSyncResult);
  }
'''
        : '';

    // 与异步分支保持同一套处理：先去尾部分号，再给最后一条表达式补 return。
    //
    // 同步分支原本只做 `new Function('return (' + src + ')')()`，这对
    // 「多语句」脚本是**语法错误**（`return (A; B)` 不合法），于是退化到
    // (0, eval)，而 eval 对含同步 HTTP 调用的脚本拿不到完成值——这就是
    // 番茄发现页数据全对（PICK=16）却恒返回 null 的直接原因。
    final syncBody = _withImplicitAsyncReturn(_stripTrailingSemicolons(script));

    return '''
$bindingsScript
(function() {
  var __legadoSrc = ${jsonEncode(script)};
  var __legadoSyncBody = ${jsonEncode(syncBody)};
  var __legadoSyncResult;
  var __legadoPath = 'fn';
  try {
    __legadoSyncResult = new Function('return (' + __legadoSrc + '\\n)')();
  } catch (e) {
    // 多语句：走补过 return 的函数体
    __legadoPath = 'fn-body';
    try {
      __legadoSyncResult = new Function(__legadoSyncBody)();
    } catch (e2) {
      __legadoPath = 'eval';
      __legadoSyncResult = (0, eval)(__legadoSrc);
    }
  }
  var __legadoNorm = __legadoNormalizeSyncResult(__legadoSyncResult);
$diagnostic
  // 结果同时存到全局：脚本内若发生过同步桥调用（如 java.ajax），
  // evaluate 的返回值会在传递中丢失（rawResult 为 null 但结果其实已算出），
  // Dart 侧可再求值一次把这个变量取回。
  __legadoNormResult = __legadoNorm;
  // 再经 sendMessage 送一份给 Dart。
  //
  // 为什么不能只靠 evaluate 的返回值：JS 列表规则返回 Elements 对象时
  // （`...; doc.select('a');`），规范化后的字符串明明算出来了（实测
  // 6821–7925 字符），但 evaluate 拿回来是 null——与长度、转义、桥调用
  // 次数都无关（分别测到 16000 字符 / 4401 字符含转义 / 69 次桥调用都正常）。
  // sendMessage 这条通道能稳定传 39KB（result 就是这么注入的），故用它兜底。
  try {
    sendMessage('__legadoSyncOut', JSON.stringify(__legadoNorm === undefined ? null : __legadoNorm));
  } catch (__legadoSendErr) {}
  return __legadoNorm;
})()
''';
  }

  /// 冲刷 QuickJS 微任务队列
  ///
  /// `evaluate()` 只执行同步代码；`async` 函数的续体、`Promise.then` 回调
  /// 都是微任务，必须显式调用 `JS_ExecutePendingJob` 才会推进。
  /// 每次执行可能又排入新的微任务（多级 await），故循环到队列空为止。
  void _flushJsJobs() {
    try {
      for (var i = 0; i < 64; i++) {
        if (_jsRuntime!.executePendingJob() <= 0) break;
      }
    } catch (_) {
      // 引擎不支持冲刷时忽略
    }
  }

  /// 包装脚本：求值后把响应对象规范化为 JSON 字符串
  ///
  /// 用 `(0, eval)`（间接 eval）求值，语义等价于引擎直接 eval 这段脚本：
  /// 取脚本的完成值，且 var 声明仍落在全局作用域。区别只是多了最后一步
  /// 规范化——否则 QuickJS 对对象结果只会给出非 JSON 的 toString 文本。
  String _wrapScriptForResponseResult(String bindingsScript, String script) {
    return '''
$bindingsScript
(function() {
  var __legadoScriptResult = (0, eval)(${jsonEncode(script)});
  return __legadoNormalizeScriptResult(__legadoScriptResult);
})()
''';
  }

  /// 确保JS引擎已初始化并注册了所有桥接方法
  void _ensureJsEngine() {
    if (_jsRuntime != null) return;

    final jsLib = _sourceJsLibOf(_source);
    final scopeKey = _jsScopeKey();
    final shared =
        (scopeKey != null &&
            jsLib != null &&
            !SharedJsScope.isRuleScopeBusy(scopeKey))
        ? SharedJsScope.createRuleRuntime(jsLib)
        : null;

    if (shared != null) {
      // 复用共享作用域：同一源的多个 AnalyzeRule 共享同一份全局变量
      //（对齐上游 SharedJsScope）。
      _jsRuntime = shared;
      _jsScopeKeyCache = scopeKey;
      _ensureBridgeBound();
      // 共享运行时是在 bridge 注册**之前**创建的（那时 Packages/java/source
      // 都还不存在），顶层用到它们的 jsLib 会在第一句就失败、后面所有函数
      // 定义全部丢失。这里在桥接就绪后补一次求值。
      _evalJsLibIntoRuntime();
      return;
    }

    _usePrivateRuntime(scopeKey);
    _ensureBridgeBound();
    // 与共享路径同理：jsLib 必须在桥接注册之后求值
    _evalJsLibIntoRuntime();
  }

  /// 共享作用域的 key（jsLib 为空时不共享）
  ///
  /// 上游 `source.getShareScope()` 以 `md5(jsLib)` 为缓存键；没有 jsLib 的源
  /// 共享没有收益，反而增加并发耦合，故返回 null。
  String? _jsScopeKey() {
    final jsLib = _sourceJsLibOf(_source);
    if (jsLib == null || jsLib.trim().isEmpty) return null;
    return SharedJsScope.ruleScopeKey(jsLib);
  }



  /// 创建（或切回）私有引擎
  void _usePrivateRuntime(String? scopeKey) {
    // 创建QuickJsRuntime2（同步引擎）
    // 走 JsEngineManager.createRuntime()，确保与别处一致地具备
    // XMLHttpRequest + fetch 能力。
    _jsRuntime = JsEngineManager.createRuntime();
    _jsScopeKeyCache = null;

    // 注意：jsLib 的求值不在这里做 —— 必须等 _ensureBridgeBound() 注册完
    // java / source / Packages 之后才能跑（见 _evalJsLibIntoRuntime 的说明）。
  }

  /// 把书源 jsLib 求值进当前运行时
  ///
  /// ⚠️ 必须在 `_registerJsBridge()` **之后**调用：
  /// 番茄系等书的 jsLib 顶层直接使用 `Packages.java.nio.charset.Charset`、
  /// `java.*`、`source.*`。若在桥接注册前求值，第一句就会抛错，
  /// 后面所有函数定义都不会执行（`HG_jb is not a function` 就是这么来的）。
  void _evalJsLibIntoRuntime() {
    final runtime = _jsRuntime;
    if (runtime == null) return;
    final jsLib = _sourceJsLibOf(_source);
    if (jsLib == null || jsLib.trim().isEmpty) return;

    // 共享作用域只求值一次：重复求值会重置 jsLib 的全局状态
    final scopeKey = _jsScopeKeyCache;
    if (scopeKey != null && SharedJsScope.isLibEvaluated(scopeKey)) return;

    // CryptoJS：上游装在共享作用域里（SharedJsScope.installCryptoJs），
    // 本端引擎逐实例创建，故按「是否引用」惰性注入；
    // 同步路径只能复用已加载过的源码（rootBundle 是异步的）。
    final cryptoJs = SharedJsScope.cryptoJsSourceSync;
    if (SharedJsScope.needsCryptoJs(jsLib) && cryptoJs != null) {
      try {
        runtime.evaluate(cryptoJs);
        runtime.evaluate(SharedJsScope.cryptoJsRandomPatch);
      } catch (e) {
        // CryptoJS 求值失败不阻断后续规则执行
      }
    }
    try {
      evaluateInlineJsLib(
        runtime,
        jsLib,
        resolveUrl: SharedJsScope.getCachedJsSync,
      );
    } catch (e) {
      // jsLib 本身求值失败不应阻断后续规则执行
    }
    if (scopeKey != null) SharedJsScope.markLibEvaluated(scopeKey);
  }

  /// 注册 JS 桥接（可重复调用：借用共享引擎时按当前实例重新注册）
  void _registerJsBridge() {
    // 同步注册JsExtensions
    final jsExt = _source != null
        ? _createJsExtensionsWithSource(_source)
        : _JsExtensionsWrapper();
    _jsBridge = JsBridge(_jsRuntime, jsExt: jsExt);
    _jsBridge!.registerAllSync(); // 同步注册！
    // source 方法（getVariable/setVariable/put/get 等）：jsLib 与规则脚本
    // 都会直接调用，原项目里 source 就是实体本身。
    if (_source != null) {
      registerSourceApiBindings(_jsBridge!, _source);
    }
    // book 方法（getVariable/putVariable）：上游 book 是实体本身
    registerBookApiBindings(
      _jsBridge!,
      () => _ruleData is Book ? _ruleData : null,
    );
    // 批量正文上下文（对应上游 analyzeRule.setBatchContext）
    _jsBridge!.batchContext = _batchContext;

    // 注册 java.put 和 java.get 桥接方法
    _jsBridge!.register('javaPut', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        return put(key, value);
      }
      return '';
    });

    _jsBridge!.register('javaGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        return get(key);
      }
      return '';
    });

    // java.getString(rule)：以当前 result 为内容求值一条规则。
    //
    // 书源规则里常见 `java.getString('$.update_time')` 这类写法
    //（如七猫源的书籍信息规则），缺少它时相关字段会取不到值。
    _jsBridge!.register('javaGetString', (args) {
      if (args is! List || args.isEmpty) return '';
      final rule = args[0]?.toString() ?? '';
      if (rule.isEmpty) return '';

      // 对齐上游 AnalyzeRule 的两个 @JavascriptInterface 重载：
      //   getString(rule, mContent, isUrl)
      //   getString(rule, unescape)      ← 第二参是布尔
      dynamic mContent = _lastJsResult;
      var isUrl = false;
      var unescape = true;
      if (args.length >= 2) {
        final second = args[1];
        if (second is bool) {
          unescape = second;
        } else {
          mContent = second ?? _lastJsResult;
          final third = args.length >= 3 ? args[2] : null;
          if (third is bool) isUrl = third;
        }
      }
      return getString(
        rule,
        mContent: mContent,
        isUrl: isUrl,
        unescape: unescape,
      );
    });

    // java.getStringList / java.getElement / java.getElements / java.setContent
    //（原项目 AnalyzeRule 同名方法，供规则内嵌套求值使用）
    //
    // 原项目 AnalyzeRule.evalJS 里 `bindings["java"] = this`，即 JS 里的
    // `java` 就是 AnalyzeRule 实例本身，所以 java.getElement 直接对应
    // AnalyzeRule.getElement —— 只按当前 content 求值，没有 mContent 参数
    //（原项目 getElement 的签名也只有 ruleStr 一个参数）。
    _jsBridge!.register('javaGetStringList', (args) {
      if (args is! List || args.isEmpty) return <String>[];
      final rule = args[0]?.toString() ?? '';
      if (rule.isEmpty) return <String>[];

      // 对齐上游 getStringList(rule, mContent, isUrl)
      dynamic mContent = _lastJsResult;
      var isUrl = false;
      if (args.length >= 2) {
        final second = args[1];
        if (second is bool) {
          // 只传 isUrl 的写法
          isUrl = second;
        } else {
          mContent = second ?? _lastJsResult;
          final third = args.length >= 3 ? args[2] : null;
          if (third is bool) isUrl = third;
        }
      }
      return getStringList(rule, mContent: mContent, isUrl: isUrl);
    });
    _jsBridge!.register('javaGetElement', (args) {
      if (args is List && args.isNotEmpty) {
        var element = getElement(args[0].toString());
        // 默认模式下 getElement 返回的是列表，按上游语义取第一项。
        if (element is List) {
          element = element.isEmpty ? null : element.first;
        }
        // Element 无法跨 QuickJS 传递，退化为 outerHtml 文本；
        // JS 侧 java.getElement 再包回 _wrapElement。
        return element is html.Element ? element.outerHtml : element;
      }
      return null;
    });
    _jsBridge!.register('javaGetElements', (args) {
      if (args is List && args.isNotEmpty) {
        return getElements(args[0].toString())
            .map((e) => e is html.Element ? e.outerHtml : e.toString())
            .toList();
      }
      return <dynamic>[];
    });
    _jsBridge!.register('javaSetContent', (args) {
      setContent(
        args is List && args.isNotEmpty ? args[0] : null,
        baseUrl: args is List && args.length > 1 ? args[1]?.toString() : null,
      );
      return true;
    });
    // 超大 content（发现页 HTML，常 100KB+）不在绑定脚本里写字面量，
    // 改由这里按需同步取。脚本体积保持很小，避免 QuickJS 在数百 KB 的
    // 脚本里静默丢掉 IIFE 的完成值。
    _jsBridge!.register('__legadoContent', (args) {
      final v = _lastJsResult;
      final s = v is String ? v : (v?.toString() ?? '');
      if (kDebugMode) {
        debugPrint('[__legadoContent] len=${s.length} type=${v.runtimeType}');
      }
      return s;
    });
    // bindings["src"] = content（setContent 的内容），与 result 可能不同，
    // 单独开一个桥接，避免大 HTML 写进脚本字面量。
    _jsBridge!.register('__legadoSrc', (args) {
      final v = _content;
      return v is String ? v : (v?.toString() ?? '');
    });
    // java.headerMap.put(k, v)：上游直接改 AnalyzeUrl 的可变 headerMap，
    // 本次请求随即带上。本端 JS 拿不到 Dart 对象，先记到
    // [jsHeaderOverrides]，由 AnalyzeUrl 求值结束后合并回自己的 headerMap。
    _jsBridge!.register('javaHeaderMapPut', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0]?.toString();
        if (key != null && key.isNotEmpty) {
          jsHeaderOverrides[key] = args[1]?.toString() ?? '';
        }
      }
      return true;
    });

    // 对齐原项目 RssJsExtensions（RssJsExtensions.kt）。
    // 仅 RSS 作用域会绑定这些方法。
    _jsBridge!.register('javaSearchBook', (args) {
      final key = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      RssJsActions.instance?.searchBook(key);
      return null;
    });
    _jsBridge!.register('javaAddBook', (args) {
      final bookUrl = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      if (bookUrl.isEmpty) return null;
      RssJsActions.instance?.addBook(bookUrl);
      return null;
    });
    _jsBridge!.register('javaGetTag', (args) {
      return _source?.getTag?.call() ?? '';
    });

    // 上游 JsExtensions 里带 @JavascriptInterface 的三个配置读取：
    // getReadBookConfig / getThemeMode / getThemeConfig（都返回字符串）
    _jsBridge!.register('javaGetReadBookConfig', (args) {
      return jsReadBookConfigJson();
    });
    _jsBridge!.register('javaGetThemeMode', (args) {
      return jsThemeMode();
    });
    _jsBridge!.register('javaGetThemeConfig', (args) {
      return jsThemeConfigJson();
    });

    // 打开内置视频播放器（对应上游 JsExtensions.openVideoPlayer）
    //
    // 三种重载统一到这一个通道：
    //   openVideoPlayer(url, title)            → isFloat = 默认悬浮窗配置
    //   openVideoPlayer(url, title, isFloat)
    // 书源解析出直链后直接唤起播放页（video_url_player_activity.dart），
    // 不需要书籍实体，因此本通道与「书 → 章节」那条播放链路互不干扰。
    _jsBridge!.register('javaOpenVideoPlayer', (args) {
      if (args is! List || args.isEmpty) return null;
      final url = args[0]?.toString() ?? '';
      if (url.isEmpty) return null;
      final title = args.length > 1 ? args[1]?.toString() : null;
      final isFloat = args.length > 2
          ? args[2] == true || args[2] == 'true'
          : false;

      final context = appNavigatorKey.currentContext;
      if (context == null) return null;
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => VideoUrlPlayerActivity(
              url: url,
              title: title,
              isFloat: isFloat,
            ),
          ),
        ),
      );
      return null;
    });
    // java.open(name, url, title, origin)（对应上游 RssJsExtensions.open）
    //
    // 注意名字不能叫 javaOpen：那已被 JsExtensions.open(url) 占用
    // （js_bridge.dart），两者在上游是按参数个数重载的。
    _jsBridge!.register('javaOpenRss', (args) {
      if (args is! List || args.isEmpty) return null;
      final name = args[0]?.toString() ?? '';
      if (name.isEmpty) return null;
      RssJsActions.instance?.openJava(
        name,
        url: args.length > 1 ? args[1]?.toString() : null,
        title: args.length > 2 ? args[2]?.toString() : null,
        origin: args.length > 3 ? args[3]?.toString() : null,
        currentSourceKey: _source?.getKey?.call(),
        currentSourceType: _source is RssSource ? 'rssSource' : 'bookSource',
      );
      return null;
    });
    _jsBridge!.register('javaShowPhoto', (args) {
      final src = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      if (src.isEmpty) return null;
      unawaited(
        AppNavigator.instance?.showPhoto(src, _source?.getKey?.call()) ??
            Future<void>.value(),
      );
      return null;
    });
    _jsBridge!.register('javaSetBaseUrl', (args) {
      setBaseUrl(args is List && args.isNotEmpty ? args[0]?.toString() : null);
      return null;
    });
    _jsBridge!.register('javaSetRedirectUrl', (args) {
      final url = args is List && args.isNotEmpty
          ? args[0]?.toString() ?? ''
          : '';
      if (url.isEmpty) return null;
      return setRedirectUrl(url);
    });

    // 注册 Rhino `Packages.java.*` 兼容层。
    //
    // 大量真实书源的 jsLib / 规则直接使用 Java 类
    //（MessageDigest、Base64、Cipher、Inflater、org.jsoup.Jsoup 等），
    // QuickJS 无 Java 互操作能力，缺少兼容层这些书源会整块不可用。
    JsPackages.registerTo(_jsBridge!);
    _jsRuntime!.evaluate(JsPackages.jsSource);

    // 注册 cookie 桥接方法
    _jsBridge!.register('cookieGetCookie', (args) {
      if (args is List && args.isNotEmpty) {
        final domain = args[0].toString();
        return cookieStore.getCookie(domain) ?? '';
      }
      return '';
    });

    _jsBridge!.register('cookieSetCookie', (args) {
      if (args is List && args.length >= 2) {
        final url = args[0].toString();
        final cookie = args[1].toString();
        cookieStore.setCookie(url, cookie);
        return true;
      }
      return false;
    });

    // cookie.replaceCookie(url, cookie)：合并写入（对应上游 CookieStore.replaceCookie）
    _jsBridge!.register('cookieReplaceCookie', (args) {
      if (args is List && args.length >= 2) {
        cookieStore.replaceCookie(args[0].toString(), args[1].toString());
        return true;
      }
      return false;
    });

    // cookie.getKey(url, name)：取单个 Cookie 的值（对应上游 CookieStore.getKey）
    _jsBridge!.register('cookieGetKey', (args) {
      if (args is List && args.length >= 2) {
        return cookieStore.getKey(args[0].toString(), args[1].toString());
      }
      return '';
    });

    // cookie.removeCookie（对应上游 CookieStore.removeCookie）
    _jsBridge!.register('cookieRemoveCookie', (args) {
      if (args is List && args.isNotEmpty) {
        cookieStore.removeCookie(args[0].toString());
        return true;
      }
      return false;
    });

    // 注册 cache 桥接方法（对齐原项目 bindings["cache"] = CacheManager）
    // 由于 JS 引擎无法直接调用 Dart 方法，通过桥接注册 cache.get/put/getFile/putFile/delete
    // 注意：原项目 CacheManager 方法是同步的，Flutter 中数据库操作必须异步，
    // 因此采用"同步写内存 + 异步写磁盘"策略（与 cachePutSync 一致）
    _jsBridge!.register('cacheGet', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        final onlyDisk = args.length >= 2 && args[1] == true;
        if (!onlyDisk) {
          // 同步从内存缓存获取（对应原项目 CacheManager.get 的快速路径）
          final memoryValue = cacheGetFromMemory(key);
          if (memoryValue != null) {
            return memoryValue.toString();
          }
        }
        // 内存未命中（或 onlyDisk）时返回空字符串（异步数据库读取无法在
        // 同步方法中完成）；触发异步读取到内存，下次调用可命中。
        _triggerAsyncCacheGet(key, onlyDisk: onlyDisk);
      }
      return '';
    });

    _jsBridge!.register('cachePut', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 ? (args[2] as num).toInt() : 0;
        // 同步写入内存缓存 + 异步写入磁盘（对应原项目 CacheManager.put）
        cachePutSync(key, value, saveTime: saveTime);
        return true;
      }
      return false;
    });

    _jsBridge!.register('cacheGetFile', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        // 同步从内存缓存获取
        final memoryValue = cacheGetFromMemory(key);
        if (memoryValue != null) {
          return memoryValue.toString();
        }
        // 内存未命中时返回 null（异步文件读取无法在同步方法中完成）
      }
      return null;
    });

    _jsBridge!.register('cachePutFile', (args) {
      if (args is List && args.length >= 2) {
        final key = args[0].toString();
        final value = args[1].toString();
        final saveTime = args.length >= 3 ? (args[2] as num).toInt() : 0;
        // 同步写入内存缓存 + 异步写入文件（对应原项目 CacheManager.putFile）
        cachePutSync(key, value, saveTime: saveTime);
        return true;
      }
      return false;
    });

    _jsBridge!.register('cacheDelete', (args) {
      if (args is List && args.isNotEmpty) {
        final key = args[0].toString();
        // 同步删除内存缓存 + 异步删除磁盘缓存（对应原项目 CacheManager.delete）
        cacheDeleteMemory(key);
        _triggerAsyncCacheDelete(key);
        return true;
      }
      return false;
    });

    // 注册 reGetBook 和 refreshTocUrl 桥接方法（对应原项目 java.reGetBook / java.refreshTocUrl）
    // 这两个方法只能在 preUpdateJs 中调用，涉及网络请求，使用异步注册
    _jsBridge!.registerAsync('javaReGetBook', (args) async {
      await reGetBook();
      return null;
    });

    _jsBridge!.registerAsync('javaRefreshTocUrl', (args) async {
      await refreshTocUrl();
      return null;
    });

    // 注册 result 元素桥接方法（对齐原项目 JS 中 result 为 JSoup Element/Elements 对象）
    //
    // 原项目中 bindings["result"] = result 直接将 JSoup Element/Elements Java 对象传入 JS，
    // JS 代码可调用 result.text()、result.select()、result.attr() 等方法。
    // Flutter 的 QuickJS 无法直接暴露 Dart 对象，因此通过桥接方法提供等效能力。
    _jsBridge!.register('_resultText', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementText(args[0].toString());
      }
      return '';
    });

    _jsBridge!.register('_resultOwnText', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementOwnText(args[0].toString());
      }
      return '';
    });

    _jsBridge!.register('_resultSelect', (args) {
      if (args is List && args.length >= 2) {
        final htmlStr = args[0].toString();
        final cssSelector = args[1].toString();
        return _bridgeElementSelect(htmlStr, cssSelector);
      }
      return <String>[];
    });

    _jsBridge!.register('_resultAttr', (args) {
      if (args is List && args.length >= 2) {
        final htmlStr = args[0].toString();
        final attrName = args[1].toString();
        return _bridgeElementAttr(htmlStr, attrName);
      }
      return '';
    });

    _jsBridge!.register('_resultHtml', (args) {
      if (args is List && args.isNotEmpty) {
        return _bridgeElementHtml(args[0].toString());
      }
      return '';
    });

    _bridgeBoundRuntime = _jsRuntime;
  }

  /// 保证桥接回调绑定在**当前**引擎上
  ///
  /// 共享作用域被多个 AnalyzeRule 复用时，后借用者会重新注册一次 handlers
  /// （同名覆盖），所以每次求值前都要确认当前引擎上的回调属于本实例，
  /// 否则 `java.getString` 等会算到别人身上。
  void _ensureBridgeBound() {
    if (_jsBridge == null || _bridgeBoundRuntime != _jsRuntime) {
      _registerJsBridge();
    }
  }

  /// 触发异步缓存读取（fire-and-forget，结果写入内存供下次同步读取）
  void _triggerAsyncCacheGet(String key, {bool onlyDisk = false}) {
    unawaited(
      cacheGet(key, onlyDisk: onlyDisk)
          .then((value) {
            if (value != null && value.isNotEmpty) {
              cachePutMemory(key, value);
            }
          })
          .catchError((_) {}),
    );
  }

  /// 触发异步缓存删除（fire-and-forget）
  void _triggerAsyncCacheDelete(String key) {
    unawaited(cacheDelete(key).catchError((_) {}));
  }
}

/// 异步调用检测 / 预处理（从 `analyze_rule_tool.dart` 拆出）
// ==================== 异步调用检测/预处理正则（static final 避免重复编译）====================
// 原项目 Rhino 引擎使用 runBlocking 同步调用，无需检测；
// Flutter QuickJS 引擎不支持同步阻塞，需检测并预处理为 async/await

/// java.ajax( / java.webView( （允许 java 与方法名之间有空格）

final RegExp _javaAjaxRegex = RegExp(r'java\s*\.\s*ajax\s*\(');
final RegExp _javaWebViewRegex = RegExp(r'java\s*\.\s*webView\s*\(');

/// 独立 ajaxAsync( / webViewAsync( / ajax( / webView(
final RegExp _ajaxAsyncRegex = RegExp(r'\bajaxAsync\s*\(');
final RegExp _webViewAsyncRegex = RegExp(r'\bwebViewAsync\s*\(');
final RegExp _ajaxRegex = RegExp(r'\bajax\s*\(');
final RegExp _webViewRegex = RegExp(r'\bwebView\s*\(');

/// 任意对象上的 `.ajax(`（如番茄 jsLib 里的 `jv.ajax(...)`）
///
/// 书源会把 java 作为参数传进工具函数，这类**间接调用**匹配不到
/// `java.ajax(`，但语义仍是异步的。漏判会让脚本走同步分支，而同步分支
/// 在发生同步桥调用后 evaluate 的返回值会丢失。
final RegExp _anyObjectAjaxRegex = RegExp(r'\.\s*ajax\s*\(');

/// 预处理：在 java.ajax( / java.webView( 等前添加 await（避免重复添加）
final RegExp _awaitJavaAjaxRegex = RegExp(r'(?<!await\s)java\.ajax\(');
final RegExp _awaitJavaWebViewRegex = RegExp(r'(?<!await\s)java\.webView\(');
final RegExp _awaitJavaAjaxAsyncRegex = RegExp(
  r'(?<!await\s)java\.ajaxAsync\(',
);
final RegExp _awaitJavaWebViewAsyncRegex = RegExp(
  r'(?<!await\s)java\.webViewAsync\(',
);


/// 预处理：独立 ajax( / webView( / ajaxAsync( / webViewAsync(（不在 java. 后面）
final RegExp _standaloneAjaxRegex = RegExp(r'(?<!\.)(?<!\w)ajax\s*\(');
final RegExp _standaloneWebViewRegex = RegExp(r'(?<!\.)(?<!\w)webView\s*\(');
final RegExp _standaloneAjaxAsyncRegex = RegExp(
  r'(?<!\.)(?<!\w)ajaxAsync\s*\(',
);
final RegExp _standaloneWebViewAsyncRegex = RegExp(
  r'(?<!\.)(?<!\w)webViewAsync\s*\(',
);

/// 除 ajax / webView 系列外，还有一批 `java.xxx` 在原项目是**同步**返回的，
/// 但本端只能注册成返回 Promise 的异步函数，同样需要自动补 `await`。
///
/// 依据：原项目 `JsExtensions.kt` 里 `suspend fun` 数量为 0，所有 java.* 在
/// Rhino 里同步返回（网络走 `rateLimiter.withLimitBlocking { }` 或
/// `runBlocking`），书源写 `var r = java.post(u, b, h);` 拿到的是 Response。
///
/// **刻意不含 `get`**：`java.get` 在原项目按元数重载——1 个参数是变量读取
///（`jsHelp.md:100`），2 个参数才是 HTTP GET（`jsHelp.md:124`）。
/// 变量读取在本端是同步注册的（对应 `javaGet`），给它补 await 会把大量
/// 本来同步的脚本强行拖进 async 模式。
const List<String> _awaitExtraJavaMethodNames = <String>[
  'ajaxAll',
  'ajaxAllAsync',
  'ajaxTestAll',
  'cacheFile',
  'connect',
  'connectAsync',
  'downloadFile',
  'head',
  'importScript',
  'post',
  'androidId',
  'startBrowserAwait',
  'getVerificationCode',
  'queryTTFAsync',
];

/// 在 `java.xxx(` 前添加 await（避免重复添加）
final List<RegExp> _awaitExtraJavaRegexes = _awaitExtraJavaMethodNames
    .map((n) => RegExp('(?<!await\\s)java\\.$n\\('))
    .toList(growable: false);

/// 独立 `xxx(`（不在 java. 后面、不是别的标识符的一部分）
final List<RegExp> _standaloneExtraRegexes = _awaitExtraJavaMethodNames
    .map((n) => RegExp('(?<![.\\w])$n\\s*\\('))
    .toList(growable: false);

extension _AnalyzeRuleAsyncPreprocessX on AnalyzeRule {
  /// 检测JS脚本是否包含异步调用（ajax/webView等）
  bool _containsAsyncCall(String script) {
    // 检测 java.ajax()、java.webView() 等异步调用
    // 也检测直接的 ajax()、webView() 调用
    if (script.contains(_javaAjaxRegex)) return true;
    // 书源常把 java 当参数传进工具函数再调用（番茄的 `jv.ajax(...)`）。
    // 字面量 `java.ajax(` 匹配不到它，于是被判为同步脚本；而同步分支在
    // 发生同步桥调用后 evaluate 的返回值会丢失（恒为 null）。这里按
    // 「任意对象 .ajax(」识别，让这类脚本走异步分支。
    if (_anyObjectAjaxRegex.hasMatch(script)) return true;
    if (script.contains(_javaWebViewRegex)) return true;
    if (script.contains(_ajaxAsyncRegex)) return true;
    if (script.contains(_webViewAsyncRegex)) return true;
    // 检测独立的 ajax()/webView() 调用（不在 java. 后面的）
    // 通过排除 java.ajax 模式来检测
    final ajaxMatches = _ajaxRegex.allMatches(script);
    final javaAjaxMatches = _javaAjaxRegex.allMatches(script);
    if (ajaxMatches.length > javaAjaxMatches.length) return true;
    final webViewMatches = _webViewRegex.allMatches(script);
    final javaWebViewMatches = _javaWebViewRegex.allMatches(script);
    if (webViewMatches.length > javaWebViewMatches.length) return true;

    // 其余异步注册的 java 方法（见 [_awaitExtraJavaMethodNames]）
    for (final reg in _awaitExtraJavaRegexes) {
      if (script.contains(reg)) return true;
    }
    for (final reg in _standaloneExtraRegexes) {
      if (reg.hasMatch(script)) return true;
    }
    return false;
  }

  /// 预处理JS代码，将同步ajax/webView调用转换为异步模式
  ///
  /// 原项目的Rhino引擎支持 runBlocking 同步调用，
  /// Flutter的QuickJS引擎不支持同步阻塞，因此需要：
  /// 1. 在 java.ajax() 前添加 await
  /// 2. 在 java.webView() 前添加 await
  /// 3. 将整个脚本包装在 async IIFE 中
  String _preprocessJsForAsync(String script) {
    var processed = script;

    // 替换 java.ajax(...) 为 await java.ajax(...)
    // 注意：避免重复添加 await（已经是 await java.ajax 的情况）
    processed = processed.replaceAllMapped(
      _awaitJavaAjaxRegex,
      (match) => 'await java.ajax(',
    );

    // 替换 java.webView(...) 为 await java.webView(...)
    processed = processed.replaceAllMapped(
      _awaitJavaWebViewRegex,
      (match) => 'await java.webView(',
    );

    // 替换 java.ajaxAsync(...) 为 await java.ajaxAsync(...)
    processed = processed.replaceAllMapped(
      _awaitJavaAjaxAsyncRegex,
      (match) => 'await java.ajaxAsync(',
    );

    // 替换 java.webViewAsync(...) 为 await java.webViewAsync(...)
    processed = processed.replaceAllMapped(
      _awaitJavaWebViewAsyncRegex,
      (match) => 'await java.webViewAsync(',
    );



    // 替换独立的 ajax(...) 调用（不在 java. 后面的）
    // 使用负向零宽断言避免匹配 java.ajax
    processed = processed.replaceAllMapped(
      _standaloneAjaxRegex,
      (match) => 'await ajax(',
    );

    // 替换独立的 webView(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneWebViewRegex,
      (match) => 'await webView(',
    );

    // 替换独立的 ajaxAsync(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneAjaxAsyncRegex,
      (match) => 'await ajaxAsync(',
    );

    // 替换独立的 webViewAsync(...) 调用
    processed = processed.replaceAllMapped(
      _standaloneWebViewAsyncRegex,
      (match) => 'await webViewAsync(',
    );

    // 其余异步注册的 java 方法：java.xxx(...) -> await java.xxx(...)
    for (var i = 0; i < _awaitExtraJavaMethodNames.length; i++) {
      final name = _awaitExtraJavaMethodNames[i];
      processed = processed.replaceAllMapped(
        _awaitExtraJavaRegexes[i],
        (match) => 'await java.$name(',
      );
      processed = processed.replaceAllMapped(
        _standaloneExtraRegexes[i],
        (match) => 'await $name(',
      );
    }

    return processed;
  }
}

/// 文本/URL 内部工具（_replaceRegex / _expandReplacement / _putRule / _isDataUrl / _getAbsoluteURL / _toJsonString）
extension _AnalyzeRuleTextUtilX on AnalyzeRule {
  /// 正则替换
  String _replaceRegex(String text, SourceRule sourceRule) {
    if (sourceRule.replaceRegex.isEmpty) return text;

    // 检查缓存（对齐原项目 compileRegexCache，使用 getOrPutLimit 限制大小为 16）
    final regex = _compileRegexCache(sourceRule.replaceRegex);

    if (sourceRule.replaceFirst) {
      // 对齐原项目 AnalyzeRule.kt:549-560：
      // 正则编译失败（Java 专有语法等）时直接返回 replacement。
      if (regex == null) return sourceRule.replacement;
      // ##match##replace### 获取第一个匹配到的结果并进行替换
      // 原项目: matcher.find() ? matcher.group(0)!!.replaceFirst(regex, replacement) : ""
      // 即: 找到第一个匹配, 返回 replacement (展开 $1,$2 回引); 未找到返回空串
      try {
        final match = regex.firstMatch(text);
        if (match == null) {
          return '';
        }
        // matcher.group(0)!!.replaceFirst(regex, replacement) 相当于:
        // 对整个匹配文本应用替换, 结果就是 replacement 展开 $1,$2 回引
        return JavaRegex.expandReplacement(sourceRule.replacement, match);
      } catch (e) {
        // 对齐原项目 runCatching 失败时返回 replacement
        return sourceRule.replacement;
      }
    } else {
      // 对齐原项目 AnalyzeRule.kt:561-566：
      // 正则编译失败时退化为**字面替换**，而不是整段跳过（脏字符会残留）。
      if (regex == null) {
        return text.replaceAll(sourceRule.replaceRegex, sourceRule.replacement);
      }
      // ##match##replace 替换所有匹配
      // 原项目: result.replace(regex, replacement)
      // 注意: Java/Kotlin 的 replace 会展开 $1,$2 回引, Dart 的 replaceAll 不会
      // 需要使用 replaceAllMapped 手动展开回引
      try {
        return text.replaceAllMapped(
          regex,
          (match) => JavaRegex.expandReplacement(sourceRule.replacement, match),
        );
      } catch (e) {
        // 对齐原项目 runCatching 失败时使用字符串替换 (不展开回引)
        return text.replaceAll(sourceRule.replaceRegex, sourceRule.replacement);
      }
    }
  }

  /// 编译正则并缓存（对应原项目 compileRegexCache）
  ///
  /// 使用 getOrPutLimit 限制缓存大小为 16，避免内存泄漏
  /// 同时缓存编译失败的正则（null），避免重复尝试编译
  ///
  /// 原项目是 `Pattern.compile(...)`，支持 Java 内联标志（(?i) 等），
  /// 直接用 RegExp 编译遇到就抛异常并被这里 catch 成 null（整条规则静默失效），
  /// 所以走 JavaRegex
  RegExp? _compileRegexCache(String regexStr) {
    return _regexCache.getOrPutLimit(regexStr, 16, () {
      return JavaRegex.tryCompile(regexStr);
    });
  }

  /// 存储变量
  void _putRule(Map<String, String> putMap) {
    if (putMap.isEmpty) return;

    // 遍历并存储所有变量
    for (final entry in putMap.entries) {
      put(entry.key, entry.value);
    }
  }

  /// 判断是否为Data URL
  bool _isDataUrl(String url) {
    return url.startsWith('data:');
  }

  /// 获取绝对URL
  ///
  /// 对齐原项目 AnalyzeRule.kt Line 234/323: 直接调用 NetworkUtils.getAbsoluteURL
  /// URL 解析本身走 JavaUrl（java.net.URL 的移植），与 Dart Uri 语义不同，
  /// 见 lib/utils/java_url.dart 的说明。
  String _getAbsoluteURL(String baseUrl, String url) {
    return NetworkUtils.getAbsoluteURL(baseUrl, url);
  }

  /// 转换为JSON字符串
  ///
  /// 使用 jsonEncode 正确转义所有特殊字符（反斜杠、双引号、换行符、制表符等），
  /// 避免注入到 JS 中时导致 SyntaxError: unexpected end of string。
  /// 对齐原项目 Rhino 的 ScriptableObject.putProperty 行为（自动处理转义）。
  String _toJsonString(dynamic value) {
    if (value == null) return 'null';
    if (value is String) return jsonEncode(value);
    if (value is num) return value.toString();
    if (value is bool) return value.toString();
    return jsonEncode(value.toString());
  }



  /// 把 JS 执行错误输出到调试面板
  ///
  /// 引擎出错时 evaluate **不抛异常**，只置 isError，调用方一律返回 null。
  /// 结果就是：书源/订阅源解析为空，而界面上**没有任何提示**，
  /// 只能靠逐个猜测排查。这里把引擎给出的错误信息打出来，
  /// 让「规则为空」直接可见（如 TypeError / SyntaxError 及具体原因）。
  ///
  /// 说明：原项目 evalJS 本身不做 try/catch，异常直接抛给调用方（调试入口可见）；
  /// 本端引擎把错误塞进结果对象、调用方一律返回 null，若不补这一行就会彻底静默，
  /// 比原项目更差。因此只保留「原样输出错误信息」这一条，**不做任何额外加工**
  /// （不加提示、不贴脚本片段）。
  void _logJsError(JsEvalResult jsResult) {
    var msg = jsResult.stringResult.trim();
    if (msg.isEmpty) msg = '引擎未给出错误信息';
    Debug.log(sourceUrl: _debugSourceKey(), msg: '≡JS执行失败: $msg');
  }

  /// 额外输出「诊断」信息（只在该开关打开时被调用）
  ///
  /// 全部格式化逻辑在 [JsErrorReporter]，本方法只负责写调试面板；
  /// 默认关闭时原样保持 [\_logJsError] 的单行输出。
  void _logJsErrorDetail(JsEvalResult jsResult, {String? script}) {
    final detail = JsErrorReporter.enhance(
      jsResult.stringResult.trim(),
      script: script,
      jsLib: _sourceJsLibOf(_source),
    );
    if (detail == null) return;
    Debug.log(
      sourceUrl: _debugSourceKey(),
      msg: '≡JS执行失败(诊断):\n$detail',
    );
  }

  /// 当前源的标识，用于调试日志归类
  String? _debugSourceKey() {
    final s = _source;
    if (s == null) return null;
    if (s is RssSource) return s.sourceUrl;
    if (s is BookSource) return s.bookSourceUrl;
    try {
      final v = (s as dynamic).sourceUrl ?? (s as dynamic).bookSourceUrl;
      return v?.toString();
    } catch (_) {
      return null;
    }
  }
}
