/// 编码工具类
/// 
/// 对应原项目: io.legado.app.utils.EncoderUtils
/// 
/// 提供escape、Base64编解码等功能
library;

import 'dart:convert' as convert;
import 'dart:convert';

/// 编码工具
class EncoderUtils {
  /// JavaScript escape编码
  /// 
  /// 将字符串转换为%XX或%uXXXX格式
  /// 
  /// [src] 源字符串
  /// 
  /// 返回: escape编码后的字符串
  static String escape(String src) {
    final tmp = StringBuffer();
    
    for (final char in src.runes) {
      // 字母和数字不编码
      if ((char >= 48 && char <= 57) ||  // 0-9
          (char >= 65 && char <= 90) ||  // A-Z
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
  /// [str] Base64字符串
  /// 
  /// 返回: 解码后的字符串
  static String base64Decode(String str) {
    try {
      final bytes = convert.base64Decode(str);
      return utf8.decode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64编码字符串
  /// 
  /// [str] 源字符串
  /// 
  /// 返回: Base64编码后的字符串
  static String base64Encode(String str) {
    try {
      final bytes = utf8.encode(str);
      return convert.base64Encode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64编码字节数组
  /// 
  /// [bytes] 字节数组
  /// 
  /// 返回: Base64编码后的字符串
  static String base64EncodeBytes(List<int> bytes) {
    try {
      return convert.base64Encode(bytes);
    } catch (e) {
      return '';
    }
  }
  
  /// Base64解码为字节数组
  /// 
  /// [str] Base64字符串
  /// 
  /// 返回: 解码后的字节数组
  static List<int> base64DecodeToBytes(String str) {
    try {
      return convert.base64Decode(str);
    } catch (e) {
      return [];
    }
  }
}
