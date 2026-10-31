import 'dart:async';

import 'helpers/test_setup.dart';

/// Flutter 测试的全局入口：每个测试文件运行前都会先调用这里。
///
/// 目的是**统一预加载** flutter_qjs_next 的原生库。
/// 此前只有部分测试文件自己调 `setupDllPath()`，其余走到 JS 相关用例时
/// 会直接报 `Failed to load dynamic library ... error code: 126`
///（DLL 本身在，但进程里没有加载过，依赖解析失败）。
///
/// 找不到库时这里不抛异常也不失败：各测试自行决定是跳过还是照常跑。
/// 构建方式：`flutter build windows --debug`
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setupDllPath();
  await testMain();
}
