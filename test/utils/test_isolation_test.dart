import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_paths.dart';

/// 全局测试配置必须把 AppPaths 指到临时目录，否则 saveConfigList 等
/// unawaited 写入会并发污染真实用户配置目录并留下 0 字节 .tmp。
void main() {
  test('测试根目录与配置目录都落在临时沙箱', () async {
    final root = await AppPaths.root;
    final configDir = await AppPaths.configDir;

    final leaf = root.split(RegExp(r'[\\/]')).last;
    expect(
      leaf,
      startsWith('legava_flutter_test_'),
      reason: 'flutter test 未自动隔离：$root',
    );
    expect(Directory(configDir).existsSync(), isTrue);
  });
}
