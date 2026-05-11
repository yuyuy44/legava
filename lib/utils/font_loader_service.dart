/// 字体加载服务 - 对应原项目的字体加载功能
///
/// 使用 Flutter 的 loadFontFromList API 实现运行时动态加载字体文件
///
/// 功能：
/// - 从文件路径加载自定义字体
/// - 缓存已加载的字体
/// - 提供字体家族名称映射
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:path/path.dart' as path;

/// 字体加载服务（单例）
class FontLoaderService {
  static final FontLoaderService _instance = FontLoaderService._internal();

  factory FontLoaderService() => _instance;

  FontLoaderService._internal();

  /// 字体缓存：字体路径 -> 字体家族名称
  final Map<String, String> _fontCache = {};

  /// 加载自定义字体文件
  ///
  /// [fontPath] 字体文件的绝对路径
  ///
  /// 返回: 字体家族名称，如果加载失败则返回 null
  Future<String?> loadFont(String fontPath) async {
    try {
      // 检查是否已缓存
      if (_fontCache.containsKey(fontPath)) {
        return _fontCache[fontPath];
      }

      // 检查文件是否存在
      final file = File(fontPath);
      if (!await file.exists()) {
        print('[FontLoader] 字体文件不存在: $fontPath');
        return null;
      }

      // 生成字体家族名称（使用文件名的哈希值避免冲突）
      final fontFamily =
          'CustomFont_${path.basenameWithoutExtension(fontPath)}';

      // 读取字体文件
      final bytes = await file.readAsBytes();

      // 使用 Flutter 的 loadFontFromList 加载字体
      // 对应原项目 Typeface.Builder().build()
      await ui.loadFontFromList(
        Uint8List.fromList(bytes),
        fontFamily: fontFamily,
      );

      // 缓存字体家族名称
      _fontCache[fontPath] = fontFamily;

      print('[FontLoader] 成功加载字体: $fontPath -> $fontFamily');
      return fontFamily;
    } catch (e) {
      print('[FontLoader] 加载字体失败: $fontPath, 错误: $e');
      return null;
    }
  }

  /// 获取字体家族名称
  ///
  /// [fontPath] 字体文件的绝对路径
  ///
  /// 返回: 字体家族名称，如果未加载则返回 null
  String? getFontFamily(String fontPath) {
    return _fontCache[fontPath];
  }

  /// 清除字体缓存
  void clearCache() {
    _fontCache.clear();
    print('[FontLoader] 字体缓存已清除');
  }

  /// 获取缓存的字体数量
  int get cacheSize => _fontCache.length;
}
