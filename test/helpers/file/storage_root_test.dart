import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/file/storage_root.dart';

/// 文件管理 / 文件选择器的根目录解析
///
/// **与原项目的区别（有意偏离，详见 storage_root.dart 头部注释）**：
/// - 原项目（纯 Android）文件管理用 `getExternalFilesDir(null)?.parentFile`，
///   文件选择用 `Environment.getExternalStorageDirectory()`（公共存储）；
/// - 本端三端运行，且 iOS 不允许访问沙盒之外，因此把**文件管理**的语义
///   改为「只访问应用内部文件」（[resolveAppFilesRoot]），
///   文件选择器仍要能选到用户文件（[resolvePickerRoot]）。
///
/// 说明：纯单元测试环境没有注册 path_provider 插件，所以这里只能断言
/// “不抛异常、返回值合法（null 或存在的目录）”；真实 App 中三端都能取到目录。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('文件管理根目录：不抛异常（平台不支持时降级为 null）', () async {
    await expectLater(resolveAppFilesRoot(), completes);
  });

  test('文件选择器根目录：不抛异常', () async {
    await expectLater(resolvePickerRoot(), completes);
  });

  test('返回值合法：null 或一个真实存在的目录', () async {
    for (final root in <Directory?>[
      await resolveAppFilesRoot(),
      await resolvePickerRoot(),
    ]) {
      if (root == null) continue; // 插件未注册时的正常降级
      expect(root.existsSync(), isTrue);
      expect(await Directory(root.path).exists(), isTrue);
    }
  });
}
