/// 全局国际化访问器 - 对应原项目 appCtx.getString(R.string.xxx)
///
/// 功能：
/// - 提供 BuildContext 无关的字符串获取（Service/ViewModel/Model 层可用）
/// - 在启动时预加载当前语言的 JSON 资源到内存
/// - 语言切换时自动重新加载
/// - 支持格式化字符串（%s / %d / %1$s / %1$d 等，对齐原项目 getString(R.string.xxx, args)）
///
/// 使用方式：
/// ```dart
/// // 简单字符串
/// final title = AppI18n.t('app_name');
///
/// // 带参数的字符串
/// final msg = AppI18n.tFormat('error_msg', ['书名']);
/// ```
///
/// 对应原项目：
/// - `appCtx.getString(R.string.xxx)` → `AppI18n.t('xxx')`
/// - `appCtx.getString(R.string.xxx, args)` → `AppI18n.tFormat('xxx', args)`
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'localization_config.dart';

/// 全局国际化访问器
///
/// 在 main() 中 AppConfig.init 之后调用 [init] 预加载资源，
/// 之后可在任意位置（无 BuildContext）通过 [t] / [tFormat] 获取翻译字符串。
class AppI18n {
  AppI18n._();

  /// 当前语言的字符串映射表（key: snake_case 资源名, value: 翻译文本）
  static Map<String, String> _strings = {};

  /// 当前语言
  static Locale? _currentLocale;

  /// 是否已初始化
  static bool get isInitialized => _currentLocale != null;

  /// 初始化（在 main 中 AppConfig.init 之后、runApp 之前调用）
  ///
  /// 预加载指定语言的 JSON 资源到内存，使后续 [t] / [tFormat] 可直接同步访问。
  static Future<void> init(Locale locale) async {
    _currentLocale = locale;
    await _loadLocale(locale);
  }

  /// 加载指定语言的 JSON 资源
  static Future<void> _loadLocale(Locale locale) async {
    final path = _getAssetPath(locale);
    if (path == null) {
      _strings = {};
      return;
    }
    try {
      final jsonStr = await rootBundle.loadString(path);
      final decoded = jsonDecode(jsonStr);
      if (decoded is Map<String, dynamic>) {
        _strings = decoded.map((key, value) => MapEntry(key, value.toString()));
      } else if (decoded is Map) {
        _strings = decoded.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        );
      } else {
        _strings = {};
      }
    } catch (_) {
      // 加载失败时清空，t() 将回退返回 key 本身
      _strings = {};
    }
  }

  /// 根据 Locale 获取对应的 JSON 资源路径
  ///
  /// 对齐 [AppLocalizationsConfig] 与 [AppLocaleAssets] 的路径映射，
  /// 与原项目 res/values-* 目录一一对应。
  static String? _getAssetPath(Locale locale) {
    final code = locale.languageCode;
    final country = locale.countryCode;
    if (code == 'zh') {
      if (country == 'TW') return AppLocaleAssets.zhTW;
      if (country == 'HK') return AppLocaleAssets.zhHK;
      return AppLocaleAssets.zh;
    }
    if (code == 'en') return AppLocaleAssets.en;
    if (code == 'ja') return AppLocaleAssets.ja;
    if (code == 'vi') return AppLocaleAssets.vi;
    if (code == 'pt') return AppLocaleAssets.pt;
    if (code == 'es') return AppLocaleAssets.es;
    return null;
  }

  /// 语言切换时调用（重新加载新语言资源）
  ///
  /// 由 [AppLocalizationsConfig.changeLanguage] 或 locale 监听回调触发。
  static Future<void> changeLocale(Locale locale) async {
    _currentLocale = locale;
    await _loadLocale(locale);
  }

  /// 当前语言
  static Locale? get currentLocale => _currentLocale;

  /// 直接注入字符串映射（仅供测试）
  ///
  /// 单元测试不会经过 main()，无法完成正常的 [init] 流程，
  /// 若不注入则 [t] 一律回退返回 key，导致断言译文的用例失败。
  @visibleForTesting
  static void setStringsForTest(Map<String, String> strings) {
    _strings = strings;
  }

  /// 格式符匹配正则
  ///
  /// 必须是 static final：此前它写在 [_format] 函数体内，导致每次调用
  /// tFormat 都要重新编译一次正则。解析一本几千章的 TXT 会逐章调用
  /// tFormat 生成章节名，这里的重复编译在热路径上被放大了数千倍。
  static final RegExp _formatPattern = RegExp(
    r'%(\d+\$)?([-#+ 0,(]*)?(\d+)?(\.\d+)?([sdf%])',
  );

  /// 获取翻译字符串（对应原项目 appCtx.getString(R.string.xxx)）
  ///
  /// [key] snake_case 字符串资源名（如 'app_name'，对应原项目 R.string.app_name）
  ///
  /// 若 key 不存在则返回 key 本身（便于发现缺失的翻译）。
  static String t(String key) {
    return _strings[key] ?? key;
  }

  /// 获取带参数的翻译字符串（对应原项目 appCtx.getString(R.string.xxx, args)）
  ///
  /// 支持 Java/Kotlin 风格格式符：
  /// - `%s` 字符串、`%d` 整数
  /// - `%1$s` / `%1$d` 位置参数
  /// - `%%` 转义百分号
  ///
  /// 示例：`AppI18n.tFormat('tip_del_book', ['书名'])` → "删除书名?"
  static String tFormat(String key, [List<Object?> args = const []]) {
    final template = _strings[key] ?? key;
    return format(template, args);
  }

  /// 使用已有模板做格式化
  ///
  /// 供需要重复使用同一模板的热路径使用：模板只需查表一次，
  /// 之后只做参数替换（如逐章生成章节名）。
  ///
  /// 无参数时若模板不含 `%` 可直接短路（绝大多数纯文本属于这种情况，
  /// 省掉一次正则扫描）；但仍需走 [_format] 的场景不能跳过 ——
  /// 否则 `%%` 转义不会被处理，'100%%' 会原样输出成 '100%%'。
  static String format(String template, List<Object?> args) {
    if (args.isEmpty && !template.contains('%')) return template;
    return _format(template, args);
  }

  /// 格式化字符串（对齐 Java String.format 语义）
  ///
  /// 处理 `%s` / `%d` / `%1$s` / `%1$d` / `%%` 等格式符。
  static String _format(String template, List<Object?> args) {
    final buffer = StringBuffer();
    var lastEnd = 0;
    var sequentialIndex = 0;

    for (final match in _formatPattern.allMatches(template)) {
      buffer.write(template.substring(lastEnd, match.start));

      final positionStr = match.group(1);
      final conversion = match.group(5)!;

      // 转义百分号
      if (conversion == '%') {
        buffer.write('%');
        lastEnd = match.end;
        continue;
      }

      // 确定参数索引
      int argIndex;
      if (positionStr != null) {
        argIndex =
            int.parse(positionStr.substring(0, positionStr.length - 1)) - 1;
      } else {
        argIndex = sequentialIndex;
        sequentialIndex++;
      }

      if (argIndex < 0 || argIndex >= args.length) {
        // 参数索引越界，保留原格式符
        buffer.write(match.group(0));
      } else {
        final arg = args[argIndex];
        if (conversion == 's') {
          buffer.write(arg?.toString() ?? '');
        } else if (conversion == 'd' || conversion == 'f') {
          if (arg is num) {
            if (conversion == 'd') {
              buffer.write(arg.toInt());
            } else {
              final precision = match.group(4);
              if (precision != null) {
                final digits = int.parse(precision.substring(1));
                buffer.write(arg.toStringAsFixed(digits));
              } else {
                buffer.write(arg);
              }
            }
          } else {
            buffer.write(arg?.toString() ?? '');
          }
        }
      }
      lastEnd = match.end;
    }
    buffer.write(template.substring(lastEnd));
    return buffer.toString();
  }
}
