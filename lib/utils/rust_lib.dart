import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart'; // Utf8 / toDartString

/// Rust 原生库（`rust/legava_http`）的统一加载入口
///
/// 同步 HTTP、编码、解压、简繁转换、二维码都在这一个库里，避免为每个能力
/// 各打一个动态库（移动端每个动态库都要单独配一遍打包与链接）。
///
/// - Windows：`legava_http.dll`（cdylib，与 exe 同目录）
/// - Android：`liblegava_http.so`（cdylib，打进 `jniLibs/<abi>/`）
/// - iOS：静态库（`liblegava_http.a`）链接进 App，用
///   `DynamicLibrary.process()` 直接取符号
///
/// 库缺失时返回 null，调用方必须回落到纯 Dart 实现——单元测试、以及
/// 还没跑过 `tool/build_rust*.ps1` 的环境都走这条路径。
class RustLib {
  RustLib._();

  static DynamicLibrary? _cached;
  static bool _unavailable = false;

  /// 打开动态库；失败返回 null（失败后不再重试，避免每次调用都抛异常）
  static DynamicLibrary? get instance {
    if (_unavailable) return null;
    final cached = _cached;
    if (cached != null) return cached;
    try {
      final lib = _open();
      _cached = lib;
      return lib;
    } catch (_) {
      _unavailable = true;
      return null;
    }
  }

  static DynamicLibrary _open() {
    if (Platform.isWindows) return _openWindows();
    if (Platform.isAndroid) return DynamicLibrary.open('liblegava_http.so');
    // iOS / macOS：静态链接进 App，符号已在主程序里
    return DynamicLibrary.process();
  }

  /// 是否可用（启动时打日志 / 单测跳过用）
  static bool get isAvailable => instance != null;

  /// Windows 下的候选路径，按优先级依次尝试
  ///
  /// 1. `legava_http.dll`：生产环境，dll 与 exe 同目录（LoadLibrary 会
  ///    搜索应用程序目录）
  /// 2. `windows\legava_http.dll`：仓库里入库的那份（`tool/build_rust.ps1`
  ///    的产物落点）。`flutter test` 的工作目录是项目根，这条能命中；
  ///    没有 cargo 构建环境时也能跑测试
  /// 3. `rust\legava_http\target\release\legava_http.dll`：刚 `cargo build`
  ///    完的产物，开发时优先级其实最高，但只有在跑过构建后存在
  static const _windowsCandidates = <String>[
    'legava_http.dll',
    r'windows\legava_http.dll',
    r'rust\legava_http\target\release\legava_http.dll',
  ];

  static DynamicLibrary _openWindows() {
    final errors = <String>[];
    for (final path in _windowsCandidates) {
      try {
        return DynamicLibrary.open(path);
      } catch (e) {
        errors.add('$path: $e');
      }
    }
    // 全部失败时把每个候选的失败原因都带上（调用方只关心「不可用」，
    // 但排查时能看出是路径不对还是依赖缺失）
    throw Exception('legava_http.dll 加载失败\n${errors.join('\n')}');
  }

  /// 原生库版本号；不可用或取不到时返回 null
  static String? get version {
    final lib = instance;
    if (lib == null) return null;
    try {
      final fn = lib.lookupFunction<Pointer<Utf8> Function(),
          Pointer<Utf8> Function()>('legava_http_version');
      final ptr = fn();
      if (ptr == nullptr) return null;
      return ptr.toDartString();
    } catch (_) {
      return null;
    }
  }
}
