/// 文件选择器图标工具 - 对应原 Android 项目的 FilePickerIcon.java
///
/// 说明：原项目使用 PNG 图片的字节数组（byte[]），通过 ConvertUtils.toDrawable() 转换为 Drawable。
/// Flutter 平台限制：需要使用 Image.memory() 显示字节数组图片，但调用处期望 IconData。
/// 因此采用系统图标作为替代方案，保持 API 一致性。
/// 如需完全对齐，需修改所有调用处使用 Image.memory() 而非 Icon()。
library;

import 'package:material_ui/material_ui.dart';

/// 文件选择器图标工具类
class FilePickerIcon {
  /// 获取文件图标（对应原项目 Line 11-13）
  static IconData getFile() {
    return Icons.insert_drive_file;
  }

  /// 获取文件夹图标（对应原项目 Line 15-17）
  static IconData getFolder() {
    return Icons.folder;
  }

  /// 获取主页图标（对应原项目 Line 19-21）
  static IconData getHome() {
    return Icons.home;
  }

  /// 获取上级目录图标（对应原项目 Line 23-25）
  static IconData getUpDir() {
    return Icons.arrow_upward;
  }

  /// 获取箭头图标（对应原项目 Line 27-29）
  static IconData getArrow() {
    return Icons.chevron_right;
  }
}
