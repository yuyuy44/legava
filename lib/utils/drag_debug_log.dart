/// 拖放问题专用调试日志，独立于 AppLog / LogUtils，不参与正式日志链路。
///
/// 输出固定文件：内部目录根目录下的 drag_debug_log.txt，追加写入。
library;

import 'dart:io';

import 'app_paths.dart';

/// 写入一行拖放调试日志；失败静默，绝不影响拖放主流程。
Future<void> writeDragDebugLog(String message) async {
  try {
    final root = await AppPaths.root;
    final file = File('$root${Platform.pathSeparator}drag_debug_log.txt');
    await file.writeAsString(
      '${DateTime.now().toIso8601String()} $message\n',
      mode: FileMode.append,
    );
  } catch (_) {
    // 调试日志不可影响业务
  }
}
