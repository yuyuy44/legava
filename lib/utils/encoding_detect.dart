import 'dart:convert'; // latin1
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_charset_detector/flutter_charset_detector.dart';

import 'encoding_rust.dart'; // RustEncoding（chardetng，三端同一份）

/// 编码检测工具类 - 对应原项目的 EncodingDetect.kt
///
/// 探测优先走 Rust（`chardetng`，Firefox 在用的探测器），保证 Android/iOS/
/// Windows 使用同一套结果；原生库不可用时回落到 `flutter_charset_detector`。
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

  /// `<meta ...>` 标签
  static final RegExp _metaTagRegex = RegExp(
    r'<meta\b[^>]*>',
    caseSensitive: false,
  );

  /// 标签内的 charset=xxx（同时覆盖 `<meta charset="gbk">` 与
  /// `<meta http-equiv="Content-Type" content="text/html; charset=gb2312">`）
  static final RegExp _charsetInTagRegex = RegExp(
    r'''charset\s*=\s*["']?\s*([A-Za-z0-9_\-:.]+)''',
    caseSensitive: false,
  );

  /// XML 声明：`<?xml version="1.0" encoding="gbk"?>`
  static final RegExp _xmlEncodingRegex = RegExp(
    r'''<\?xml\b[^>]*encoding\s*=\s*["']([A-Za-z0-9_\-:.]+)''',
    caseSensitive: false,
  );

  /// 从 HTML 头部**同步**探测编码（只看 BOM / `<meta>` / `<?xml?>`）
  ///
  /// [StrResponse] 的正文解码是同步的，等不了 [getHtmlEncode] 里的异步统计
  /// 检测；而 GBK 站点几乎都会在 `<meta>` 里写明 charset（典型：
  /// `<meta http-equiv="Content-Type" content="text/html; charset=gb2312">`）。
  ///
  /// 识别不出返回 null，由调用方回退 UTF-8。
  static String? getHtmlEncodeSync(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    if (_hasBom(bytes, utf8Bom)) return 'UTF-8';
    if (_hasBom(bytes, utf16LeBom)) return 'UTF-16LE';
    if (_hasBom(bytes, utf16BeBom)) return 'UTF-16BE';

    // `<meta>` 必然在 `<head>` 里，扫开头 8KB 足够
    const scanLimit = 8192;
    final scanLength = bytes.length < scanLimit ? bytes.length : scanLimit;
    // latin1 是逐字节映射：即使不是合法 UTF-8 也不会抛异常/丢字节
    final head = latin1.decode(Uint8List.sublistView(bytes, 0, scanLength));

    final xml = _xmlEncodingRegex.firstMatch(head);
    if (xml != null) return xml.group(1);

    for (final meta in _metaTagRegex.allMatches(head)) {
      final match = _charsetInTagRegex.firstMatch(meta.group(0)!);
      if (match != null) return match.group(1);
    }

    // 没有 charset 声明时：
    // - 合法 UTF-8 → 返回 null，由调用方按 UTF-8 处理（别让探测器乱猜）；
    // - 否则做统计探测。GBK/Big5 站点漏写 meta 时，此前一律按 UTF-8 解码，
    //   整页都是乱码。
    final headBytes = Uint8List.sublistView(bytes, 0, scanLength);
    if (_isUtf8(headBytes)) return null;
    return RustEncoding.detect(headBytes);
  }

  /// 字节是否为合法 UTF-8（截断在多字节字符中间时会判否，影响可忽略）
  static bool _isUtf8(Uint8List bytes) {
    try {
      utf8.decode(bytes);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 检测字节数组的编码
  ///
  /// 对应原项目: EncodingDetect.getEncode(bytes: ByteArray)
  ///
  /// [bytes] 要检测的字节数组
  ///
  /// 返回: 检测到的编码名称（如 'UTF-8', 'GBK', 'BIG5' 等）
  static Future<String> getEncode(Uint8List bytes) async {
    if (bytes.isEmpty) return 'UTF-8';

    // BOM 是确定性的，优先于任何统计探测器（chardetng 不识别 UTF-16/32）
    final bomCharset = detectBom(bytes);
    if (bomCharset != null) return bomCharset;

    // Rust（chardetng）优先：三端同一份探测器，结果一致。
    // chardetng 注释明确建议只传前 8KB：传整块 512KB 既无精度收益，又让
    // FFI 分配/扫描放大 64 倍，iOS 上大文件导入时有 native 内存压力。
    final detected = RustEncoding.detect(
      bytes.length > 8192 ? Uint8List.sublistView(bytes, 0, 8192) : bytes,
    );
    if (detected != null) return detected;

    // 原生库不可用（单测 / 未构建 dll）：回落各平台自带的探测器
    try {
      final result = await CharsetDetector.autoDecode(bytes);
      return result.charset;
    } catch (e) {
      // 检测失败时返回默认值
      return 'UTF-8';
    }
  }

  /// 仅凭 BOM 同步判定编码；无 BOM 返回 null。
  ///
  /// 用于纠正已持久化的错误 charset：BOM 是文件自身的铁证，
  /// 优先级高于数据库里可能过期/误检的记录。
  static String? detectBom(Uint8List bytes) {
    if (_hasBom(bytes, utf32BeBom)) return 'UTF-32BE';
    if (_hasBom(bytes, utf32LeBom)) return 'UTF-32LE';
    if (_hasBom(bytes, utf16LeBom)) return 'UTF-16LE';
    if (_hasBom(bytes, utf16BeBom)) return 'UTF-16BE';
    if (_hasBom(bytes, utf8Bom)) return 'UTF-8';
    return null;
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
