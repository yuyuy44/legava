import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 文本字重转换器 - 对应原 Android 项目的 TextFontWeightConverter.kt
///
/// 提供字重值与 Flutter FontWeight 之间的转换功能
/// 实际配置由 ReadBookConfig 管理
class TextFontWeightConverter {
  /// 将字重值转换为 Flutter FontWeight（对应原项目 Line 33-40）
  ///
  /// Android 字重值：0=正常, 1=粗体, 2=细体
  /// Flutter FontWeight: normal, bold, w300
  static FontWeight toFlutterWeight(int weight) {
    switch (weight) {
      case 0:
        return FontWeight.normal; // 正常
      case 1:
        return FontWeight.bold; // 粗体
      case 2:
        return FontWeight.w300; // 细体
      default:
        return FontWeight.normal;
    }
  }

  /// 将 Flutter FontWeight 转换为整数值（对应原项目 Line 33-40）
  static int fromFlutterWeight(FontWeight weight) {
    if (weight == FontWeight.bold) {
      return 1; // 粗体
    } else if (weight == FontWeight.w300) {
      return 2; // 细体
    } else {
      return 0; // 正常
    }
  }

  /// 获取当前字重配置（对应原项目 ReadBookConfig.textBold）
  static int getCurrentWeight() {
    // 从配置中获取 textBold（对齐原项目 config 属性，根据 shareLayout 决定来源）
    return ReadBookConfig.instance.config.textBold;
  }

  /// 设置字重配置（对应原项目 ReadBookConfig.textBold = value）
  static void setCurrentWeight(int weight) {
    // 更新共享配置的 textBold
    if (ReadBookConfig.shareConfig != null) {
      ReadBookConfig.shareConfig!.textBold = weight;
    }
  }
}
