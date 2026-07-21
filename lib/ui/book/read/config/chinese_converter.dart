import 'package:legava_flutter/utils/chinese_utils.dart'; // ChineseUtils

/// 中文转换器 - 对应原 Android 项目的 ChineseConverter.kt
///
/// 提供简繁体转换功能，实际转换逻辑由 ChineseUtils 提供
class ChineseConverter {
  /// 简体转繁体（对应原项目 Line 107-108）
  static String simplifyToTraditional(String text) {
    return ChineseUtils.s2t(text);
  }

  /// 繁体转简体（对应原项目 Line 114-115）
  static String traditionalToSimplify(String text) {
    return ChineseUtils.t2s(text);
  }
}
