/// iOS 系统「文件」App 文件夹关联（安全作用域书签）
///
/// TrollStore 侧载时 Files App 不会显示应用的 Documents 目录，
/// 因此改为让用户**选一次**「文件」App 中的文件夹，持久化安全作用域书签；
/// 之后内部文件管理器直接以该文件夹为根目录，与系统文件管理器看到同一份内容。
/// 目录权限在每次应用启动时重新解析书签获取，用户删除/移动该文件夹后自动失效。
library;

import 'dart:io';

import 'package:flutter/services.dart' show MethodChannel;

class LinkedFolder {
  LinkedFolder._();

  static const MethodChannel _channel = MethodChannel('legava/ios_folder_link');

  /// 解析已关联的文件夹（非 iOS 或未关联返回 null）
  static Future<Directory?> resolve() async {
    if (!Platform.isIOS) return null;
    try {
      final map = await _channel.invokeMethod<Map>('resolveFolder');
      final path = map?['path']?.toString();
      if (path == null || path.isEmpty) return null;
      final dir = Directory(path);
      return await dir.exists() ? dir : null;
    } catch (_) {
      return null;
    }
  }

  /// 弹出系统文件夹选择器；返回显示名，取消返回 null
  static Future<String?> pick() async {
    if (!Platform.isIOS) return null;
    try {
      final map = await _channel.invokeMethod<Map>('pickFolder');
      return map?['name']?.toString();
    } catch (_) {
      return null;
    }
  }

  /// 取消关联
  static Future<void> clear() async {
    if (!Platform.isIOS) return;
    try {
      await _channel.invokeMethod<bool>('clearFolder');
    } catch (_) {
      // 忽略清理失败
    }
  }
}
