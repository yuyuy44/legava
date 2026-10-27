/// 二维码工具类 - 对应原 Android 项目的 QRCodeUtils.kt
/// 注意：Flutter 中生成二维码建议使用 pretty_qr_code 包（高度可定制，活跃维护）
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pretty_qr_code/pretty_qr_code.dart';

import 'qr_image_decoder.dart'; // 纯 Dart 二维码解码（三端）

class QRCodeUtils {
  /// 从图片文件解析二维码（对应原项目 HandleFileContract.IMAGE + QRCodeUtils.parseCodeResult）
  ///
  /// 三端统一：先用纯 Dart 的 `zxing2` 解码（不依赖任何原生插件），
  /// 移动端再兜底用 `mobile_scanner.analyzeImage`（对某些畸形码更宽容）。
  ///
  /// @param imagePath 图片文件路径
  /// @return 解析出的二维码字符串，如果解析失败返回 null
  static Future<String?> parseCodeFromFile(String imagePath) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();

      // ① 纯 Dart 解码：Windows / macOS / Linux / Android / iOS 都可用
      final pureDart = decodeQrFromImageBytes(bytes);
      if (pureDart != null && pureDart.isNotEmpty) return pureDart;

      // ② 移动端兜底：mobile_scanner 只实现 Android / iOS，
      //    其它平台调用会抛 MissingPluginException，故先判平台
      if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return null;
      final controller = MobileScannerController();
      try {
        final result = await controller.analyzeImage(imagePath);
        final barcodes = result?.barcodes;
        if (barcodes != null && barcodes.isNotEmpty) {
          final raw = barcodes.first.rawValue;
          if (raw != null && raw.isNotEmpty) return raw;
        }
        return null;
      } finally {
        await controller.dispose();
      }
    } catch (e) {
      return null;
    }
  }

  /// 生成二维码图片字节数据（对应原项目 QRCodeUtils.createQRCode Line 45-108）
  ///
  /// @param content 二维码的内容
  /// @param size 二维码的尺寸（宽高相等，默认 512）
  /// @param errorCorrectionLevel 容错级别：0=L(7%), 1=M(15%), 2=Q(25%), 3=H(30%)
  /// @return PNG 格式的字节数据，如果生成失败返回 null
  ///
  /// 示例：
  /// ```dart
  /// // 生成二维码并保存为文件
  /// final bytes = await QRCodeUtils.createQRCode(
  ///   'https://example.com',
  ///   size: 512,
  ///   errorCorrectionLevel: 3, // H
  /// );
  ///
  /// if (bytes != null) {
  ///   final file = File('qr_code.png');
  ///   await file.writeAsBytes(bytes);
  /// }
  /// ```
  static Future<Uint8List?> createQRCode(
    String content, {
    int size = 512,
    int errorCorrectionLevel = 3, // H (最高容错率)
  }) async {
    try {
      // 创建 QR Code（对应原项目 Line 82-83）
      final qrCode = QrCode.fromData(
        data: content,
        errorCorrectLevel: _getErrorCorrectionLevel(errorCorrectionLevel),
      );

      // 生成 QR Image（对应原项目 Line 98-99）
      final qrImage = QrImage(qrCode);

      // 转换为 PNG 字节数据（对应原项目 Line 98-103）
      // toImageAsBytes 返回 ByteData?
      final byteData = await qrImage.toImageAsBytes(size: size);

      if (byteData == null) {
        return null;
      }

      // 将 ByteData 转换为 Uint8List
      return byteData.buffer.asUint8List();
    } catch (e) {
      return null;
    }
  }

  /// 将容错级别整数转换为 QrErrorCorrectLevel
  static int _getErrorCorrectionLevel(int level) {
    // QrErrorCorrectLevel 是 int 类型：L=1, M=0, Q=3, H=2
    switch (level) {
      case 0:
        return 1; // L - 7%
      case 1:
        return 0; // M - 15%
      case 2:
        return 3; // Q - 25%
      case 3:
      default:
        return 2; // H - 30%
    }
  }

  /// 生成二维码数据（需要配合 pretty_qr_code 包使用）
  ///
  /// 示例：
  /// ```dart
  /// import 'package:pretty_qr_code/pretty_qr_code.dart';
  ///
  /// PrettyQrView.data(
  ///   data: QRCodeUtils.generateQRData('https://example.com'),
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
    final emailMatch = RegExp(
      r'EMAIL[^\n\r]*:([^\n\r]*)',
    ).firstMatch(vcardString);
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

    // 自动选择（pretty_qr_code 会自动选择合适的版本）
    return -1;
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
