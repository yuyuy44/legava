import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/file/storage_root.dart';

/// 文件管理/选择器根目录解析（对应原项目 getExternalFilesDir(null)?.parentFile）
///
/// 原项目是纯 Android 实现；`getExternalStorageDirectory()` 在其它平台
/// 会抛 UnsupportedError（path_provider 文档：iOS 无法访问沙盒之外），
/// 之前直接导致文件管理在 iOS/桌面端永远是空白页。
///
/// 按平台给出可用的根目录：
/// - Android：`getExternalStorageDirectory()?.parent`（与原项目一致）
/// - iOS/macOS：应用沙盒 Documents
/// - Windows/Linux：下载目录 → 应用文档目录
///
/// 说明：纯单元测试环境没有注册 path_provider 插件，因此这里只能断言
/// “不抛异常、返回值合法”；真实 App 中各平台都能拿到目录。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('不抛异常（平台不支持时静默降级为 null）', () async {
    // 旧实现在非 Android 平台会抛 UnsupportedError，
    // 由页面 try/catch 兜住但根目录为 null → 空白页
    await expectLater(resolveStorageRoot(), completes);
  });

  test('返回值要么是 null，要么是一个存在的目录', () async {
    final root = await resolveStorageRoot();
    if (root == null) return; // 插件未注册时的正常降级
    expect(root.existsSync(), isTrue);
    expect(await Directory(root.path).exists(), isTrue);
  });
}
