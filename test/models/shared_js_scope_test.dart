import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/shared_js_scope.dart';
import 'package:legava/utils/md5_utils.dart';

/// jsLib 求值标记与 scope 缓存的生命周期一致性
///
/// 背景：`_libEvaluated`（key = jsLib 的 MD5）与 `_scopeMap`（key 同源）
/// 必须同生共死。此前 `_scopeMap` 的 LRU 淘汰（上限 16）与 remove/clear
/// 都不清 `_libEvaluated`，导致被淘汰的 jsLib 重新进入缓存时
/// `isLibEvaluated` 仍为 true、跳过求值 —— 新 scope 里没有任何 jsLib
/// 函数，书源规则全部失败。用户可见症状：切换多个带 jsLib 的书源后，
/// 再进发现页明显变慢且结果缺失。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('remove(jsLib) 会同步清理该 jsLib 的求值标记', () async {
    const jsLib = 'function __probeLifecycle(){return 1;}';
    final key = MD5Utils.md5Encode(jsLib);

    // 模拟「已求值」状态
    SharedJsScope.markLibEvaluated(key);
    expect(SharedJsScope.isLibEvaluated(key), isTrue);

    // 移除该作用域后，标记必须一并清掉，
    // 否则下次重建 scope 会跳过 jsLib 求值、丢失函数
    await SharedJsScope.remove(jsLib);
    expect(SharedJsScope.isLibEvaluated(key), isFalse);
  });

  test('clear() 清空全部求值标记', () async {
    const jsLib = 'function __probeClear(){return 2;}';
    final key = MD5Utils.md5Encode(jsLib);
    SharedJsScope.markLibEvaluated(key);
    expect(SharedJsScope.isLibEvaluated(key), isTrue);

    await SharedJsScope.clear();
    expect(SharedJsScope.isLibEvaluated(key), isFalse);
  });
}
