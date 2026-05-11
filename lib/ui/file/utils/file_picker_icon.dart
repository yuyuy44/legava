/// 文件选择器图标工具 - 对应原 Android 项目的 FilePickerIcon.java
///
/// TODO：原项目使用 PNG 图片的字节数组，这里简化为使用系统图标
/// 如需完全对齐，可将原项目的 byte 数组转换为 base64 编码后使用
library;

import 'package:flutter/material.dart';

/// 文件选择器图标工具类
class FilePickerIcon {
  /// 获取文件图标
  static IconData getFile() {
    return Icons.insert_drive_file;
  }

  /// 获取文件夹图标
  static IconData getFolder() {
    return Icons.folder;
  }

  /// 获取主页图标
  static IconData getHome() {
    return Icons.home;
  }

  /// 获取上级目录图标
  static IconData getUpDir() {
    return Icons.arrow_upward;
  }

  /// 获取箭头图标
  static IconData getArrow() {
    return Icons.chevron_right;
  }
}
