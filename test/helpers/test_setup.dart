import 'dart:ffi';
import 'dart:io';

/// 测试辅助函数：预加载 JS 引擎的 native 库
///
/// `flutter test` 运行在 Dart VM 中，不走插件管线，因此不会自动链接
/// native 库，需要在此显式 `DynamicLibrary.open` 一次。
///
/// 引擎已切换为 `flutter_qjs_next`（内嵌 QuickJS 2026-06-04），
/// 对应的库名为 `flutter_qjs_next_plugin.dll`。
///
/// 预加载后，包内 `DynamicLibrary.open('flutter_qjs_next_plugin.dll')`
/// 在 Windows 上会按名字命中已加载的同名模块并复用，因此测试无需再设置
/// 环境变量。若这里找不到，也可以在命令行设置：
///   `$env:FLUTTER_QJS_NEXT_LIBRARY = "<path>/flutter_qjs_next_plugin.dll"`
///
/// 首次运行前需要先构建一次插件（否则没有 dll）：
///   flutter build windows --debug
///
/// 返回引擎库是否可用——调用方可据此 `skip` 而非失败，
/// 避免「没构建过插件」的机器/CI 上无关测试报红。
bool setupDllPath() {
  if (!Platform.isWindows) return true; // 非 Windows 由 dart:ffi 自身解析

  final dllPaths = <String>[
    // 1. 插件构建产物（Debug/Release 子目录随生成器配置变化，递归查找）
    ..._findEngineDlls(),
    // 2. 应用构建输出目录
    '${Directory.current.path}\\build\\windows\\x64\\runner\\Debug\\flutter_qjs_next_plugin.dll',
    '${Directory.current.path}\\build\\windows\\x64\\runner\\Release\\flutter_qjs_next_plugin.dll',
  ];

  for (final dllPath in dllPaths) {
    if (File(dllPath).existsSync()) {
      try {
        DynamicLibrary.open(dllPath);
        print('Successfully preloaded flutter_qjs_next_plugin.dll: $dllPath');
        return true;
      } catch (e) {
        print('Warning: Failed to preload DLL from $dllPath: $e');
      }
    }
  }

  print('Warning: flutter_qjs_next_plugin.dll not found.');
  print('  Build the plugin first:  flutter build windows --debug');
  print('  Or set:  \$env:FLUTTER_QJS_NEXT_LIBRARY = "<path>/flutter_qjs_next_plugin.dll"');
  print('  Searched paths:');
  for (final p in dllPaths) {
    print('  - $p');
  }
  return false;
}

/// 在构建输出里查找 flutter_qjs_next 插件的 DLL
///
/// 只扫描插件自身的输出目录（不做全 build 递归）：
/// `build/windows/x64/plugins/flutter_qjs_next` 下会按生成器配置
/// 分 Debug/Release 子目录，直接递归这个小目录成本很低。
List<String> _findEngineDlls() {
  final results = <String>[];
  final pluginDir = Directory(
    '${Directory.current.path}\\build\\windows\\x64\\plugins\\flutter_qjs_next',
  );
  if (!pluginDir.existsSync()) return results;

  for (final entity in pluginDir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('flutter_qjs_next_plugin.dll')) {
      results.add(entity.path);
    }
  }
  return results;
}
