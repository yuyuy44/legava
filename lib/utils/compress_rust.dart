import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'rust_lib.dart';

typedef NativeDecompress = Int32 Function(
  Pointer<Uint8> ptr,
  IntPtr len,
  Pointer<Utf8> kind,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);
typedef DartDecompress = int Function(
  Pointer<Uint8> ptr,
  int len,
  Pointer<Utf8> kind,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);

typedef NativeFree = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartFree = void Function(Pointer<Uint8> ptr, int len);

/// 解压（Rust 实现，三端一份）
///
/// 项目里 `brotli` 是 vendored 纯 Dart 实现、`archive` 的 gzip/zlib 也是纯
/// Dart；书源响应动辄几百 KB 到几 MB，在 iOS 上解压是肉眼可见的卡顿。
///
/// **只做解压，不改变解压时机**：HTTP 层仍原样回字节（番茄系书源自己读
/// `Content-Encoding` 走 GZIPInputStream），由调用方在明确需要时调这里。
///
/// 原生库不可用 / 算法不支持时返回 null，调用方回落到纯 Dart 实现。
class RustCompress {
  RustCompress._();

  /// 解压 [bytes]。
  ///
  /// [kind]：`gzip` / `zlib` / `deflate`（裸 deflate）/ `br`
  ///
  /// 失败返回 null（原生库缺失、数据损坏、算法名不对都会返回 null）。
  static Uint8List? decompress(Uint8List bytes, String kind) {
    final lib = RustLib.instance;
    if (lib == null || bytes.isEmpty) return null;

    final inPtr = calloc<Uint8>(bytes.length);
    final kindPtr = kind.toNativeUtf8();
    final outPtr = calloc<Pointer<Uint8>>();
    final outLenPtr = calloc<IntPtr>();
    try {
      inPtr.asTypedList(bytes.length).setAll(0, bytes);
      final fn = lib.lookupFunction<NativeDecompress, DartDecompress>(
        'legava_decompress',
      );
      final rc = fn(inPtr, bytes.length, kindPtr, outPtr, outLenPtr);
      if (rc != 0) return null;

      final len = outLenPtr.value;
      if (len <= 0 || outPtr.value == nullptr) return Uint8List(0);

      final result = Uint8List.fromList(outPtr.value.asTypedList(len));
      final free = lib.lookupFunction<NativeFree, DartFree>(
        'legava_bytes_free',
      );
      free(outPtr.value, len);
      return result;
    } catch (_) {
      return null;
    } finally {
      calloc.free(inPtr);
      malloc.free(kindPtr);
      calloc.free(outPtr);
      calloc.free(outLenPtr);
    }
  }

  /// 按 `Content-Encoding` 的值解压；无法识别的编码返回 null。
  ///
  /// [contentEncoding] 可能是 `gzip`、`br`、`deflate`，也可能形如 `gzip, br`
  /// （取最后一段，与浏览器一致）。
  static Uint8List? decompressByContentEncoding(
    Uint8List bytes,
    String contentEncoding,
  ) {
    final encoding = contentEncoding
        .split(',')
        .last
        .trim()
        .toLowerCase();
    if (encoding.isEmpty || encoding == 'identity') return null;
    return decompress(bytes, encoding);
  }
}
