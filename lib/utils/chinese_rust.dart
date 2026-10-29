import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'rust_lib.dart';

typedef NativeConvert = Int32 Function(
  Pointer<Uint8> ptr,
  IntPtr len,
  Pointer<Utf8> kind,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);
typedef DartConvert = int Function(
  Pointer<Uint8> ptr,
  int len,
  Pointer<Utf8> kind,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);

typedef NativeFree = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartFree = void Function(Pointer<Uint8> ptr, int len);

/// 简繁转换（OpenCC 词典，Rust 实现，三端一份）
///
/// 取代 `flutter_open_chinese_convert`：那个插件只声明了
/// Android / iOS / Web，Windows 上直接 `MissingPluginException`，
/// 只能回落到项目自带的逐字对照表——词组转换（`头发` → `頭髮`）做不到，
/// 而且同步/异步两条路径用的不是同一套实现。
///
/// 原生库不可用时返回 null，调用方回落到逐字表。
class ChineseRust {
  ChineseRust._();

  /// 转换类型，与 OpenCC 的命名一致
  static const String s2tKind = 's2t';
  static const String t2sKind = 't2s';

  /// 简体 → 繁体
  static String? s2t(String text) => convert(text, s2tKind);

  /// 繁体 → 简体
  static String? t2s(String text) => convert(text, t2sKind);

  /// 按 [kind] 转换；失败返回 null
  ///
  /// [kind]：`s2t` / `t2s` / `s2tw` / `tw2s` / `s2twp` / `tw2sp` /
  /// `s2hk` / `hk2s` / `t2tw` / `tw2t` / `t2hk` / `hk2t` / `t2jp` / `jp2t`
  static String? convert(String text, String kind) {
    final lib = RustLib.instance;
    if (lib == null || text.isEmpty) return null;

    final bytes = Uint8List.fromList(utf8.encode(text));
    final inPtr = calloc<Uint8>(bytes.length);
    final kindPtr = kind.toNativeUtf8();
    final outPtr = calloc<Pointer<Uint8>>();
    final outLenPtr = calloc<IntPtr>();
    try {
      inPtr.asTypedList(bytes.length).setAll(0, bytes);
      final fn = lib.lookupFunction<NativeConvert, DartConvert>(
        'legava_convert_chinese',
      );
      final rc = fn(inPtr, bytes.length, kindPtr, outPtr, outLenPtr);
      if (rc != 0) return null;

      final len = outLenPtr.value;
      if (len <= 0 || outPtr.value == nullptr) return '';
      final result = utf8.decode(
        outPtr.value.asTypedList(len),
        allowMalformed: true,
      );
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
}
