/// 背景适配器 - 对应原 Android 项目的 BgAdapter.kt
///
/// 原项目 BgAdapter 是一个 RecyclerView 适配器，接收 String 列表（assets/bg/ 目录下的
/// 图片文件名），通过 ImageLoader 加载并显示。
///
/// Flutter 中不需要适配器模式，此类作为背景图片文件名的数据提供者：
/// - 从 AssetManifest 加载 `assets/bg/` 目录下的所有图片文件名
/// - 对应原项目: `requireContext().assets.list("bg")?.let { adapter.setItems(it.toList()) }`
library;

import 'dart:convert';

import 'package:flutter/services.dart';

/// 背景图片适配器
///
/// 对应原项目 BgAdapter.kt：管理 `assets/bg/` 目录下的背景图片文件名列表。
class BgAdapter {
  /// Assets 背景图片目录前缀（对应原项目 `assets/bg/`）
  static const String _bgAssetPrefix = 'assets/bg/';

  /// 已加载的背景图片文件名列表（对应原项目 adapter 的 items: `List<String>`）
  final List<String> _bgFileNames = [];

  /// 获取背景图片文件名列表（不可变视图）
  List<String> get bgFileNames => List.unmodifiable(_bgFileNames);

  /// 是否已加载
  bool _loaded = false;

  /// 从 AssetManifest 加载 `assets/bg/` 目录下的所有图片文件名
  ///
  /// 对应原项目 BgTextConfigDialog.kt Line 161-163:
  /// ```kotlin
  /// requireContext().assets.list("bg")?.let {
  ///     adapter.setItems(it.toList())
  /// }
  /// ```
  ///
  /// **Flutter 适配说明**: Flutter 没有直接列出 assets 目录的 API，
  /// 需要通过 `AssetManifest.json` 解析获取。
  Future<void> loadAssetBackgrounds() async {
    if (_loaded) return;

    try {
      final manifestJson = await rootBundle.loadString('AssetManifest.json');
      final manifest = jsonDecode(manifestJson) as Map<String, dynamic>;

      _bgFileNames.clear();
      for (final key in manifest.keys) {
        if (key.startsWith(_bgAssetPrefix)) {
          // 提取文件名（对应原项目 assets.list("bg") 返回的文件名）
          final fileName = key.substring(_bgAssetPrefix.length);
          if (fileName.isNotEmpty && !_fileNameIsHidden(fileName)) {
            _bgFileNames.add(fileName);
          }
        }
      }

      _loaded = true;
    } catch (_) {
      // 加载失败时保持空列表
      _loaded = true;
    }
  }

  /// 判断是否为隐藏文件（以 . 开头）
  bool _fileNameIsHidden(String fileName) {
    return fileName.startsWith('.');
  }

  /// 获取 Assets 图片完整路径
  ///
  /// 对应原项目 BgAdapter.kt Line 30:
  /// ```kotlin
  /// context.assets.open("bg${File.separator}$item").readBytes()
  /// ```
  ///
  /// 返回: `assets/bg/文件名`
  static String getAssetPath(String fileName) {
    return '$_bgAssetPrefix$fileName';
  }

  /// 获取不带扩展名的显示名称
  ///
  /// 对应原项目 BgAdapter.kt Line 35:
  /// ```kotlin
  /// tvName.text = item.substringBeforeLast(".")
  /// ```
  static String getDisplayName(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex > 0) {
      return fileName.substring(0, dotIndex);
    }
    return fileName;
  }
}
