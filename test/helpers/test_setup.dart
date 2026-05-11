import 'dart:io';
import 'dart:ffi';

/// 测试辅助函数：设置 DLL 路径
/// 在 Windows 上运行 JS 测试前调用此函数
void setupDllPath() {
  if (Platform.isWindows) {
    // 获取当前工作目录
    final currentDir = Directory.current.path;

    // 构建 DLL 完整路径
    final dllFullPath =
        '$currentDir\\build\\windows\\x64\\runner\\Debug\\quickjs_c_bridge.dll';

    // 检查 DLL 文件是否存在
    if (File(dllFullPath).existsSync()) {
      try {
        // 预加载 DLL，这样 flutter_js 就能找到它了
        DynamicLibrary.open(dllFullPath);
        print('✅ Successfully preloaded quickjs_c_bridge.dll');
      } catch (e) {
        print('⚠️ Warning: Failed to preload DLL: $e');
      }
    } else {
      print('⚠️ Warning: DLL not found at $dllFullPath');
      print('   Run "flutter build windows --debug" first');
    }
  }
}
