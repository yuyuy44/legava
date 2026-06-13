import 'dart:io';
import 'dart:ffi';

/// 测试辅助函数：设置 DLL 路径
/// 在 Windows 上运行 JS 测试前调用此函数
void setupDllPath() {
  if (Platform.isWindows) {
    // 按优先级查找 DLL 路径
    final dllPaths = <String>[
      // 1. flutter build 输出目录
      '${Directory.current.path}\\build\\windows\\x64\\runner\\Debug\\quickjs_c_bridge.dll',
      // 2. 从 pub cache 中查找 flutter_js 包的 DLL
      ..._findFlutterJsDlls(),
    ];

    for (final dllPath in dllPaths) {
      if (File(dllPath).existsSync()) {
        try {
          DynamicLibrary.open(dllPath);
          print('Successfully preloaded quickjs_c_bridge.dll from: $dllPath');
          return;
        } catch (e) {
          print('Warning: Failed to preload DLL from $dllPath: $e');
        }
      }
    }

    print('Warning: quickjs_c_bridge.dll not found in any expected location.');
    print('  Searched paths:');
    for (final p in dllPaths) {
      print('  - $p');
    }
  }
}

/// 在 pub cache 中查找 flutter_js 包的 DLL
List<String> _findFlutterJsDlls() {
  final results = <String>[];

  // 常见的 pub cache 位置
  final pubCacheDirs = <String>[
    // 环境变量 PUB_CACHE
    if (Platform.environment.containsKey('PUB_CACHE'))
      Platform.environment['PUB_CACHE']!,
    // 默认位置
    '${Platform.environment['LOCALAPPDATA']}\\Pub\\Cache',
    '${Platform.environment['APPDATA']}\\Pub\\Cache',
    '${Platform.environment['USERPROFILE']}\\.pub-cache',
  ];

  // 常见的 pub host 目录名
  final hostDirNames = <String>['pub.flutter-io.cn', 'pub.dev'];

  for (final cacheDir in pubCacheDirs) {
    for (final hostDir in hostDirNames) {
      final hostedDir = Directory('$cacheDir\\hosted\\$hostDir');
      if (!hostedDir.existsSync()) continue;

      // 查找 flutter_js-* 目录
      for (final entity in hostedDir.listSync()) {
        if (entity is Directory &&
            entity.path.contains('flutter_js-')) {
          final dllPath =
              '${entity.path}\\windows\\shared\\quickjs_c_bridge.dll';
          if (File(dllPath).existsSync()) {
            results.add(dllPath);
          }
        }
      }
    }
  }

  return results;
}
