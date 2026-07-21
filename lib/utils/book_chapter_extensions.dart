/// BookChapter 扩展方法
///
/// 对应原 Android 项目: io/legado/app/utils/BookChapterExtensions.kt
///
/// 提供 BookChapter 的字符串驻留优化方法
library;

import 'package:legava_flutter/data/entities/book_chapter.dart';

/// BookChapter 扩展方法
extension BookChapterExtensions on BookChapter {
  /// 字符串驻留优化（对应原项目 internString）
  ///
  /// 在 JVM 中，String.intern() 将字符串放入字符串池以减少内存占用。
  /// Dart 中字符串本身是不可变且共享的，此方法保留为空实现以保持 API 兼容性。
  void internString() {
    // Dart 中字符串是不可变且自动共享的，无需手动驻留
    // 保留此方法以对齐原项目 API
  }
}
