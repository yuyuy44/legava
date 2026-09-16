import 'dart:io';
import 'dart:ffi';

/// 测试辅助函数：预加载 JS 引擎的 native 库
///
/// `flutter test` 运行在 Dart VM 中，不走插件管线，因此不会自动链接
/// native 库，需要在此显式 DynamicLibrary.open 一次。
///
/// 引擎已由 flutter_js 切换为 quickjs_engine（QuickJS-NG 0.14.0），
/// 对应的库名为 `quickjs_c_bridge_plugin.dll`（注意不是 flutter_js 的
/// `quickjs_c_bridge.dll`，两者 FFI 符号不同，加载错会静默返回空结果）。
///
/// 若找不到，先在包目录执行编译脚本：
///   pwsh tool/build_native.ps1    （Windows）
///   sh   tool/build_native.sh     （macOS/Linux）
void setupDllPath() {
  if (!Platform.isWindows) return;

  final dllPaths = <String>[
    // 1. quickjs_engine 包内编译产物（推荐，版本一定匹配）
    ..._findEngineDlls(),
    // 2. 应用构建输出目录
    '${Directory.current.path}\\build\\windows\\x64\\runner\\Debug\\quickjs_c_bridge_plugin.dll',
  ];

  for (final dllPath in dllPaths) {
    if (File(dllPath).existsSync()) {
      try {
        DynamicLibrary.open(dllPath);
        print('Successfully preloaded quickjs_c_bridge_plugin.dll: $dllPath');
        return;
      } catch (e) {
        print('Warning: Failed to preload DLL from $dllPath: $e');
      }
    }
  }

  print('Warning: quickjs_c_bridge_plugin.dll not found.');
  print('  Run the package build script first, e.g.:');
  print('  pwsh <pub-cache>/quickjs_engine-0.1.5/tool/build_native.ps1');
  print('  Searched paths:');
  for (final p in dllPaths) {
    print('  - $p');
  }
}

/// 在 pub cache 中查找 quickjs_engine 包编译好的 DLL
List<String> _findEngineDlls() {
  final results = <String>[];

  final pubCacheDirs = <String>[
    if (Platform.environment.containsKey('PUB_CACHE'))
      Platform.environment['PUB_CACHE']!,
    '${Platform.environment['LOCALAPPDATA']}\\Pub\\Cache',
    '${Platform.environment['APPDATA']}\\Pub\\Cache',
    '${Platform.environment['USERPROFILE']}\\.pub-cache',
  ];

  const hostDirNames = <String>['pub.flutter-io.cn', 'pub.dev'];

  for (final cacheDir in pubCacheDirs) {
    for (final hostDir in hostDirNames) {
      final hostedDir = Directory('$cacheDir\\hosted\\$hostDir');
      if (!hostedDir.existsSync()) continue;

      for (final entity in hostedDir.listSync()) {
        if (entity is! Directory || !entity.path.contains('quickjs_engine-')) {
          continue;
        }
        // MSVC 多配置生成器放在 Release\ 子目录，单配置生成器在顶层
        for (final rel in <String>[
          'native\\build\\Release\\quickjs_c_bridge_plugin.dll',
          'native\\build\\quickjs_c_bridge_plugin.dll',
          'windows\\shared\\quickjs_c_bridge_plugin.dll',
        ]) {
          final dllPath = '${entity.path}\\$rel';
          if (File(dllPath).existsSync()) {
            results.add(dllPath);
          }
        }
      }
    }
  }

  return results;
}
