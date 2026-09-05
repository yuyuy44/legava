import 'dart:convert';
import 'dart:io';

import 'package:legava_flutter/utils/app_i18n.dart';

/// 测试环境初始化 AppI18n
///
/// 背景：AppI18n 正常由 main() 在 runApp 之前调用 init() 预加载语言资源。
/// 单元测试不会走 main()，导致 `_strings` 为空、t() 只能回退返回 key 本身，
/// 于是所有断言中文文案的用例都失败（期望 '无最新章节'，实际 'no_latest_chapter'）。
///
/// 本方法直接从 assets 目录读取语言文件完成同样的初始化。
/// 刻意使用 dart:io 读取而非 rootBundle：这样纯 Dart 测试
/// （import 'package:test/test.dart'，没有 Flutter binding）也能使用。
///
/// 使用方式：
/// ```dart
/// void main() {
///   setUpAll(() => initTestI18n());
///   // ...
/// }
/// ```
void initTestI18n({String languageCode = 'zh'}) {
  final file = File('assets/i18n/$languageCode.json');
  if (!file.existsSync()) {
    // 工作目录不是项目根时（例如从子目录运行），退化为不初始化，
    // 让对译文无依赖的用例仍可执行。
    return;
  }
  final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  AppI18n.setStringsForTest(decoded.map((k, v) => MapEntry(k, v.toString())));
}
