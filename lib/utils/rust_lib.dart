import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart'; // Utf8 / toDartString

/// Rust 原生库（`rust/legava_http`）的统一加载入口
///
/// 同步 HTTP 与字符编码都在这一个库里，避免为每个能力各打一个动态库
/// （iOS/Android 静态链接后要各自配一遍链接参数）。
///
/// - Windows：加载 `legava_http.dll`（cdylib，与 exe 同目录）
/// - iOS / Android：静态链接，`DynamicLibrary.process()` 直接取符号
///
/// 库缺失时返回 null，调用方必须回落到纯 Dart 实现——单元测试、以及
/// 还没跑过 `tool/build_rust.ps1` 的环境都走这条路径。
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
      final lib = Platform.isWindows ? _openWindows() : DynamicLibrary.process();
      _cached = lib;
      return lib;
    } catch (_) {
      _unavailable = true;
      return null;
    }
  }

  /// 是否可用（启动时打日志 / 单测跳过用）
  static bool get isAvailable => instance != null;

  /// Windows：先按部署位置找（exe 同目录），再退回源码树
  static DynamicLibrary _openWindows() {
    try {
      // 生产：dll 与 exe 同目录（LoadLibrary 会搜索应用程序目录）
      return DynamicLibrary.open('legava_http.dll');
    } catch (_) {
      // 开发：flutter test / flutter run 的工作目录是项目根
      return DynamicLibrary.open(
        r'rust\legava_http\target\release\legava_http.dll',
      );
    }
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
