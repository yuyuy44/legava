/// JS扩展 Mixin
///
/// 对应原项目: io.legado.app.help.JsExtensions
///
/// 提供书源规则中可用的JavaScript扩展方法
///
/// 注意：需要在quickjs环境中调用
library;

import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto;
import 'package:charset/charset.dart'; // GBK等编码支持
import '../utils/encoder_utils.dart';
import '../utils/string_extensions.dart';
import '../ui/app_router.dart';
import '../models/analyze_rule/analyze_url.dart';

/// JS扩展 Mixin
mixin JsExtensions {
  /// 获取当前书源（由调用者设置）
  dynamic source;

  // ==================== 网络请求 ====================

  /// 访问网络，返回字符串（同步阻塞）
  ///
  /// [url] URL地址或参数列表
  ///
  /// 返回: 响应内容字符串
  String? ajax(dynamic url) {
    try {
      final urlStr = _extractUrl(url);
      if (urlStr.isEmpty) return null;

      // 使用 runBlocking 实现同步调用（对应原项目 L93-108）
      // 注意：在 JS 环境中通常已经是异步上下文
      throw UnimplementedError(
        'ajax requires async context, use ajaxAsync instead',
      );
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 访问网络（异步版本）
  Future<String?> ajaxAsync(dynamic url) async {
    try {
      final urlStr = _extractUrl(url);
      if (urlStr.isEmpty) return null;

      // 使用 AnalyzeUrl 进行网络请求
      final analyzeUrl = AnalyzeUrl(mUrl: urlStr);
      final response = await analyzeUrl.getStrResponseAwait();
      return response.body;
    } catch (e) {
      return 'Error: $e';
    }
  }

  /// 并发访问网络（异步）
  ///
  /// [urlList] URL列表
  ///
  /// 返回: 响应数组
  Future<List<String?>> ajaxAllAsync(List<String> urlList) async {
    // 实现并发请求（对应原项目 L113-124）
    // 使用 Future.wait 实现真正的并发（而非串行）
    final futures = urlList.map((url) => ajaxAsync(url)).toList();
    return await Future.wait(futures);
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
      final analyzeUrl = AnalyzeUrl(mUrl: urlStr, headerMapF: headerMap);
      final response = await analyzeUrl.getStrResponseAwait();

      return {
        'statusCode': response.code,
        'body': response.body,
        'headers': response.headers,
        'url': response.url,
      };
    } catch (e) {
      return {
        'statusCode': 0,
        'body': 'Error: $e',
        'headers': {},
        'url': urlStr,
      };
    }
  }

  /// 使用WebView访问网络
  ///
  /// [html] HTML内容
  /// [url] URL地址
  /// [js] JavaScript代码
  ///
  /// 返回: JS执行结果
  ///
  /// **平台支持**:
  /// - ✅ Android: 支持（需要 webview_flutter）
  /// - ❌ iOS: 不支持（需要原生 WebView）
  /// - ❌ Windows: 不支持（需要 Edge WebView2）
  String? webView(String? html, String? url, String? js) {
    // WebView 功能需要平台特定的实现
    // Android: 使用 webview_flutter + BackstageWebView
    // iOS/Windows: 需要原生 WebView 实现

    throw UnimplementedError(
      'webView requires platform-specific implementation:\n'
      '- Android: Use webview_flutter package\n'
      '- iOS: Use WKWebView (native)\n'
      '- Windows: Use Edge WebView2 (native)',
    );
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

  /// Base64解码
  ///
  /// [str] Base64字符串
  ///
  /// 返回: 解码后的字符串
  String base64Decode(String str) {
    return EncoderUtils.base64Decode(str);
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
    final cleaned = hex.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    final bytes = <int>[];
    for (var i = 0; i < cleaned.length; i += 2) {
      final byte = int.parse(cleaned.substring(i, i + 2), radix: 16);
      bytes.add(byte);
    }
    return Uint8List.fromList(bytes);
  }

  /// URL编码
  ///
  /// [str] 源字符串
  ///
  /// 返回: URL编码后的字符串
  String encodeURI(String str) {
    return Uri.encodeComponent(str);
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
      RegExp(r'\\u([0-9a-fA-F]{4})'),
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

  /// 日志输出
  ///
  /// [message] 日志消息
  // ignore: avoid_print
  void log(String message) {
    print('[JS] $message');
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
    showOpenUrlConfirm(
      uri: url,
      mimeType: mimeType,
      sourceOrigin: source.getKey?.call() ?? '',
      sourceName: source.getTag?.call() ?? '',
      sourceType: source.getSourceType?.call() ?? 1,
    );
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
}
