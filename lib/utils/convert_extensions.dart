/// 类型转换扩展方法
///
/// 对应原 Android 项目: io/legado/app/utils/ConvertExtensions.kt
///
/// 提供数据类型转换、单位转换等扩展功能。
/// 原项目中与 Android 平台强相关的部分（Bitmap、Drawable、dp/sp 转换）
/// 在 Flutter 中使用对应的 Flutter 实现方式替代。
library;

import 'dart:math';
import 'dart:typed_data';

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

  /// 将 InputStream 转换为字符串
  ///
  /// 对应原项目 ConvertUtils.toString(inputStream, charset)
  ///
  /// [bytes] 字节数组
  /// [encoding] 编码名称，默认为 'utf-8'
  static String bytesToString(Uint8List bytes, {String encoding = 'utf-8'}) {
    // 简化实现：Dart 中主要使用 utf-8
    return String.fromCharCodes(bytes);
  }

  /// 格式化数字为 #,##0.## 格式
  static String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      // 整数值
      return _formatInteger(value.round());
    }
    // 保留最多两位小数
    final str = value.toStringAsFixed(2);
    // 移除末尾多余的零
    final trimmed = str.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    return _addThousandSeparator(trimmed);
  }

  /// 为整数添加千位分隔符
  static String _formatInteger(int value) {
    final str = value.toString();
    return _addThousandSeparator(str);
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
