/// 类型转换扩展方法
///
/// 对应原 Android 项目: io/legado/app/utils/ConvertExtensions.kt
///
/// 提供数据类型转换、单位转换等扩展功能。
/// 原项目中与 Android 平台强相关的部分（Bitmap、Drawable、dp/sp 转换）
/// 在 Flutter 中使用对应的 Flutter 实现方式替代。
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:charset/charset.dart' as charset;

/// 类型转换工具类 - 对应原 Android 项目的 ConvertUtils
class ConvertUtils {
  /// 存储单位常量
  static const int gb = 1073741824;
  static const int mb = 1048576;
  static const int kb = 1024;

  /// 将任意对象转换为 int
  ///
  /// 对应原项目 ConvertUtils.toInt(obj)
  ///
  /// 转换失败返回 -1
  static int toInt(dynamic obj) {
    if (obj == null) return -1;
    if (obj is int) return obj;
    if (obj is double) return obj.toInt();
    return int.tryParse(obj.toString()) ?? -1;
  }

  /// 将字节数组转换为 int（小端序）
  ///
  /// 对应原项目 ConvertUtils.toInt(bytes)
  static int toIntFromBytes(Uint8List bytes) {
    var result = 0;
    for (var i = 0; i < bytes.length; i++) {
      result += (bytes[i] & 0xFF) << (8 * i);
    }
    return result;
  }

  /// 将任意对象转换为 double
  ///
  /// 对应原项目 ConvertUtils.toFloat(obj)
  ///
  /// 转换失败返回 -1.0
  static double toFloat(dynamic obj) {
    if (obj == null) return -1.0;
    if (obj is double) return obj;
    if (obj is int) return obj.toDouble();
    return double.tryParse(obj.toString()) ?? -1.0;
  }

  /// 将对象数组用分隔符连接为字符串
  ///
  /// 对应原项目 ConvertUtils.toString(objects, tag)
  static String toStringWithSeparator(List<dynamic> objects, String separator) {
    final sb = StringBuffer();
    for (final obj in objects) {
      sb.write(obj);
      sb.write(separator);
    }
    return sb.toString();
  }

  /// 格式化文件大小
  ///
  /// 对应原项目 ConvertUtils.formatFileSize(length)
  ///
  /// 将字节数转换为人类可读的文件大小字符串
  static String formatFileSize(int length) {
    if (length <= 0) return '0';
    const units = ['b', 'kb', 'M', 'G', 'T'];
    // 计算单位级别：利用 log10 计算 1024^n
    final digitGroups = (log(length.toDouble()) / log(1024.0)).floor();
    // 计算 size/单位值
    final value = length / pow(1024.0, digitGroups);
    // 格式化为 #,##0.##
    final formatted = _formatNumber(value);
    return '$formatted ${units[digitGroups]}';
  }

  /// 将字节数组转换为字符串
  ///
  /// 对应原项目 ConvertExtensions.toString(inputStream, charset)
  /// 原项目使用 `InputStreamReader(is, charset)` 按指定字符集解码
  ///
  /// [bytes] 字节数组
  /// [encoding] 编码名称，默认为 'utf-8'，支持 UTF-8/GBK/GB2312/BIG5/Latin1
  static String bytesToString(Uint8List bytes, {String encoding = 'utf-8'}) {
    try {
      switch (encoding.toUpperCase()) {
        case 'UTF-8':
          return utf8.decode(bytes);
        case 'GBK':
        case 'GB2312':
          return charset.gbk.decode(bytes);
        case 'BIG5':
          // charset 包未提供 big5，回退到 UTF-8
          return utf8.decode(bytes, allowMalformed: true);
        case 'ISO-8859-1':
        case 'LATIN1':
          return latin1.decode(bytes);
        default:
          // 未知编码回退到 UTF-8
          return utf8.decode(bytes, allowMalformed: true);
      }
    } catch (_) {
      // 解码失败回退到允许 malformed 的 UTF-8
      return utf8.decode(bytes, allowMalformed: true);
    }
  }

  /// 格式化数字为 #,##0.## 格式
  static String _formatNumber(double value) {
    return _addThousandSeparator(formatFraction(value, 2));
  }

  /// Java `DecimalFormat` 的小数位格式化语义
  ///
  /// 原项目多处用 DecimalFormat（字数用 `"#.#"`，文件大小用 `"#,##0.##"`），
  /// 与 Dart 的 `toStringAsFixed` 有两点不同，之前只写 toStringAsFixed 会静默给错结果：
  ///
  /// 1. 按 double 的**精确二进制值**取舍，平局用 **HALF_EVEN**：
  ///    1.125 -> "1.12"（toStringAsFixed 给 "1.13"）；
  ///    而 1.05、1.115 这类值的 double 精确值略偏离开中点，不构成平局，
  ///    按最近值取舍即可（HALF_EVEN 不参与）。
  /// 2. 末尾多余的 0 不输出：2.0 -> "2"，不是 "2.0"。
  ///
  /// [maxFractionDigits] 最多保留的小数位数（对应 pattern 里 `#` 的个数）
  ///
  /// 平局的判定：平局必然是 `k / 2^(n+1)` 的形式，所以 `value * 2^(n+1)` 必须是
  /// **奇数整数**（乘 2 的幂在二进制浮点里精确无误差）。1 位小数的平局只有
  /// x.25 / x.75，2 位小数的平局只有 x.125 / x.375 等。
  static String formatFraction(double value, int maxFractionDigits) {
    final tieScale = pow(2, maxFractionDigits + 1).toDouble();
    final tieCheck = value * tieScale;
    final String fixed;
    if (tieCheck == tieCheck.roundToDouble() && tieCheck.abs() % 2 == 1) {
      // 恰好落在两个可表示值的正中间 -> DecimalFormat 默认 HALF_EVEN
      final scale = pow(10, maxFractionDigits).toDouble();
      final floor = (value * scale).floor();
      final rounded = floor.isEven ? floor : floor + 1;
      fixed = (rounded / scale).toStringAsFixed(maxFractionDigits);
    } else {
      fixed = value.toStringAsFixed(maxFractionDigits);
    }
    // 去掉末尾多余的 0 与随之空掉的小数点
    return fixed.contains('.')
        ? fixed.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')
        : fixed;
  }

  /// 添加千位分隔符
  static String _addThousandSeparator(String numStr) {
    final parts = numStr.split('.');
    final intPart = parts[0];
    final decPart = parts.length > 1 ? '.${parts[1]}' : '';

    final buffer = StringBuffer();
    final chars = intPart.split('');
    final len = chars.length;

    for (var i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(chars[i]);
    }

    return '$buffer$decPart';
  }
}

/// Int 扩展 - 十六进制字符串
///
/// 对应原项目 Int.hexString
extension IntConvertExtensions on int {
  /// 转换为十六进制字符串
  String get hexString => toRadixString(16);
}
