/// 正则表达式扩展工具类 - 对应原 Android 项目的 RegexExtensions.kt
library;

import 'dart:async';
import 'dart:convert'; // jsonEncode（生成 JS 字面量）
import 'package:quickjs_engine/quickjs_engine.dart'; // JavascriptRuntime
import '../exceptions/regex_timeout_exception.dart';
import 'java_regex.dart'; // JavaRegex（Java 正则语义：$1 回引展开等）
import './js_engine/js_engine_manager.dart';

class RegexExtensions {
  /// 邮箱验证正则
  static final RegExp emailRegex = RegExp(
    r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
  );

  /// 手机号验证正则（中国）
  static final RegExp phoneRegex = RegExp(
    r'^1[3-9]\d{9}$',
  );

  /// URL 验证正则
  static final RegExp urlRegex = RegExp(
    r'^(https?:\/\/)?([\da-z\.-]+)\.([a-z\.]{2,6})([\/\w \.-]*)*\/?$',
  );

  /// IP 地址验证正则
  static final RegExp ipRegex = RegExp(
    r'^(\d{1,3}\.){3}\d{1,3}$',
  );

  /// 身份证验证正则（中国）
  static final RegExp idCardRegex = RegExp(
    r'^\d{17}[\dXx]$',
  );

  /// 邮政编码验证正则
  static final RegExp postalCodeRegex = RegExp(
    r'^\d{6}$',
  );

  /// 中文验证正则
  static final RegExp chineseRegex = RegExp(
    r'[\u4e00-\u9fff]',
  );

  /// 数字验证正则
  static final RegExp numberRegex = RegExp(
    r'^\d+$',
  );

  /// 字母验证正则
  static final RegExp letterRegex = RegExp(
    r'^[a-zA-Z]+$',
  );

  /// 字母数字验证正则
  static final RegExp alphanumericRegex = RegExp(
    r'^[a-zA-Z0-9]+$',
  );

  /// 验证邮箱
  static bool isValidEmail(String email) {
    return emailRegex.hasMatch(email);
  }

  /// 验证手机号
  static bool isValidPhone(String phone) {
    return phoneRegex.hasMatch(phone);
  }

  /// 验证 URL
  static bool isValidUrl(String url) {
    return urlRegex.hasMatch(url);
  }

  /// 验证 IP 地址
  static bool isValidIp(String ip) {
    if (!ipRegex.hasMatch(ip)) return false;
    
    // 进一步验证每个段是否在 0-255 范围内
    final parts = ip.split('.');
    for (final part in parts) {
      final num = int.tryParse(part);
      if (num == null || num < 0 || num > 255) return false;
    }
    
    return true;
  }

  /// 验证身份证号
  static bool isValidIdCard(String idCard) {
    if (!idCardRegex.hasMatch(idCard)) return false;
    
    // 完整的身份证校验逻辑（GB 11643-1999）
    return _validateIdCardChecksum(idCard);
  }
  
  /// 身份证号码校验位验证（ISO 7064:1983.MOD 11-2）
  /// 
  /// 算法步骤：
  /// 1. 将前17位分别乘以不同的系数：7,9,10,5,8,4,2,1,6,3,7,9,10,5,8,4,2
  /// 2. 将这17位数字和系数相乘的结果相加
  /// 3. 用加出来的和除以11，得到余数
  /// 4. 余数对应的校验码：0->1, 1->0, 2->X, 3->9, 4->8, 5->7, 6->6, 7->5, 8->4, 9->3, 10->2
  static bool _validateIdCardChecksum(String idCard) {
    // 加权因子
    const List<int> weights = [
      7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2
    ];
    
    // 校验码映射表
    const String checkCodes = '10X98765432';
    
    // 计算加权和
    int sum = 0;
    for (int i = 0; i < 17; i++) {
      final digit = int.tryParse(idCard[i]);
      if (digit == null) return false;
      sum += digit * weights[i];
    }
    
    // 计算余数
    final remainder = sum % 11;
    
    // 获取应该的校验码
    final expectedCheckCode = checkCodes[remainder];
    
    // 获取实际的校验码（第18位）
    final actualCheckCode = idCard[17].toUpperCase();
    
    return expectedCheckCode == actualCheckCode;
  }

  /// 验证邮政编码
  static bool isValidPostalCode(String code) {
    return postalCodeRegex.hasMatch(code);
  }

  /// 检查是否包含中文
  static bool containsChinese(String text) {
    return chineseRegex.hasMatch(text);
  }

  /// 提取所有中文
  static List<String> extractAllChinese(String text) {
    return chineseRegex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  /// 验证纯数字
  static bool isNumeric(String text) {
    return numberRegex.hasMatch(text);
  }

  /// 验证纯字母
  static bool isAlphabetic(String text) {
    return letterRegex.hasMatch(text);
  }

  /// 验证字母数字组合
  static bool isAlphanumeric(String text) {
    return alphanumericRegex.hasMatch(text);
  }

  /// 提取所有数字
  static List<String> extractAllNumbers(String text) {
    final regex = RegExp(r'\d+');
    return regex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  /// 提取所有邮箱
  static List<String> extractAllEmails(String text) {
    return emailRegex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  /// 提取所有 URL
  static List<String> extractAllUrls(String text) {
    return urlRegex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  /// 提取所有手机号
  static List<String> extractAllPhones(String text) {
    return phoneRegex.allMatches(text).map((m) => m.group(0)!).toList();
  }

  /// 替换所有匹配项
  static String replaceAll(String text, Pattern pattern, String replacement) {
    return text.replaceAll(pattern, replacement);
  }

  /// 移除所有数字
  static String removeNumbers(String text) {
    return text.replaceAll(RegExp(r'\d'), '');
  }

  /// 移除所有非字母数字字符
  static String removeNonAlphanumeric(String text) {
    return text.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
  }

  /// 移除所有空白字符
  static String removeWhitespace(String text) {
    return text.replaceAll(RegExp(r'\s'), '');
  }

  /// 标准化空白（多个空格变为一个）
  static String normalizeWhitespace(String text) {
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// 检查字符串是否为空或只包含空白
  static bool isBlank(String text) {
    return text.trim().isEmpty;
  }

  /// 获取所有匹配的组
  static List<List<String?>> getAllMatches(String text, Pattern pattern) {
    return pattern.allMatches(text).map((m) {
      return List<String?>.generate(m.groupCount + 1, (i) => m.group(i));
    }).toList();
  }
  
  // ==================== 正则超时功能（对应原项目 RegexExtensions.kt）====================
  
  /// 带有超时检测的正则替换
  /// 
  /// [text] 原始文本
  /// [pattern] 正则表达式
  /// [replacement] 替换字符串（支持 @js: 前缀执行 JavaScript）
  /// [timeout] 超时时间（毫秒），默认 3000ms
  /// 
  /// 返回：替换后的字符串
  /// 
  /// 抛出：[RegexTimeoutException] 当超时时
  /// 
  /// 注意：
  /// - 如果 replacement 以 "@js:" 开头，会将其作为 JavaScript 代码执行
  /// - JS 代码中可以访问 `result` 变量（当前匹配的内容）
  /// - 超时会抛出异常，不会像 Android 版本那样重启应用
  static Future<String> replaceWithTimeout(
    String text,
    Pattern pattern,
    String replacement, {
    int timeout = 3000,
  }) async {
    try {
      // 使用 Future.timeout 实现超时控制
      return await _performReplace(text, pattern, replacement).timeout(
        Duration(milliseconds: timeout),
        onTimeout: () {
          throw RegexTimeoutException(
            '替换超时(${timeout}ms)\n替换规则: $pattern\n替换内容: ${text.length > 100 ? '${text.substring(0, 100)}...' : text}',
          );
        },
      );
    } catch (e) {
      if (e is RegexTimeoutException) {
        rethrow;
      }
      // 其他异常直接抛出
      rethrow;
    }
  }
  
  /// 执行实际的替换操作
  static Future<String> _performReplace(
    String text,
    Pattern pattern,
    String replacement,
  ) async {
    if (pattern is RegExp) {
      return replaceSync(text, pattern, replacement);
    }
    // 非 RegExp 的 Pattern：原项目这里是字面量替换，不展开回引
    //（保持改前行为：@js: 前缀在这种用法下没有意义，照旧剥掉）
    final actual =
        replacement.startsWith('@js:') ? replacement.substring(4) : replacement;
    return text.replaceAll(pattern, actual);
  }

  /// 正则替换本体（**同步**），支持 `@js:` 前缀与 `$1` 等分组回引
  ///
  /// 对应原项目 `RegexExtensions.kt:26-77`：跑 JS、展开回引这两件事本身都是
  /// 同步的，超时控制只是外面套了一层协程。把本体抽成同步方法后，
  /// `BookChapter.getDisplayTitle`（同步方法、调用点极多）也能用上 `@js:`
  /// 与 `$1`，不必为了接 JS 引擎把整条链路改成异步。
  ///
  /// - `@js:` 开头：把后面的内容当 JS 执行，`result` 变量是当前匹配文本，
  ///   返回值**原样**写入（原项目是先 `Matcher.quoteReplacement` 再
  ///   `appendReplacement`，等价于不做 `$` / `\` 展开）
  /// - 否则：按 Java `appendReplacement` 语义展开 `$1` / `${name}` / `\`
  ///
  /// 非法回引、JS 执行失败等都**抛出**，由调用方按原项目的 catch 语义处理
  ///（原项目也是一抛到底，最后落到 `catch (e: Exception)` 记日志 + toast）。
  static String replaceSync(String text, RegExp regex, String replacement) {
    final isJs = replacement.startsWith('@js:');
    final actual = isJs ? replacement.substring(4) : replacement;
    if (!isJs) {
      return _buildReplaced(text, regex, actual, null);
    }
    // 原项目用 Rhino 的 `Context.enter().use { }`（用完即关）。
    // `JsEngineManager.withEngine` 是同步的且在 finally 里 dispose，
    // 正好对应这条语义——`getDisplayTitle` 是按章节调用的，不能每次都漏一个引擎。
    return JsEngineManager.withEngine(
      (engine) => _buildReplaced(text, regex, actual, engine),
    );
  }

  /// 逐段拼接替换结果
  ///
  /// [jsRuntime] 不为 null 时，[actual] 是 JS 代码，执行结果**原样**写入
  ///（原项目先 `Matcher.quoteReplacement(jsResult)` 再 appendReplacement，
  /// 等价于不做 `$` / `\` 展开）；为 null 时按 [JavaRegex.expandReplacement] 展开。
  static String _buildReplaced(
    String text,
    RegExp regex,
    String actual,
    JavascriptRuntime? jsRuntime,
  ) {
    final sb = StringBuffer();
    var lastEnd = 0;
    for (final m in regex.allMatches(text)) {
      sb.write(text.substring(lastEnd, m.start));
      if (jsRuntime != null) {
        // 原项目: bindings["result"] = matcher.group(); eval(replacement, bindings)
        //
        // 用 jsonEncode 生成 JS 字面量：改前是把匹配文本直接拼进
        // `var result = "$matchedText";`，匹配文本里带 `"` `\` 换行时会拼出
        // 语法错误的 JS；原项目走 bindings 传值，不会有这个问题。
        final jsCode = 'var result = ${jsonEncode(m.group(0) ?? '')};\n$actual';
        sb.write(jsRuntime.evaluate(jsCode).stringResult);
      } else {
        sb.write(JavaRegex.expandReplacement(actual, m));
      }
      lastEnd = m.end;
    }
    sb.write(text.substring(lastEnd));
    return sb.toString();
  }
}

/// String 扩展 - 便捷使用正则
extension RegexStringExtension on String {
  /// 验证邮箱
  bool get isValidEmail => RegexExtensions.isValidEmail(this);

  /// 验证手机号
  bool get isValidPhone => RegexExtensions.isValidPhone(this);

  /// 验证 URL
  bool get isValidUrl => RegexExtensions.isValidUrl(this);

  /// 验证 IP
  bool get isValidIp => RegexExtensions.isValidIp(this);

  /// 验证身份证号
  bool get isValidIdCard => RegexExtensions.isValidIdCard(this);

  /// 验证邮政编码
  bool get isValidPostalCode => RegexExtensions.isValidPostalCode(this);

  /// 检查是否包含中文
  bool get containsChinese => RegexExtensions.containsChinese(this);

  /// 验证纯数字
  bool get isNumeric => RegexExtensions.isNumeric(this);

  /// 验证纯字母
  bool get isAlphabetic => RegexExtensions.isAlphabetic(this);

  /// 验证字母数字
  bool get isAlphanumeric => RegexExtensions.isAlphanumeric(this);

  /// 是否为空或空白
  bool get isBlank => RegexExtensions.isBlank(this);

  /// 提取所有数字
  List<String> extractNumbers() => RegexExtensions.extractAllNumbers(this);

  /// 提取所有邮箱
  List<String> extractEmails() => RegexExtensions.extractAllEmails(this);

  /// 提取所有 URL
  List<String> extractUrls() => RegexExtensions.extractAllUrls(this);

  /// 提取所有手机号
  List<String> extractPhones() => RegexExtensions.extractAllPhones(this);

  /// 提取所有中文
  List<String> extractChinese() => RegexExtensions.extractAllChinese(this);

  /// 移除所有数字
  String removeNumbers() => RegexExtensions.removeNumbers(this);

  /// 移除所有非字母数字
  String removeNonAlphanumeric() => RegexExtensions.removeNonAlphanumeric(this);

  /// 移除所有空白
  String removeWhitespace() => RegexExtensions.removeWhitespace(this);

  /// 标准化空白
  String normalizeWhitespace() => RegexExtensions.normalizeWhitespace(this);
}

// ==================== 正则超时扩展（使用类静态方法）====================

/// String 扩展：带超时的正则替换
extension RegexTimeoutStringExtension on String {
  /// 带超时检测的正则替换
  /// 
  /// [pattern] 正则表达式
  /// [replacement] 替换字符串
  /// [timeout] 超时时间（毫秒）
  Future<String> replaceWithTimeout(
    Pattern pattern,
    String replacement, {
    int timeout = 3000,
  }) async {
    return RegexExtensions.replaceWithTimeout(this, pattern, replacement, timeout: timeout);
  }
}
