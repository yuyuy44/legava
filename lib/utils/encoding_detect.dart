import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_charset_detector/flutter_charset_detector.dart';

/// 编码检测工具类 - 对应原项目的 EncodingDetect.kt
///
/// 使用 flutter_charset_detector 提供高精度编码检测
/// 基于 Mozilla UniversalCharsetDetector 算法
class EncodingDetect {
  /// UTF-8 BOM
  static const List<int> utf8Bom = [0xEF, 0xBB, 0xBF];

  /// UTF-16 BE BOM
  static const List<int> utf16BeBom = [0xFE, 0xFF];

  /// UTF-16 LE BOM
  static const List<int> utf16LeBom = [0xFF, 0xFE];

  /// UTF-32 BE BOM
  static const List<int> utf32BeBom = [0x00, 0x00, 0xFE, 0xFF];

  /// UTF-32 LE BOM
  static const List<int> utf32LeBom = [0xFF, 0xFE, 0x00, 0x00];

  /// 检测字节数组的编码
  ///
  /// 对应原项目: EncodingDetect.getEncode(bytes: ByteArray)
  ///
  /// [bytes] 要检测的字节数组
  ///
  /// 返回: 检测到的编码名称（如 'UTF-8', 'GBK', 'BIG5' 等）
  static Future<String> getEncode(Uint8List bytes) async {
    if (bytes.isEmpty) return 'UTF-8';

    try {
      final result = await CharsetDetector.autoDecode(bytes);
      return result.charset;
    } catch (e) {
      // 检测失败时返回默认值
      return 'UTF-8';
    }
  }

  /// 检测HTML内容的编码
  ///
  /// 对应原项目: EncodingDetect.getHtmlEncode(bytes: ByteArray)
  ///
  /// 优先从<meta>标签提取charset，失败后使用自动检测
  ///
  /// [bytes] HTML内容的字节数组
  ///
  /// 返回: 检测到的编码名称
  static Future<String> getHtmlEncode(Uint8List bytes) async {
    try {
      // Step 1: 查找<head>标签
      final htmlContent = String.fromCharCodes(bytes);
      String? headContent;

      final headOpenIndex = htmlContent.indexOf('<head>');
      if (headOpenIndex != -1) {
        final headCloseIndex = htmlContent.indexOf('</head>', headOpenIndex);
        if (headCloseIndex != -1) {
          headContent = htmlContent.substring(
            headOpenIndex,
            headCloseIndex + '</head>'.length,
          );
        }
      }

      // 如果没有找到<head>标签，尝试使用正则表达式
      if (headContent == null || headContent.isEmpty) {
        final headMatch = RegExp(
          r'<head[^>]*>.*?</head>',
          caseSensitive: false,
          dotAll: true,
        ).firstMatch(htmlContent);

        if (headMatch != null) {
          headContent = headMatch.group(0);
        }
      }

      // Step 2: 解析<meta>标签提取charset
      if (headContent != null && headContent.isNotEmpty) {
        // 查找所有<meta>标签
        final metaTags = RegExp(
          r'<meta[^>]+>',
          caseSensitive: false,
        ).allMatches(headContent);

        for (final metaMatch in metaTags) {
          final metaTag = metaMatch.group(0)!;

          // 方法1: 检查 charset 属性
          final charsetMatch = RegExp(
            r"""charset\s*=\s*["']?([^"'\s>]+)""",
            caseSensitive: false,
          ).firstMatch(metaTag);

          if (charsetMatch != null && charsetMatch.group(1)!.isNotEmpty) {
            return charsetMatch.group(1)!.toUpperCase();
          }

          // 方法2: 检查 http-equiv="content-type"
          final httpEquivMatch = RegExp(
            r"""http-equiv\s*=\s*["']?content-type["']?""",
            caseSensitive: false,
          ).hasMatch(metaTag);

          if (httpEquivMatch) {
            // 提取 content 属性中的 charset
            final contentMatch = RegExp(
              r"""content\s*=\s*["']([^"']+)["']""",
              caseSensitive: false,
            ).firstMatch(metaTag);

            if (contentMatch != null) {
              final content = contentMatch.group(1)!;
              final charsetIndex = content.toLowerCase().indexOf('charset=');

              if (charsetIndex != -1) {
                final charset = content
                    .substring(charsetIndex + 'charset='.length)
                    .trim();
                if (charset.isNotEmpty) {
                  return charset.toUpperCase();
                }
              } else {
                // 尝试从分号后提取
                final semicolonIndex = content.indexOf(';');
                if (semicolonIndex != -1) {
                  final afterSemicolon = content
                      .substring(semicolonIndex + 1)
                      .trim();
                  if (afterSemicolon.isNotEmpty) {
                    return afterSemicolon.toUpperCase();
                  }
                }
              }
            }
          }
        }
      }

      // Step 3: 如果提取失败，使用自动检测
      return await getEncode(bytes);
    } catch (e) {
      // 发生异常时使用自动检测
      return await getEncode(bytes);
    }
  }

  /// 检测文件的编码（只读取前8000字节以提高性能）
  ///
  /// 对应原项目: EncodingDetect.getEncode(file: File)
  ///
  /// [filePath] 文件路径
  ///
  /// 返回: 检测到的编码名称
  static Future<String> getFileEncode(String filePath) async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return 'UTF-8';

      // 只读取前8000字节（与原项目一致）
      final raf = await file.open();
      final bytes = await raf.read(8000);
      await raf.close();

      return await getEncode(bytes);
    } catch (e) {
      return 'UTF-8';
    }
  }

  /// 检查是否有 BOM
  static bool _hasBom(Uint8List bytes, List<int> bom) {
    if (bytes.length < bom.length) return false;

    for (int i = 0; i < bom.length; i++) {
      if (bytes[i] != bom[i]) return false;
    }
    return true;
  }

  /// 移除 UTF-8 BOM
  static Uint8List removeUtf8Bom(Uint8List bytes) {
    if (_hasBom(bytes, utf8Bom)) {
      return bytes.sublist(3);
    }
    return bytes;
  }

  /// 添加 UTF-8 BOM
  static Uint8List addUtf8Bom(Uint8List bytes) {
    final result = Uint8List(bytes.length + 3);
    result[0] = 0xEF;
    result[1] = 0xBB;
    result[2] = 0xBF;
    result.setRange(3, result.length, bytes);
    return result;
  }

  /// 检查是否包含 BOM
  static bool hasBom(Uint8List bytes) {
    return _hasBom(bytes, utf8Bom) ||
        _hasBom(bytes, utf16BeBom) ||
        _hasBom(bytes, utf16LeBom) ||
        _hasBom(bytes, utf32BeBom) ||
        _hasBom(bytes, utf32LeBom);
  }
}
