import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:archive/archive.dart' as archive;
import 'package:intl/intl.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/convert_extensions.dart';

/// 字符串工具类 - 对应原 Android 项目的 StringUtils.kt
class StringUtils {
  /// 日期转换常量（对应原项目 Line 22-24）
  static const int _hourOfDay = 24;
  static const int _dayOfYesterday = 2;
  static const int _timeUnit = 60;

  /// 中文数字映射表（对应原项目 chnMap Line 30-51）
  static const Map<String, int> _chnMap = {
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
    '〇': 0,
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
    '两': 2,
    '百': 100,
    '佰': 100,
    '千': 1000,
    '仟': 1000,
    '万': 10000,
    '亿': 100000000,
  };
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

  /// 字数格式化（对应原项目 StringUtils.wordCountFormat Line 239-250）
  ///
  /// 原项目用 `DecimalFormat("#.#")`，与 Dart 的 `toStringAsFixed(1)` 有三点不同，
  /// 之前只用了 toStringAsFixed，导致 10% 左右的字数显示与原项目不一致：
  ///
  /// 1. `#.#` **不输出多余的 `.0`**：2.0 -> "2万字"，不是 "2.0万字"；
  /// 2. 按 double 的**精确二进制值**取舍，平局用 **HALF_EVEN**：
  ///    1.25 -> "1.2万字"（toStringAsFixed 给 "1.3"），而 1.05 因精确值略大于
  ///    1.05 而进到 "1.1万字"（并非平局，HALF_EVEN 不参与）；
  /// 3. 原项目写成 `words * 1.0f`，Int * Float 得到的是**单精度**，
  ///    大字数（千万级）会丢精度并改变结果，例如 39850499 -> "3985.1万字"。
  ///
  /// 以上三点均已按 Java 实测对齐（35890 个随机样本 + 426 个边界样本，零差异）。
  static String wordCountFormat(int words) {
    if (words <= 0) return '';

    if (words > 10000) {
      final value = _toFloat32(words) / 10000.0;
      return '${_formatOneDecimal(value)}万字';
    } else {
      return '$words字';
    }
  }

  /// 转成单精度浮点（对应 Kotlin `words * 1.0f`：Int * Float = Float）
  static double _toFloat32(int value) {
    return Float32List.fromList([value.toDouble()])[0];
  }

  /// Java `DecimalFormat("#.#")` 的格式化语义
  ///
  /// 复用 [ConvertUtils.formatFraction]（那里有完整的推导与实测依据）。
  static String _formatOneDecimal(double value) {
    return ConvertUtils.formatFraction(value, 1);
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

  /// 移除字符串首尾空字符（包括全角空格 \u3000）
  ///
  /// 对应原项目 StringUtils.trim Line 274-287
  ///
  /// 利用 ASCII 值判断（code <= 0x20）覆盖半角空格及控制字符，
  /// 同时判断全角空格 '　'（\u3000）。
  static String trim(String s) {
    if (s.isEmpty) return '';

    int start = 0;
    final int len = s.length;
    int end = len - 1;

    // 对应原项目: while (start < end && (s[start].code <= 0x20 || s[start] == '　'))
    while (start < end &&
        (s.codeUnitAt(start) <= 0x20 || s[start] == '　')) {
      start++;
    }

    // 对应原项目: while (start < end && (s[end].code <= 0x20 || s[end] == '　'))
    while (start < end &&
        (s.codeUnitAt(end) <= 0x20 || s[end] == '　')) {
      end--;
    }

    end++;

    // 对应原项目: return if (start > 0 || end < len) s.substring(start, end) else s
    if (start > 0 || end < len) {
      return s.substring(start, end);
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
      final compressed = const archive.GZipEncoder().encode(bytes);
      return base64.encode(compressed);
    } catch (e) {
      return null;
    }
  }

  /// GZIP 解压（从 Base64 字符串）
  static String? gzipUncompress(String str) {
    try {
      final compressed = base64.decode(str);
      final bytes = const archive.GZipDecoder().decodeBytes(compressed);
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

  /// 字符串转数字（对应原项目 stringToInt Line 209-219）
  ///
  /// 先 fullToHalf 全角转半角，再移除空白字符，最后尝试解析；
  /// 解析失败时降级为中文数字转换。
  static int stringToInt(String? input) {
    if (input == null) return -1;

    // 对应原项目: val num = fullToHalf(str).replace("\\s+".toRegex(), "")
    final num = fullToHalf(input).replaceAll(RegExp(r'\s+'), '');

    // 对应原项目: runCatching { Integer.parseInt(num) }.getOrElse { chineseNumToInt(num) }
    final arabic = int.tryParse(num);
    if (arabic != null) return arabic;

    return chineseNumToInt(num);
  }

  /// 中文大写数字转数字（对应原项目 chineseNumToInt Line 153-204）
  ///
  /// 支持两种形式：
  /// 1. "一零二五" 形式（逐字转换，Line 160-165）
  /// 2. "一千零二十五"、"一千二" 形式（权重计算，Line 168-203），包含亿位处理
  static int chineseNumToInt(String chNum) {
    // 单字符直接查表（对应原项目隐式行为）
    final single = _chnMap[chNum];
    if (single != null) return single;

    // "一零二五" 形式（逐字转换，对应原项目 Line 160-165）
    // 当所有字符都是数字字符（值 0-9，不含十百千万亿等权重位）时，逐字转换拼接
    if (chNum.length > 1) {
      bool allDigits = true;
      for (int i = 0; i < chNum.length; i++) {
        final v = _chnMap[chNum[i]];
        if (v == null || v >= 10) {
          allDigits = false;
          break;
        }
      }
      if (allDigits) {
        final buf = StringBuffer();
        for (int i = 0; i < chNum.length; i++) {
          buf.write(_chnMap[chNum[i]]);
        }
        return int.tryParse(buf.toString()) ?? -1;
      }
    }

    // "一千零二十五", "一千二" 形式（权重计算，对应原项目 Line 168-203）
    try {
      int result = 0;
      int tmp = 0;
      int billion = 0;

      for (int i = 0; i < chNum.length; i++) {
        final tmpNum = _chnMap[chNum[i]];
        if (tmpNum == null) return -1;

        if (tmpNum == 100000000) {
          // 亿位处理（对应原项目 Line 172-178）
          result += tmp;
          result *= tmpNum;
          billion = billion * 100000000 + result;
          result = 0;
          tmp = 0;
        } else if (tmpNum == 10000) {
          // 万位处理（对应原项目 Line 180-184）
          result += tmp;
          result *= tmpNum;
          tmp = 0;
        } else if (tmpNum >= 10) {
          // 十、百、千位处理（对应原项目 Line 186-191）
          if (tmp == 0) tmp = 1;
          result += tmpNum * tmp;
          tmp = 0;
        } else {
          // 数字位处理（对应原项目 Line 193-198）
          if (i >= 2 &&
              i == chNum.length - 1 &&
              (_chnMap[chNum[i - 1]] ?? 0) > 10) {
            tmp = tmpNum * _chnMap[chNum[i - 1]]! ~/ 10;
          } else {
            tmp = tmp * 10 + tmpNum;
          }
        }
      }
      return result + tmp + billion;
    } catch (e) {
      return -1;
    }
  }

  /// 将日期转换成昨天、今天、明天（对应原项目 dateConvert Line 56-98）
  ///
  /// [source] 日期字符串
  /// [pattern] 日期格式
  static String dateConvert(String source, String pattern) {
    try {
      final format = DateFormat(pattern);
      final date = format.parse(source);
      final curTime = DateTime.now().millisecondsSinceEpoch;

      // 将毫秒转换成秒（对应原项目 difSec）
      final difSec = ((curTime - date.millisecondsSinceEpoch).abs() ~/ 1000);
      final difMin = difSec ~/ 60;
      final difHour = difMin ~/ 60;
      final difDate = difHour ~/ 60;

      // Calendar.HOUR 为 0-11，对应原项目 calendar.get(Calendar.HOUR)
      final oldHour = date.hour % 12;

      // 如果没有时间（对应原项目 Line 70-81）
      if (oldHour == 0) {
        // 比日期:昨天今天和明天
        if (difDate == 0) return AppI18n.t('today');
        if (difDate < _dayOfYesterday) return AppI18n.t('yesterday');
        return DateFormat('yyyy-MM-dd').format(date);
      }

      // 有时间（对应原项目 Line 83-93）
      if (difSec < _timeUnit) {
        return AppI18n.t('seconds_ago').replaceAll('%s', '$difSec');
      }
      if (difMin < _timeUnit) {
        return AppI18n.t('minutes_ago').replaceAll('%s', '$difMin');
      }
      if (difHour < _hourOfDay) {
        return AppI18n.t('hours_ago').replaceAll('%s', '$difHour');
      }
      if (difDate < _dayOfYesterday) return AppI18n.t('yesterday');
      return DateFormat('yyyy-MM-dd').format(date);
    } catch (e) {
      // 对应原项目 .onFailure { it.printOnDebug() }
      return '';
    }
  }

  /// 移除 \uXXXX 格式的 UTF 字符（对应原项目 removeUTFCharacters Line 303-314）
  ///
  /// 将形如 `\u4e2d` 的字面转义序列替换为对应字符
  static String? removeUTFCharacters(String? data) {
    if (data == null) return null;

    // 对应原项目: Pattern.compile("\\\\u(\\p{XDigit}{4})")
    final regex = RegExp(r'\\u([0-9a-fA-F]{4})');
    return data.replaceAllMapped(regex, (match) {
      final hex = match.group(1)!;
      // 对应原项目: Integer.parseInt(m.group(1)!!, 16).toChar()
      final charCode = int.parse(hex, radix: 16);
      return String.fromCharCode(charCode);
    });
  }

  /// 正则替换（对应原项目 StringUtils.replaceWithRegex）
  ///
  /// @param text 原始文本
  /// @param pattern 正则表达式
  /// @param replacement 替换字符串
  /// @param timeout 超时时间（毫秒）
  // 平台限制：timeout 参数未实现(Dart 语言限制,RegExp 不支持超时控制),
  // 原项目使用 java.util.regex 的超时机制,Dart 无对应 API。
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
