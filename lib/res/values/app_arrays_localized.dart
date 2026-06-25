/// 本地化数组资源 - 对应原项目 res/values-zh/arrays.xml 等
///
/// 由于 `app_arrays.dart` 由脚本自动生成（来自 values/arrays.xml 英文版本），
/// 此文件提供基于当前语言的本地化数组访问。
///
/// **对应原项目**:
/// - `values/arrays.xml` → `AppArrays`（英文默认值，自动生成）
/// - `values-zh/arrays.xml` → 此文件中的 `_zh` 字典（中文翻译）
/// - `values-zh-rTW/arrays.xml` → 此文件中的 `_zhTW` 字典（繁体中文翻译）
///
/// 使用方式:
/// ```dart
/// // 获取当前语言的分组样式数组
/// final groupStyles = LocalizedAppArrays.groupStyle;
/// ```
library;

import 'package:flutter_localization/flutter_localization.dart';

import 'app_arrays.dart';

/// 本地化数组资源管理
///
/// 包装 `AppArrays` 提供基于当前语言的数组翻译。
/// 对于不需要翻译的值数组（如 icon_names、screen_time_out_value 等），
/// 直接委托给 `AppArrays`。
class LocalizedAppArrays {
  /// 中文简体翻译（对应 values-zh/arrays.xml）
  static const Map<String, List<String>> _zh = {
    'bookType': ['文本', '音频', '图片', '文件'],
    'groupStyle': ['标签', '文件夹'],
    'themeMode': ['跟随系统', '亮色主题', '暗色主题', 'E-Ink(墨水屏)'],
    'navBarColors': ['自动', '黑色', '白色', '跟随背景'],
    'screenTimeOut': ['默认', '1分钟', '5分钟', '10分钟', '常亮'],
    'doublePageTitle': ['全局单页', '全局双页', '横屏双页', '平板/横屏双页'],
    'chineseMode': ['关闭', '繁体转简体', '简体转繁体'],
    'systemTypefaces': ['系统默认字体', '系统衬线字体', '系统等宽字体'],
    'readTip': [
      '无',
      '书名',
      '标题',
      '时间',
      '电量',
      '电量%',
      '页数',
      '进度(%)',
      '进度(xx/yyy)',
      '页数及进度',
      '时间及电量',
      '时间及电量%',
    ],
    'textFontWeight': ['正常', '粗体', '细体'],
    'language': ['跟随系统', '简体中文', '繁体中文', '英文'],
    'ruleType': ['书源', '订阅源', '替换规则'],
    'tipColor': ['跟随内容', '自定义'],
    'tipDividerColor': ['默认', '跟随内容', '自定义'],
  };

  /// 中文繁体翻译（对应 values-zh-rTW/arrays.xml）
  static const Map<String, List<String>> _zhTW = {
    'bookType': ['文本', '音頻', '圖片', '文件'],
    'groupStyle': ['標籤', '文件夾'],
    'themeMode': ['跟隨系統', '亮色主題', '暗色主題', 'E-Ink(墨水屏)'],
    'navBarColors': ['自動', '黑色', '白色', '跟隨背景'],
    'screenTimeOut': ['預設', '1分鐘', '5分鐘', '10分鐘', '常亮'],
    'doublePageTitle': ['全局單頁', '全局雙頁', '橫屏雙頁', '平板/橫屏雙頁'],
    'chineseMode': ['關閉', '繁體轉簡體', '簡體轉繁體'],
    'systemTypefaces': ['系統預設字體', '系統襯線字體', '系統等寬字體'],
    'readTip': [
      '無',
      '書名',
      '標題',
      '時間',
      '電量',
      '電量%',
      '頁數',
      '進度(%)',
      '進度(xx/yyy)',
      '頁數及進度',
      '時間及電量',
      '時間及電量%',
    ],
    'textFontWeight': ['正常', '粗體', '細體'],
    'language': ['跟隨系統', '簡體中文', '繁體中文', '英文'],
    'ruleType': ['書源', '訂閱源', '替換規則'],
    'tipColor': ['跟隨內容', '自訂'],
    'tipDividerColor': ['預設', '跟隨內容', '自訂'],
  };

  /// 获取当前语言代码
  static String get _languageCode {
    try {
      return FlutterLocalization.instance.currentLocale?.languageCode ?? 'en';
    } catch (_) {
      return 'en';
    }
  }

  /// 获取当前语言的翻译字典
  static Map<String, List<String>>? get _currentDict {
    final code = _languageCode;
    if (code == 'zh') {
      // 检查是否为繁体中文
      final countryCode =
          FlutterLocalization.instance.currentLocale?.countryCode ?? '';
      if (countryCode == 'TW' || countryCode == 'HK') {
        return _zhTW;
      }
      return _zh;
    }
    return null; // 其他语言使用默认英文
  }

  /// 获取本地化数组
  ///
  /// [key] 数组键名（camelCase，对应 AppArrays 的字段名）
  /// [defaultArray] 默认数组（来自 AppArrays）
  static List<String> _getLocalized(
    String key,
    List<String> defaultArray,
  ) {
    final dict = _currentDict;
    if (dict != null) {
      final localized = dict[key];
      if (localized != null && localized.length == defaultArray.length) {
        return localized;
      }
    }
    return defaultArray;
  }

  // ==================== 本地化数组 Getter ====================

  /// 对应 AppArrays.bookType
  static List<String> get bookType =>
      _getLocalized('bookType', AppArrays.bookType);

  /// 对应 AppArrays.groupStyle
  static List<String> get groupStyle =>
      _getLocalized('groupStyle', AppArrays.groupStyle);

  /// 对应 AppArrays.themeMode
  static List<String> get themeMode =>
      _getLocalized('themeMode', AppArrays.themeMode);

  /// 对应 AppArrays.navBarColors
  static List<String> get navBarColors =>
      _getLocalized('navBarColors', AppArrays.navBarColors);

  /// 对应 AppArrays.screenTimeOut
  static List<String> get screenTimeOut =>
      _getLocalized('screenTimeOut', AppArrays.screenTimeOut);

  /// 对应 AppArrays.doublePageTitle
  static List<String> get doublePageTitle =>
      _getLocalized('doublePageTitle', AppArrays.doublePageTitle);

  /// 对应 AppArrays.chineseMode
  static List<String> get chineseMode =>
      _getLocalized('chineseMode', AppArrays.chineseMode);

  /// 对应 AppArrays.systemTypefaces
  static List<String> get systemTypefaces =>
      _getLocalized('systemTypefaces', AppArrays.systemTypefaces);

  /// 对应 AppArrays.readTip
  static List<String> get readTip =>
      _getLocalized('readTip', AppArrays.readTip);

  /// 对应 AppArrays.textFontWeight
  static List<String> get textFontWeight =>
      _getLocalized('textFontWeight', AppArrays.textFontWeight);

  /// 对应 AppArrays.language
  static List<String> get language =>
      _getLocalized('language', AppArrays.language);

  /// 对应 AppArrays.ruleType
  static List<String> get ruleType =>
      _getLocalized('ruleType', AppArrays.ruleType);

  /// 对应 AppArrays.tipColor
  static List<String> get tipColor =>
      _getLocalized('tipColor', AppArrays.tipColor);

  /// 对应 AppArrays.tipDividerColor
  static List<String> get tipDividerColor =>
      _getLocalized('tipDividerColor', AppArrays.tipDividerColor);
}
