
/// 二维码工具类 - 对应原 Android 项目的 QRCodeUtils.kt
/// 注意：Flutter 中生成二维码建议使用 qr_flutter 包
class QRCodeUtils {
  /// 生成二维码数据（需要配合 qr_flutter 包使用）
  /// 
  /// 示例：
  /// ```dart
  /// import 'package:qr_flutter/qr_flutter.dart';
  /// 
  /// QrImageView(
  ///   data: QRCodeUtils.generateQRData('https://example.com'),
  ///   version: QrVersions.auto,
  ///   size: 200.0,
  /// )
  /// ```
  static String generateQRData(String content) {
    return content;
  }

  /// 验证二维码内容格式
  static bool isValidQRContent(String content) {
    if (content.isEmpty) return false;
    
    // 检查是否为 URL
    if (_isUrl(content)) return true;
    
    // 检查是否为纯文本（限制长度）
    if (content.length <= 2953) return true; // QR Code 最大容量
    
    return false;
  }

  /// 判断是否为 URL
  static bool _isUrl(String text) {
    try {
      final uri = Uri.parse(text);
      return uri.isAbsolute && 
             (uri.scheme == 'http' || 
              uri.scheme == 'https' || 
              uri.scheme == 'ftp');
    } catch (e) {
      return false;
    }
  }

  /// 解析二维码类型
  static String detectQRType(String content) {
    if (_isUrl(content)) return 'URL';
    if (_isEmail(content)) return 'EMAIL';
    if (_isPhone(content)) return 'PHONE';
    if (_isSMS(content)) return 'SMS';
    if (_isWiFi(content)) return 'WIFI';
    if (_isVCard(content)) return 'VCARD';
    if (_isGeo(content)) return 'GEO';
    
    return 'TEXT';
  }

  /// 判断是否为邮箱
  static bool _isEmail(String text) {
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return emailRegex.hasMatch(text);
  }

  /// 判断是否为电话号码
  static bool _isPhone(String text) {
    final phoneRegex = RegExp(r'^\+?[\d\s\-()]{7,15}$');
    return phoneRegex.hasMatch(text);
  }

  /// 判断是否为短信
  static bool _isSMS(String text) {
    return text.startsWith('SMSTO:') || text.startsWith('sms:');
  }

  /// 判断是否为 WiFi 配置
  static bool _isWiFi(String text) {
    return text.startsWith('WIFI:');
  }

  /// 判断是否为 vCard
  static bool _isVCard(String text) {
    return text.startsWith('BEGIN:VCARD');
  }

  /// 判断是否为地理位置
  static bool _isGeo(String text) {
    return text.startsWith('geo:');
  }

  /// 从 WiFi 二维码字符串中提取信息
  static Map<String, String>? parseWiFiQR(String wifiString) {
    if (!wifiString.startsWith('WIFI:')) return null;
    
    final result = <String, String>{};
    
    // 解析 S:SSID
    final ssidMatch = RegExp(r'S:([^;]*)').firstMatch(wifiString);
    if (ssidMatch != null) {
      result['ssid'] = ssidMatch.group(1) ?? '';
    }
    
    // 解析 T:TYPE
    final typeMatch = RegExp(r'T:([^;]*)').firstMatch(wifiString);
    if (typeMatch != null) {
      result['type'] = typeMatch.group(1) ?? 'nopass';
    }
    
    // 解析 P:PASSWORD
    final passMatch = RegExp(r'P:([^;]*)').firstMatch(wifiString);
    if (passMatch != null) {
      result['password'] = passMatch.group(1) ?? '';
    }
    
    return result.isNotEmpty ? result : null;
  }

  /// 生成 WiFi 二维码字符串
  static String generateWiFiQR({
    required String ssid,
    required String password,
    String type = 'WPA',
    bool hidden = false,
  }) {
    return 'WIFI:T:$type;S:$ssid;P:$password;H:${hidden ? "true" : "false"};;';
  }

  /// 从 vCard 二维码字符串中提取联系人信息
  static Map<String, String>? parseVCardQR(String vcardString) {
    if (!vcardString.startsWith('BEGIN:VCARD')) return null;
    
    final result = <String, String>{};
    
    // 解析姓名
    final nameMatch = RegExp(r'FN:([^\n\r]*)').firstMatch(vcardString);
    if (nameMatch != null) {
      result['name'] = nameMatch.group(1) ?? '';
    }
    
    // 解析电话
    final telMatch = RegExp(r'TEL[^\n\r]*:([^\n\r]*)').firstMatch(vcardString);
    if (telMatch != null) {
      result['phone'] = telMatch.group(1) ?? '';
    }
    
    // 解析邮箱
    final emailMatch = RegExp(r'EMAIL[^\n\r]*:([^\n\r]*)').firstMatch(vcardString);
    if (emailMatch != null) {
      result['email'] = emailMatch.group(1) ?? '';
    }
    
    return result.isNotEmpty ? result : null;
  }

  /// 生成 vCard 二维码字符串
  static String generateVCardQR({
    required String name,
    String? phone,
    String? email,
    String? organization,
    String? title,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('BEGIN:VCARD');
    buffer.writeln('VERSION:3.0');
    buffer.writeln('FN:$name');
    
    if (phone != null) {
      buffer.writeln('TEL:$phone');
    }
    if (email != null) {
      buffer.writeln('EMAIL:$email');
    }
    if (organization != null) {
      buffer.writeln('ORG:$organization');
    }
    if (title != null) {
      buffer.writeln('TITLE:$title');
    }
    
    buffer.writeln('END:VCARD');
    return buffer.toString();
  }

  /// 计算二维码版本（根据内容长度）
  static int calculateQRVersion(String content) {
    final length = content.length;
    
    if (length <= 25) return 1;
    if (length <= 47) return 2;
    if (length <= 77) return 3;
    if (length <= 114) return 4;
    if (length <= 154) return 5;
    if (length <= 202) return 6;
    if (length <= 255) return 7;
    if (length <= 314) return 8;
    if (length <= 379) return 9;
    if (length <= 448) return 10;
    
    // 自动选择
    return -1; // QrVersions.auto
  }

  /// 获取推荐的纠错级别
  static String getRecommendedErrorCorrection(String content) {
    final length = content.length;
    
    if (length < 100) return 'H'; // High - 30%
    if (length < 500) return 'Q'; // Quartile - 25%
    if (length < 1000) return 'M'; // Medium - 15%
    
    return 'L'; // Low - 7%
  }
}
