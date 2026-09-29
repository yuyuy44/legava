/// 编码工具类
/// 
/// 对应原项目: io.legado.app.utils.EncoderUtils
/// 
/// 提供escape、Base64编解码等功能
library;

import 'dart:convert' as convert;
import 'dart:convert';

/// Android Base64 flags 常量（对应 android.util.Base64）
/// 
/// 在 Dart 中仅用于 API 兼容性标记，dart:convert 的 base64 默认不添加换行
class Base64Flags {
  /// 默认值（0）
  static const int defaultFlag = 0;

  /// NO_WRAP：不添加换行符（Dart 中默认行为）
  static const int noWrap = 2;

  /// URL_SAFE：使用 URL 安全字符（- 和 _）
  static const int urlSafe = 8;
}

/// 编码工具
class EncoderUtils {
  /// JavaScript escape编码（对应原项目 `EncoderUtils.kt:11`）
  ///
  /// 将字符串转换为 %XX 或 %uXXXX 格式。
  ///
  /// **必须按 UTF-16 code unit 遍历，不能用 `runes`**：原项目是
  /// `for (char in src)`（Kotlin 的 `String` 迭代器给的是 `Char`，
  /// 即 UTF-16 码元），JS 的 `escape()` 同样按码元处理。改用 `runes`
  /// 会把非 BMP 字符（emoji、CJK 扩展 B 等）算成一个码位：
  ///
  /// | 输入 | 原项目 / JS `escape` | 改前（`runes`） |
  /// |---|---|---|
  /// | 😀 | `%ud83d%ude00` | `%u1f600` |
  /// | 𠮟（U+20B9F） | `%ud842%udf9f` | `%u20b9f` |
  ///
  /// 其余规则：`[0-9A-Za-z]` 原样输出；码元 < 16 用 `%0` 前缀
  /// （如 `\t` -> `%09`）、< 256 用 `%`、>= 256 用 `%u`；十六进制小写、不补零。
  ///
  /// [src] 源字符串
  ///
  /// 返回: escape编码后的字符串
  static String escape(String src) {
    final tmp = StringBuffer();

    for (final char in src.codeUnits) {
      // 字母和数字不编码
      if ((char >= 48 && char <= 57) || // 0-9
          (char >= 65 && char <= 90) || // A-Z
          (char >= 97 && char <= 122)) { // a-z
        tmp.writeCharCode(char);
        continue;
      }

      final prefix = char < 16 ? '%0' : (char < 256 ? '%' : '%u');

      tmp.write(prefix);
      tmp.write(char.toRadixString(16));
    }

    return tmp.toString();
  }
  
  /// Base64解码为字符串
  /// 
  /// 对应原项目: base64Decode(str, flags = Base64.DEFAULT)
  /// 
  /// [str] Base64字符串
  /// [flags] Android Base64 flags（仅做兼容标记，Dart 中无效）
  /// 
  /// 返回: 解码后的字符串
  static String base64Decode(String str, {int flags = Base64Flags.defaultFlag}) {
    try {
      // flags 参数仅用于 API 兼容性，dart:convert 的 base64Decode 不支持 flags
      // 原项目使用 android.util.Base64.decode(str, flags)
      final bytes = convert.base64Decode(str);
      return utf8.decode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64编码字符串
  /// 
  /// 对应原项目: base64Encode(str, flags = Base64.NO_WRAP)
  /// 
  /// [str] 源字符串
  /// [noWrap] 是否不添加换行符（对应 Android Base64.NO_WRAP）
  /// 
  /// 返回: Base64编码后的字符串
  static String base64Encode(String str, {bool noWrap = false}) {
    try {
      final bytes = utf8.encode(str);
      // dart:convert 的 base64Encode 默认就不添加换行，noWrap 参数仅用于 API 兼容性
      // 原项目使用 Base64.encodeToString(str.toByteArray(), flags)
      return convert.base64Encode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64编码字节数组
  /// 
  /// 对应原项目: base64Encode(bytes, flags = Base64.NO_WRAP)
  /// 
  /// [bytes] 字节数组
  /// [noWrap] 是否不添加换行符（对应 Android Base64.NO_WRAP）
  /// 
  /// 返回: Base64编码后的字符串
  static String base64EncodeBytes(List<int> bytes, {bool noWrap = false}) {
    try {
      // dart:convert 的 base64Encode 默认就不添加换行，noWrap 参数仅用于 API 兼容性
      return convert.base64Encode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64解码为字节数组
  /// 
  /// 对应原项目: base64DecodeToByteArray(str, flags = Base64.DEFAULT)
  /// 
  /// [str] Base64字符串
  /// [flags] Android Base64 flags（仅做兼容标记，Dart 中无效）
  /// 
  /// 返回: 解码后的字节数组
  static List<int> base64DecodeToBytes(
    String str, {
    int flags = Base64Flags.defaultFlag,
  }) {
    try {
      // flags 参数仅用于 API 兼容性，dart:convert 的 base64Decode 不支持 flags
      return convert.base64Decode(str);
    } catch (e) {
      return [];
    }
  }
}
