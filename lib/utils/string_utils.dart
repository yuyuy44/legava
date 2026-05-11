import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:archive/archive.dart' as archive;

/// 字符串工具类 - 对应原 Android 项目的 StringUtils.kt
class StringUtils {
  /// 首字母大写
  static String toFirstCapital(String str) {
    if (str.isEmpty) return str;
    return str[0].toUpperCase() + str.substring(1);
  }

  /// 半角转全角
  static String halfToFull(String input) {
    final chars = input.runes.toList();
    for (int i = 0; i < chars.length; i++) {
      if (chars[i] == 32) {
        // 半角空格
        chars[i] = 12288;
        continue;
      }
      if (chars[i] >= 33 && chars[i] <= 126) {
        // 其他符号转换为全角
        chars[i] = chars[i] + 65248;
      }
    }
    return String.fromCharCodes(chars);
  }

  /// 全角转半角
  static String fullToHalf(String input) {
    final chars = input.runes.toList();
    for (int i = 0; i < chars.length; i++) {
      if (chars[i] == 12288) {
        // 全角空格
        chars[i] = 32;
        continue;
      }
      if (chars[i] >= 65281 && chars[i] <= 65374) {
        chars[i] = chars[i] - 65248;
      }
    }
    return String.fromCharCodes(chars);
  }

  /// 是否包含数字
  static bool isContainNumber(String str) {
    return RegExp(r'[0-9]+').hasMatch(str);
  }

  /// 是否纯数字
  static bool isNumeric(String str) {
    return RegExp(r'^-?[0-9]+$').hasMatch(str);
  }

  /// 字数格式化
  static String wordCountFormat(int words) {
    if (words <= 0) return '';

    if (words > 10000) {
      final formatted = (words / 10000.0).toStringAsFixed(1);
      return '$formatted万字';
    } else {
      return '$words字';
    }
  }

  /// 字数格式化（字符串输入）
  static String wordCountFormatFromString(String? wc) {
    if (wc == null || wc.isEmpty) return '';

    if (isNumeric(wc)) {
      final words = int.tryParse(wc) ?? 0;
      return wordCountFormat(words);
    } else {
      return wc;
    }
  }

  /// 移除字符串首尾空字符（包括全角空格）
  static String trim(String s) {
    if (s.isEmpty) return '';

    int start = 0;
    int end = s.length - 1;

    while (start <= end && (s.codeUnitAt(start) <= 0x20 || s[start] == ' ')) {
      start++;
    }

    while (end >= start && (s.codeUnitAt(end) <= 0x20 || s[end] == ' ')) {
      end--;
    }

    if (start > 0 || end < s.length - 1) {
      return s.substring(start, end + 1);
    }

    return s;
  }

  /// 重复字符串
  static String repeat(String str, int n) {
    if (n <= 0) return '';
    return str * n;
  }

  /// MD5 加密
  static String md5Encode(String input) {
    final bytes = utf8.encode(input);
    final digest = md5.convert(bytes);
    return digest.toString();
  }

  /// Base64 编码
  static String base64Encode(String input) {
    final bytes = utf8.encode(input);
    return base64.encode(bytes);
  }

  /// Base64 解码
  static String base64Decode(String input) {
    final bytes = base64.decode(input);
    return utf8.decode(bytes);
  }

  /// GZIP 压缩（返回 Base64 字符串）
  static String? gzipCompress(String str) {
    if (str.isEmpty) return str;

    try {
      final bytes = utf8.encode(str);
      final compressed = archive.GZipEncoder().encode(bytes);
      return base64.encode(compressed);
    } catch (e) {
      return null;
    }
  }

  /// GZIP 解压（从 Base64 字符串）
  static String? gzipUncompress(String str) {
    try {
      final compressed = base64.decode(str);
      final bytes = archive.GZipDecoder().decodeBytes(compressed);
      return utf8.decode(bytes);
    } catch (e) {
      return null;
    }
  }

  /// 生成随机字符串
  static String randomString(int length) {
    const chars =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    final random = Random();
    return String.fromCharCodes(
      Iterable.generate(
        length,
        (_) => chars.codeUnitAt(random.nextInt(chars.length)),
      ),
    );
  }

  /// 判断字符串是否为空
  static bool isEmpty(String? str) {
    return str == null || str.trim().isEmpty;
  }

  /// 判断字符串是否不为空
  static bool isNotEmpty(String? str) {
    return !isEmpty(str);
  }

  /// 安全获取字符串（null 时返回默认值）
  static String safeGet(String? str, {String defaultValue = ''}) {
    return str ?? defaultValue;
  }

  /// 截断字符串（超过长度添加省略号）
  static String truncate(String str, int maxLength, {String suffix = '...'}) {
    if (str.length <= maxLength) return str;
    return '${str.substring(0, maxLength)}$suffix';
  }

  /// 驼峰转下划线
  static String camelToSnake(String str) {
    return str
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => '_${match.group(1)?.toLowerCase()}',
        )
        .replaceAll(RegExp(r'^_'), '');
  }

  /// 下划线转驼峰
  static String snakeToCamel(String str) {
    return str.replaceAllMapped(
      RegExp(r'_([a-z])'),
      (match) => match.group(1)?.toUpperCase() ?? '',
    );
  }

  /// 转义正则表达式特殊字符
  static String escapeRegex(String input) {
    return input.replaceAllMapped(
      RegExp(r'([\\^$.*+?()[\]{}|])'),
      (match) => '\\${match.group(0)}',
    );
  }

  /// 字符串转整数（支持中文数字）
  static int stringToInt(String input) {
    if (input.isEmpty) return -1;

    // 尝试直接解析阿拉伯数字
    final arabic = int.tryParse(input);
    if (arabic != null) return arabic;

    // 尝试中文数字转换
    // 这里需要导入ChineseUtils，但由于循环依赖问题，我们直接实现
    return _chineseNumToInt(input) ?? -1;
  }

  /// 内部方法：中文数字转阿拉伯数字
  static int? _chineseNumToInt(String chineseNum) {
    if (chineseNum.isEmpty) return null;

    const Map<String, int> chineseNumMap = {
      '零': 0,
      '一': 1,
      '二': 2,
      '三': 3,
      '四': 4,
      '五': 5,
      '六': 6,
      '七': 7,
      '八': 8,
      '九': 9,
      '十': 10,
      '百': 100,
      '千': 1000,
      '万': 10000,
      '亿': 100000000,
      '壹': 1,
      '贰': 2,
      '叁': 3,
      '肆': 4,
      '伍': 5,
      '陆': 6,
      '柒': 7,
      '捌': 8,
      '玖': 9,
      '拾': 10,
      '佰': 100,
      '仟': 1000,
    };

    try {
      if (chineseNumMap.containsKey(chineseNum)) {
        return chineseNumMap[chineseNum];
      }

      int result = 0;
      int temp = 0;
      int unit = 1;

      for (int i = chineseNum.length - 1; i >= 0; i--) {
        final char = chineseNum[i];
        final value = chineseNumMap[char];

        if (value == null) return null;

        if (value < 10) {
          temp = value;
        } else if (value == 10) {
          if (temp == 0) temp = 1;
          result += temp * value;
          temp = 0;
        } else {
          unit = value;
          if (temp > 0) {
            result += temp * unit;
            temp = 0;
          } else {
            result += unit;
          }
          unit = 1;
        }
      }

      result += temp * unit;
      return result;
    } catch (e) {
      return null;
    }
  }

  /// 正则替换（对应原项目 StringUtils.replaceWithRegex）
  ///
  /// @param text 原始文本
  /// @param pattern 正则表达式
  /// @param replacement 替换字符串
  /// @param timeout 超时时间（毫秒，Dart 中暂不实现）
  static String replaceWithRegex(
    String text,
    String pattern,
    String replacement, [
    int timeout = 3000,
  ]) {
    try {
      final regex = RegExp(pattern);
      return text.replaceAll(regex, replacement);
    } catch (e) {
      // 正则表达式错误，返回原文本
      return text;
    }
  }
}
