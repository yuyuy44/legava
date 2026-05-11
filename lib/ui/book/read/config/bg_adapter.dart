import 'dart:io';

import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:path_provider/path_provider.dart';

/// 背景适配器 - 对应原 Android 项目的 BgAdapter.kt
///
/// 提供背景图片和颜色列表的管理功能
class BgAdapter {
  final List<Map<String, dynamic>> _backgrounds = [];

  List<Map<String, dynamic>> get backgrounds => List.unmodifiable(_backgrounds);

  /// 初始化默认背景（对应原项目 Line 10-17）
  Future<void> initDefaultBackgrounds() async {
    // 预设的背景颜色（对应原项目 assets/bg/ 目录中的图片）
    _backgrounds.addAll([
      {'type': 'color', 'value': 0xFFF5F5DC, 'name': '米黄色'},
      {'type': 'color', 'value': 0xFFE8DCC4, 'name': '浅棕色'},
      {'type': 'color', 'value': 0xFFC7EDCC, 'name': '绿色'},
      {'type': 'color', 'value': 0xFFD4E6F1, 'name': '蓝色'},
      {'type': 'color', 'value': 0xFFFFF9C4, 'name': '黄色'},
      {'type': 'color', 'value': 0xFFFCE4EC, 'name': '粉色'},
      {'type': 'color', 'value': 0xFFFFFFFF, 'name': '白色'},
      {'type': 'color', 'value': 0xFF000000, 'name': '夜间模式'},
    ]);

    // 加载自定义背景图片
    await _loadCustomBackgrounds();
  }

  /// 加载自定义背景图片（对应原项目 Line 28-33）
  Future<void> _loadCustomBackgrounds() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final bgDir = Directory('${dir.path}/bg');

      if (await bgDir.exists()) {
        final files = await bgDir.list().toList();
        for (final file in files) {
          if (file is File && _isImageFile(file.path)) {
            _backgrounds.add({
              'type': 'image',
              'path': file.path,
              'name': file.path.split('/').last.split('.').first,
            });
          }
        }
      }
    } catch (e) {
      // 忽略加载错误
    }
  }

  /// 判断是否为图片文件
  bool _isImageFile(String path) {
    final ext = path.toLowerCase().split('.').last;
    return ['jpg', 'jpeg', 'png', 'gif', 'webp'].contains(ext);
  }

  /// 获取背景（对应原项目 Line 21-24）
  Map<String, dynamic>? getBackground(int index) {
    if (index < 0 || index >= _backgrounds.length) return null;
    return _backgrounds[index];
  }

  /// 设置当前背景（对应原项目 Line 42-45）
  void setCurrentBackground(int index) {
    final bg = getBackground(index);
    if (bg == null) return;

    if (bg['type'] == 'color') {
      ReadBookConfig.instance.backgroundColor = bg['value'];
      ReadBookConfig.instance.backgroundImage = null; // 清除背景图片
    } else if (bg['type'] == 'image') {
      // 设置背景图片（对应原项目 ReadBookConfig.bg）
      ReadBookConfig.instance.backgroundImage = bg['path'];
    }

    ReadBookConfig.instance.save();
  }

  /// 添加自定义背景图片（对应原项目 Line 27-29）
  Future<void> addCustomBackground(String imagePath) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final bgDir = Directory('${dir.path}/bg');

      if (!await bgDir.exists()) {
        await bgDir.create(recursive: true);
      }

      final fileName = imagePath.split('/').last;
      final destPath = '${bgDir.path}/$fileName';

      await File(imagePath).copy(destPath);

      _backgrounds.add({
        'type': 'image',
        'path': destPath,
        'name': fileName.split('.').first,
      });
    } catch (e) {
      // 忽略添加错误
    }
  }

  /// 删除自定义背景图片
  Future<void> removeCustomBackground(int index) async {
    final bg = getBackground(index);
    if (bg == null || bg['type'] != 'image') return;

    try {
      final file = File(bg['path']);
      if (await file.exists()) {
        await file.delete();
      }
      _backgrounds.removeAt(index);
    } catch (e) {
      // 忽略删除错误
    }
  }
}
