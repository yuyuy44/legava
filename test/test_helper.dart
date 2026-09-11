/// 测试环境共享脚手架。
///
/// 集中处理 widget 测试所需的全局初始化（内存数据库 + SharedPreferences mock），
/// 并提供覆盖 [readBookProvider] 的 [ProviderContainer] 与可写入状态的
/// [FakeReadBookNotifier] 桩，供阅读页 / 书架等 widget 测试复用，避免重复样板。
///
/// 用法：
/// ```dart
/// void main() {
///   TestWidgetsFlutterBinding.ensureInitialized();
///   setUp(setUpTestEnv);
///   tearDown(tearDownTestEnv);
///
///   testWidgets('...', (tester) async {
///     final container = makeReadBookContainer();
///     // ...
///   });
/// }
/// ```
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/models/read_book.dart';

/// 初始化共享测试依赖。每个 widget 测试的 `setUp` 中调用。
///
/// - 测试环境下 shared_preferences 无原生实现，需注册内存 mock；
/// - ReadBookConfig 依赖 AppConfig 的 SharedPreferences，需先初始化；
/// - ReadBookNotifier 构造时访问全局 drift 库，使用内存库（不落盘、零文件副作用）。
Future<void> setUpTestEnv() async {
  // 数据库迁移会加载 assets（DefaultData），需先初始化 binding（幂等）
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});
  await AppConfig.instance.init();
  await initDriftDatabase(inMemory: true);
}

/// 释放测试环境资源。每个 widget 测试的 `tearDown` 中调用。
Future<void> tearDownTestEnv() async {
  await closeDriftDatabase();
}

/// 可写入状态的 [ReadBookNotifier] 桩。
///
/// 仅用于覆盖 [readBookProvider] 类型；实际状态由测试通过 `notifier.state` 直接设置。
class FakeReadBookNotifier extends ReadBookNotifier {}

/// 构建已覆盖 [readBookProvider] 的 [ProviderContainer]（使用 [FakeReadBookNotifier]）。
ProviderContainer makeReadBookContainer() {
  return ProviderContainer(
    overrides: [
      readBookProvider.overrideWith((ref) => FakeReadBookNotifier()),
    ],
  );
}
