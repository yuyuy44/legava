import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:legava/constants/app_log.dart';
import 'package:legava/utils/string_extensions.dart';

/// 网络工具类 - 对应原 Android 项目的 NetworkUtils.kt
class NetworkUtils {
  /// WiFi 连接状态的同步缓存（对应原项目 ConnectivityManager 的同步读取）
  ///
  /// 原项目 `appCtx.isWifiConnect` 是同步属性，直接从 ConnectivityManager 读取缓存状态。
  /// Flutter 中 connectivity_plus 仅提供异步 API，因此维护一个同步缓存供 `BookCover.loadBlur`
  /// 等同步方法使用。缓存通过 [initWifiConnectListener] 初始化并随网络变化自动更新。
  static bool _isWifiCached = false;

  /// WiFi 监听订阅
  static StreamSubscription<List<ConnectivityResult>>? _wifiSubscription;

  /// 同步获取 WiFi 连接状态（对应原项目 `appCtx.isWifiConnect`）
  ///
  /// 返回缓存的 WiFi 连接状态。在调用 [initWifiConnectListener] 后自动更新。
  /// 用于 `BookCover.loadBlur` 等无法 await 的同步方法。
  static bool get isWifiConnectSync => _isWifiCached;

  /// 初始化 WiFi 连接状态监听（对应原项目注册 ConnectivityManager.NetworkCallback）
  ///
  /// 应在应用启动时调用一次，之后 [isWifiConnectSync] 会自动反映实时状态。
  /// 同时立即触发一次状态查询以初始化缓存。
  static void initWifiConnectListener() {
    unawaited(_wifiSubscription?.cancel());
    // 立即查询一次以初始化缓存
    unawaited(isWifiConnect().then((connected) => _isWifiCached = connected));
    _wifiSubscription = Connectivity().onConnectivityChanged.listen((results) {
      _isWifiCached = results.any((result) => result == ConnectivityResult.wifi);
    });
  }

  /// 释放 WiFi 监听订阅
  static void disposeWifiConnectListener() {
    unawaited(_wifiSubscription?.cancel());
    _wifiSubscription = null;
  }

  /// 检查网络连接是否可用
  ///
  /// 对应原项目 NetworkUtils.isAvailable()
  ///
  /// 原项目通过 ConnectivityManager 检测网络类型（WIFI/移动数据/以太网/VPN），
  /// 不依赖外网可达性。Flutter 中使用 connectivity_plus 插件检测本地网络连接状态，
  /// 与原项目逻辑保持一致。
  static Future<bool> isAvailable() async {
    try {
      final results = await Connectivity().checkConnectivity();
      // 对齐原项目：WIFI / 移动数据 / 以太网 / VPN 任一可用即视为联网
      return results.any(
        (result) =>
            result == ConnectivityResult.wifi ||
            result == ConnectivityResult.mobile ||
            result == ConnectivityResult.ethernet ||
            result == ConnectivityResult.vpn,
      );
    } catch (e) {
      return false;
    }
  }

  /// 检查是否通过 WiFi 连接（对应原项目 Context.isWifiConnect）
  ///
  /// 对应原项目 `ContextExtensions.kt` Line 389-394:
  /// ```kotlin
  /// val Context.isWifiConnect: Boolean
  ///     get() {
  ///         val info = connectivityManager.getNetworkInfo(ConnectivityManager.TYPE_WIFI)
  ///         return info?.isConnected == true
  ///     }
  /// ```
  ///
  /// 用于 `BookCover.loadOnlyWifi` 等场景：仅在 WiFi 下加载图片，避免消耗移动数据。
  static Future<bool> isWifiConnect() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.any((result) => result == ConnectivityResult.wifi);
    } catch (e) {
      return false;
    }
  }

  /// 获取本地 IP 地址列表（对应原项目 NetworkUtils.getLocalIPAddress Line 247-269）
  ///
  /// 原项目返回 `List<InetAddress>`，Flutter 中返回 `List<String>`（IPv4 地址字符串列表）。
  ///
  /// 原项目逻辑:
  /// 1. 遍历所有 NetworkInterface
  /// 2. 遍历每个接口的 InetAddress
  /// 3. 过滤掉 loopback 地址，只保留 IPv4 地址
  static Future<List<String>> getLocalIPAddress() async {
    try {
      final interfaces = await NetworkInterface.list();
      final addressList = <String>[];
      for (final nif in interfaces) {
        for (final addr in nif.addresses) {
          // 对应原项目: !address.isLoopbackAddress && isIPv4Address(address.hostAddress)
          if (!addr.isLoopback && addr.type == InternetAddressType.IPv4) {
            addressList.add(addr.address);
          }
        }
      }
      return addressList;
    } catch (e) {
      return [];
    }
  }

  /// 获取第一个本地 IP 地址（便捷方法）
  ///
  /// 对应原项目 getLocalIPAddress().firstOrNull() 的常见用法。
  static Future<String?> getIpAddress() async {
    final addresses = await getLocalIPAddress();
    return addresses.isEmpty ? null : addresses.first;
  }

  /// 检查 URL 是否有效
  static bool isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https');
    } catch (e) {
      return false;
    }
  }

  /// 获取域名（对应原项目 NetworkUtils.getDomain Line 237-242）
  ///
  /// 处理失败返回传入的 url 或 baseUrl（与原项目一致，不返回 null）。
  ///
  /// 原项目逻辑:
  /// 1. val baseUrl = getBaseUrl(url) ?: return url
  /// 2. URL(baseUrl).host,失败返回 baseUrl
  static String getDomain(String url) {
    final baseUrl = getBaseUrl(url);
    if (baseUrl == null) return url;
    try {
      return Uri.parse(baseUrl).host;
    } catch (_) {
      return baseUrl;
    }
  }

  /// 测试网络连接速度
  static Future<int> testSpeed(String testUrl) async {
    try {
      final startTime = DateTime.now();
      final response = await http.get(Uri.parse(testUrl));
      final endTime = DateTime.now();

      if (response.statusCode == 200) {
        final duration = endTime.difference(startTime).inMilliseconds;
        return duration > 0 ? duration : 1;
      }
      return -1;
    } catch (e) {
      return -1;
    }
  }

  /// 检查端口是否开放
  static Future<bool> isPortOpen(
    String host,
    int port, {
    int timeout = 3000,
  }) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: Duration(milliseconds: timeout),
      );
      await socket.close();
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取本地主机名
  static String getHostName() {
    return Platform.localHostname;
  }

  /// 常见多级公共后缀（对齐 Public Suffix List 常用项）
  ///
  /// 原项目使用 okhttp3 的 PublicSuffixDatabase.get().getEffectiveTldPlusOne(host)
  /// 处理域名，覆盖完整的 Public Suffix List。Flutter 中无对应 pub.dev 依赖，
  /// 此处扩展常见后缀列表以覆盖原项目支持的主要后缀。
  // 平台限制：缺少第三方依赖(pub.dev 中无 Public Suffix List 完整实现),使用硬编码后缀列表替代,
  // 无法覆盖完整 PSL,部分域名可能解析不正确。
  static const List<String> _multiPartPublicSuffixes = [
    // 中国大陆
    'com.cn', 'net.cn', 'org.cn', 'gov.cn', 'edu.cn', 'ac.cn', 'mil.cn',
    // 中国香港
    'com.hk', 'net.hk', 'org.hk', 'gov.hk', 'edu.hk', 'idv.hk',
    // 中国台湾
    'com.tw', 'net.tw', 'org.tw', 'gov.tw', 'edu.tw', 'idv.tw', 'mil.tw',
    'game.tw', 'ebiz.tw', 'club.tw',
    // 日本
    'co.jp', 'ne.jp', 'or.jp', 'go.jp', 'ac.jp', 'ed.jp', 'lg.jp', 'gr.jp',
    // 英国
    'co.uk', 'org.uk', 'ac.uk', 'gov.uk', 'me.uk', 'ltd.uk', 'plc.uk',
    'net.uk', 'sch.uk', 'nhs.uk', 'police.uk', 'mod.uk',
    // 澳大利亚
    'com.au', 'net.au', 'org.au', 'gov.au', 'edu.au', 'asn.au', 'id.au',
    // 新西兰
    'co.nz', 'net.nz', 'org.nz', 'govt.nz', 'ac.nz', 'geek.nz', 'school.nz',
    // 韩国
    'co.kr', 'ne.kr', 'or.kr', 'go.kr', 're.kr', 'pe.kr', 'mil.kr', 'ac.kr',
    'hs.kr', 'ms.kr', 'es.kr', 'kg.kr',
    // 巴西
    'com.br', 'net.br', 'org.br', 'gov.br', 'edu.br', 'mil.br', 'art.br',
    'eco.br', 'ind.br', 'inf.br', 'rec.br', 'srv.br', 'tv.br', 'adm.br',
    'adv.br', 'arq.br', 'ato.br', 'bio.br', 'blog.br', 'bmd.br', 'cim.br',
    'cng.br', 'cnt.br', 'ecn.br', 'eng.br', 'eti.br', 'fnd.br', 'fot.br',
    'fst.br', 'g12.br', 'jor.br', 'lel.br', 'med.br', 'mus.br', 'nom.br',
    'ntr.br', 'odo.br', 'ppg.br', 'pro.br', 'psc.br', 'qsl.br', 'slg.br',
    'taxi.br', 'teo.br', 'tmp.br', 'trd.br', 'vet.br', 'vlog.br', 'wtc.br',
    'zlg.br',
    // 墨西哥
    'com.mx', 'net.mx', 'org.mx', 'gob.mx', 'edu.mx',
    // 阿根廷
    'com.ar', 'net.ar', 'org.ar', 'gov.ar', 'edu.ar', 'int.ar', 'mil.ar',
    // 俄罗斯
    'com.ru', 'net.ru', 'org.ru', 'gov.ru', 'edu.ru', 'mil.ru', 'ac.ru',
    'pp.ru',
    // 新加坡
    'com.sg', 'net.sg', 'org.sg', 'gov.sg', 'edu.sg', 'per.sg',
    // 马来西亚
    'com.my', 'net.my', 'org.my', 'gov.my', 'edu.my', 'mil.my', 'name.my',
    // 印度
    'co.in', 'net.in', 'org.in', 'gov.in', 'gen.in', 'firm.in', 'ind.in',
    'ac.in', 'res.in', 'edu.in', 'mil.in',
    // 土耳其
    'com.tr', 'net.tr', 'org.tr', 'gov.tr', 'edu.tr', 'biz.tr', 'info.tr',
    'name.tr', 'web.tr', 'dr.tr', 'av.tr', 'bel.tr', 'pol.tr', 'k12.tr',
    'bbs.tr',
    // 南非
    'co.za', 'net.za', 'org.za', 'gov.za', 'ac.za', 'edu.za', 'alt.za',
    'nom.za', 'web.za', 'school.za', 'mil.za',
    // 印度尼西亚
    'co.id', 'net.id', 'or.id', 'go.id', 'ac.id', 'sch.id', 'mil.id',
    'web.id', 'biz.id', 'my.id',
    // 泰国
    'co.th', 'net.th', 'org.th', 'go.th', 'ac.th', 'in.th', 'mi.th',
    // 菲律宾
    'com.ph', 'net.ph', 'org.ph', 'gov.ph', 'edu.ph', 'mil.ph',
    // 越南
    'com.vn', 'net.vn', 'org.vn', 'gov.vn', 'edu.vn', 'ac.vn', 'biz.vn',
    'info.vn', 'name.vn', 'pro.vn', 'health.vn',
    // 以色列
    'co.il', 'net.il', 'org.il', 'ac.il', 'gov.il', 'muni.il',
    // 肯尼亚
    'co.ke', 'ne.ke', 'or.ke', 'go.ke', 'ac.ke',
    // 坦桑尼亚
    'co.tz', 'ne.tz', 'or.tz', 'go.tz', 'ac.tz',
    // 乌干达
    'co.ug', 'ne.ug', 'or.ug', 'go.ug', 'ac.ug',
  ];

  /// 判断是否为 IPv4 地址（对应原项目 NetworkUtils.isIPv4Address）
  ///
  /// 原项目使用 hutool 的 Validator.isIpv4 进行校验，
  /// Flutter 中使用 InternetAddress.tryParse 等效替代。
  static bool isIPv4Address(String? input) {
    if (input == null || input.isEmpty) return false;
    // 对齐原项目：首字符必须在 '1'..'9' 之间（拒绝前导零和 0.0.0.0）
    final firstCode = input.codeUnitAt(0);
    if (firstCode < '1'.codeUnitAt(0) || firstCode > '9'.codeUnitAt(0)) {
      return false;
    }
    // 对齐原项目：必须恰好包含 3 个 '.'
    if ('.'.allMatches(input).length != 3) return false;
    // 等效替代 hutool Validator.isIpv4
    final addr = InternetAddress.tryParse(input);
    return addr != null && addr.type == InternetAddressType.IPv4;
  }

  /// 判断是否为 IPv6 地址（对应原项目 NetworkUtils.isIPv6Address）
  ///
  /// 原项目使用 hutool 的 Validator.isIpv6 进行校验，
  /// Flutter 中使用 InternetAddress.tryParse 等效替代。
  static bool isIPv6Address(String? input) {
    if (input == null || !input.contains(':')) return false;
    final addr = InternetAddress.tryParse(input);
    return addr != null && addr.type == InternetAddressType.IPv6;
  }

  /// 判断是否为 IP 地址（对应原项目 NetworkUtils.isIPAddress）
  static bool isIPAddress(String? input) {
    return isIPv4Address(input) || isIPv6Address(input);
  }

  /// 判断是否为 IP 地址（兼容旧调用，内部委托给 isIPAddress）
  static bool isIpAddress(String host) {
    return isIPAddress(host);
  }

  /// URL Query 中无需编码的字符集合（对应原项目 notNeedEncodingQuery）
  ///
  /// 包含：a-z A-Z 0-9 以及 !$&()*+,-./:;=?@[\]^_`{|}~
  static final Set<int> _notNeedEncodingQuery = () {
    final set = <int>{};
    for (var i = 'a'.codeUnitAt(0); i <= 'z'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (var i = 'A'.codeUnitAt(0); i <= 'Z'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (var i = '0'.codeUnitAt(0); i <= '9'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (final c in r"!$&()*+,-./:;=?@[\]^_`{|}~".codeUnits) {
      set.add(c);
    }
    return set;
  }();

  /// Form 中无需编码的字符集合（对应原项目 notNeedEncodingForm）
  ///
  /// 包含：a-z A-Z 0-9 以及 *-._
  static final Set<int> _notNeedEncodingForm = () {
    final set = <int>{};
    for (var i = 'a'.codeUnitAt(0); i <= 'z'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (var i = 'A'.codeUnitAt(0); i <= 'Z'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (var i = '0'.codeUnitAt(0); i <= '9'.codeUnitAt(0); i++) {
      set.add(i);
    }
    for (final c in r"*-._".codeUnits) {
      set.add(c);
    }
    return set;
  }();

  /// 判断 c 是否是 16 进制的字符（对应原项目 isDigit16Char）
  static bool _isDigit16Char(String c) {
    return (c.codeUnitAt(0) >= '0'.codeUnitAt(0) &&
            c.codeUnitAt(0) <= '9'.codeUnitAt(0)) ||
        (c.codeUnitAt(0) >= 'A'.codeUnitAt(0) &&
            c.codeUnitAt(0) <= 'F'.codeUnitAt(0)) ||
        (c.codeUnitAt(0) >= 'a'.codeUnitAt(0) &&
            c.codeUnitAt(0) <= 'f'.codeUnitAt(0));
  }

  /// 判断字符串是否已进行 URL Query 编码（对应原项目 encodedQuery）
  ///
  /// 支持JAVA的URLEncoder.encode出来的string做判断。即: 将' '转成'+'
  /// 0-9a-zA-Z保留
  /// ! * ' ( ) ; : @ & = + $ , / ? # [ ] 保留
  /// 其他字符转成%XX的格式，X是16进制的大写字符，范围是[0-9A-F]
  static bool encodedQuery(String str) {
    var needEncode = false;
    var i = 0;
    while (i < str.length) {
      final c = str[i];
      if (_notNeedEncodingQuery.contains(c.codeUnitAt(0))) {
        i++;
        continue;
      }
      if (c == '%' && i + 2 < str.length) {
        // 判断是否符合urlEncode规范
        final c1 = str[++i];
        final c2 = str[++i];
        if (_isDigit16Char(c1) && _isDigit16Char(c2)) {
          i++;
          continue;
        }
      }
      // 其他字符，肯定需要urlEncode
      needEncode = true;
      break;
    }
    return !needEncode;
  }

  /// 判断字符串是否已进行 Form 编码（对应原项目 encodedForm）
  static bool encodedForm(String str) {
    var needEncode = false;
    var i = 0;
    while (i < str.length) {
      final c = str[i];
      if (_notNeedEncodingForm.contains(c.codeUnitAt(0))) {
        i++;
        continue;
      }
      if (c == '%' && i + 2 < str.length) {
        // 判断是否符合urlEncode规范
        final c1 = str[++i];
        final c2 = str[++i];
        if (_isDigit16Char(c1) && _isDigit16Char(c2)) {
          i++;
          continue;
        }
      }
      // 其他字符，肯定需要urlEncode
      needEncode = true;
      break;
    }
    return !needEncode;
  }

  /// 获取有效顶级域名+1（对应原项目 NetworkUtils.getSubDomain）
  ///
  /// http://1.2.3.4 => 1.2.3.4
  /// https://www.example.com => example.com
  /// http://www.biquge.com.cn => biquge.com.cn
  /// http://www.content.example.com => example.com
  static String getSubDomain(String url) {
    final baseUrl = getBaseUrl(url);
    if (baseUrl == null) return url;
    try {
      final host = Uri.parse(baseUrl).host;
      if (host.isEmpty) return baseUrl;
      if (isIPAddress(host)) return host;

      final parts = host.split('.');
      if (parts.length <= 2) return host;

      for (final suffix in _multiPartPublicSuffixes) {
        if (host == suffix || host.endsWith('.$suffix')) {
          final suffixPartCount = suffix.split('.').length;
          if (parts.length > suffixPartCount) {
            return parts.sublist(parts.length - suffixPartCount - 1).join('.');
          }
          return host;
        }
      }

      return '${parts[parts.length - 2]}.${parts[parts.length - 1]}';
    } catch (_) {
      return baseUrl;
    }
  }

  /// 获取有效顶级域名+1，失败返回 null（对应原项目 getSubDomainOrNull）
  static String? getSubDomainOrNull(String url) {
    final baseUrl = getBaseUrl(url);
    if (baseUrl == null) return null;
    try {
      return getSubDomain(url);
    } catch (_) {
      return null;
    }
  }

  /// 获取 URL 的 base URL（协议 + 域名 + 端口）
  ///
  /// 对应原项目: NetworkUtils.getBaseUrl() Line 191-202
  ///
  /// 使用字符串操作（与原项目一致），保留端口号。
  /// 原项目逻辑:
  /// 1. 判断是否以 http:// 或 https:// 开头（大小写不敏感）
  /// 2. 查找位置 9 之后的第一个 "/"
  /// 3. 未找到 "/" 返回完整 url，找到则截取到 "/" 之前
  /// 4. 不以 http:// 或 https:// 开头返回 null
  static String? getBaseUrl(String url) {
    final lowerUrl = url.toLowerCase();
    if (lowerUrl.startsWith('http://') || lowerUrl.startsWith('https://')) {
      final index = url.indexOf('/', 9);
      if (index == -1) {
        return url;
      }
      return url.substring(0, index);
    }
    return null;
  }

  /// 将相对URL转换为绝对URL
  ///
  /// 对应原项目 NetworkUtils.getAbsoluteURL Line 160-189
  ///
  /// 合并原项目两个重载:
  /// - getAbsoluteURL(String?, String): 处理可空 baseURL 和逗号分隔的 baseURL
  /// - getAbsoluteURL(URL?, String): 实际的 URL 解析
  static String getAbsoluteURL(String? baseUrl, String relativeUrl) {
    // 对应原项目 Line 161: if (baseURL.isNullOrEmpty()) return relativePath.trim()
    if (baseUrl == null || baseUrl.isEmpty) return relativeUrl.trim();

    // 对应原项目 Line 164: URL(baseURL.substringBefore(","))
    // 处理逗号分隔的 baseURL（取第一个），与原项目保持一致
    final effectiveBaseUrl = baseUrl.contains(',')
        ? baseUrl.substring(0, baseUrl.indexOf(','))
        : baseUrl;

    if (relativeUrl.isEmpty) return effectiveBaseUrl;

    final relativeUrlTrim = relativeUrl.trim();

    // 如果已经是绝对URL，直接返回（对应原项目 Line 177: isAbsUrl）
    if (relativeUrlTrim.startsWith('http://') ||
        relativeUrlTrim.startsWith('https://')) {
      return relativeUrlTrim;
    }

    // 如果是 data: URI，直接返回（对应原项目 Line 178: isDataUrl）
    if (relativeUrlTrim.isDataUrl()) {
      return relativeUrlTrim;
    }

    // 如果是 javascript: 开头，返回空字符串（对应原项目 Line 179）
    if (relativeUrlTrim.startsWith('javascript')) {
      return '';
    }

    // 如果是 @js: 开头（JS 规则未被正确执行），返回空字符串
    // 对齐原项目对非法 URL 的宽容处理：
    // 当 JS 规则（@js:...）作为 relativeUrl 传入时，Dart Uri.resolve 会抛出
    // FormatException（Scheme not starting with alphabetic character），
    // 而原项目 Java URL 类不会抛异常。此处提前返回避免错误日志噪音。
    if (relativeUrlTrim.startsWith('@js:') ||
        relativeUrlTrim.startsWith('@js ')) {
      return '';
    }

    // 如果是 HTML 内容（以 < 开头），返回空字符串
    // 对齐原项目 Java URL 类的宽容行为：
    // 当书源规则错误提取 HTML 内容（如 <!DOCTYPE html>...）作为 URL 传入时，
    // Java URL(URL, String) 不会抛异常而是生成畸形 URL，
    // Dart Uri.resolve 会抛 FormatException（Scheme not starting with alphabetic character）。
    // 此处提前返回避免错误日志噪音，这类情况属于书源规则问题而非 URL 拼接 bug。
    if (relativeUrlTrim.startsWith('<')) {
      return '';
    }

    // 处理协议相对URL
    if (relativeUrlTrim.startsWith('//')) {
      try {
        final uri = Uri.parse(effectiveBaseUrl);
        return '${uri.scheme}:$relativeUrlTrim';
      } catch (e) {
        return relativeUrlTrim;
      }
    }

    // 处理根路径相对URL
    if (relativeUrlTrim.startsWith('/')) {
      try {
        final uri = Uri.parse(effectiveBaseUrl);
        return '${uri.scheme}://${uri.host}$relativeUrlTrim';
      } catch (e) {
        return relativeUrlTrim;
      }
    }

    // 处理相对路径（对应原项目 Line 182-184: URL(baseURL, relativePath)）
    try {
      final baseUri = Uri.parse(effectiveBaseUrl);
      final resolved = baseUri.resolve(relativeUrlTrim);
      return resolved.toString();
    } catch (e) {
      // 对齐原项目 Java URL 类的宽容行为：
      // Java URL(URL, String) 对包含非法字符（如 { } ）的相对路径不会抛异常，
      // 而是保留原样解析。Dart 的 Uri.resolve 更严格，会抛 FormatException。
      // 当 relativeUrl 包含 URL 选项部分（如 search.html,{"method":"POST"}）时，
      // 去除逗号及之后内容（URL 选项部分）后重试，对齐原项目行为。
      final commaIndex = relativeUrlTrim.indexOf(',');
      if (commaIndex > 0) {
        try {
          final cleanRelativeUrl = relativeUrlTrim.substring(0, commaIndex);
          final baseUri = Uri.parse(effectiveBaseUrl);
          final resolved = baseUri.resolve(cleanRelativeUrl);
          return resolved.toString();
        } catch (_) {
          // 去除选项部分后仍然失败，继续走下面的 fallback
        }
      }
      // 对应原项目 Line 186: AppLog.put("网址拼接出错\n${e.localizedMessage}", e)
      AppLog().put('网址拼接出错\n$e');
      return relativeUrlTrim;
    }
  }
}
