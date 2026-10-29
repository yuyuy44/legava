import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import 'rust_lib.dart';

// FFI 的 typedef 必须定义在顶层：放在类内时 lookupFunction 无法识别。
typedef NativeDetect = Pointer<Utf8> Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartDetect = Pointer<Utf8> Function(Pointer<Uint8> ptr, int len);

typedef NativeCodec = Int32 Function(
  Pointer<Uint8> ptr,
  IntPtr len,
  Pointer<Utf8> label,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);
typedef DartCodec = int Function(
  Pointer<Uint8> ptr,
  int len,
  Pointer<Utf8> label,
  Pointer<Pointer<Uint8>> outPtr,
  Pointer<IntPtr> outLen,
);

typedef NativeSupported = Int32 Function(Pointer<Utf8> label);
typedef DartSupported = int Function(Pointer<Utf8> label);

typedef NativeBytesFree = Void Function(Pointer<Uint8> ptr, IntPtr len);
typedef DartBytesFree = void Function(Pointer<Uint8> ptr, int len);

/// 字符编码：探测 + 编解码（Rust 实现，三端一份）
///
/// 取代原本各平台各一套的探测：
/// - Android `flutter_charset_detector_android` → juniversalchardet
/// - iOS `flutter_charset_detector_darwin` → `NSString.stringEncoding`
/// - Windows **没有实现**（抛 UnimplementedError 后被 catch 成 UTF-8）
///
/// 同时补上 Dart `charset` 包缺失的编码（GB18030 / Shift_JIS /
/// windows-125x / ISO-8859-x …），这些以前会静默回退 UTF-8 变成乱码。
///
/// 原生库不可用时所有方法返回 null，调用方必须回落纯 Dart 实现。
class RustEncoding {
  RustEncoding._();

  /// 探测字节流的编码，返回 WHATWG label（`GBK` / `Big5` / `UTF-8` …）
  ///
  /// [bytes] 建议只传前 8KB（探测精度足够，且快得多）。
  static String? detect(Uint8List bytes) {
    final lib = RustLib.instance;
    if (lib == null || bytes.isEmpty) return null;

    final ptr = calloc<Uint8>(bytes.length);
    try {
      ptr.asTypedList(bytes.length).setAll(0, bytes);
      final fn = lib.lookupFunction<NativeDetect, DartDetect>(
        'legava_detect_encoding',
      );
      final result = fn(ptr, bytes.length);
      if (result == nullptr) return null;
      final label = result.toDartString();
      return label.isEmpty ? null : label;
    } catch (_) {
      return null;
    } finally {
      calloc.free(ptr);
    }
  }

  /// 把 [bytes] 从 [label] 编码解码成 UTF-8 文本；失败返回 null
  static String? decode(Uint8List bytes, String label) {
    final out = _call(bytes, label, 'legava_decode_bytes');
    if (out == null) return null;
    return utf8.decode(out, allowMalformed: true);
  }

  /// 把 UTF-8 文本按 [label] 编码成字节；失败返回 null
  static Uint8List? encode(String text, String label) =>
      _call(Uint8List.fromList(utf8.encode(text)), label, 'legava_encode_bytes');

  /// Rust 是否认识这个编码名
  static bool supports(String label) {
    final lib = RustLib.instance;
    if (lib == null || label.trim().isEmpty) return false;
    final labelPtr = label.toNativeUtf8();
    try {
      final fn = lib.lookupFunction<NativeSupported, DartSupported>(
        'legava_encoding_supported',
      );
      return fn(labelPtr) == 1;
    } catch (_) {
      return false;
    } finally {
      malloc.free(labelPtr);
    }
  }

  /// 按编码名取一个 Rust 支持的 [Encoding]；不认识返回 null
  ///
  /// UTF-8 的各种别名统一返回 Dart 内置的 [utf8]：`charset` 包不认 `utf8`
  /// （无连字符），若交给 Rust 会得到一个 `RustCharsetEncoding`，虽然解码
  /// 结果一致，但 `Book.fileCharset() == utf8` 这类身份比较会失效。
  static Encoding? encodingFor(String label) {
    final normalized = label.trim().toLowerCase();
    if (_utf8Aliases.contains(normalized)) return utf8;
    if (!supports(label)) return null;
    return RustCharsetEncoding(label);
  }

  /// WHATWG 里等价于 UTF-8 的标签
  static const Set<String> _utf8Aliases = {
    'utf-8',
    'utf8',
    'unicode-1-1-utf-8',
    'unicode11utf8',
    'unicode20utf8',
    'x-unicode20utf8',
  };

  static Uint8List? _call(Uint8List bytes, String label, String symbol) {
    final lib = RustLib.instance;
    if (lib == null) return null;
    if (bytes.isEmpty) return Uint8List(0);

    final inPtr = calloc<Uint8>(bytes.length);
    final labelPtr = label.toNativeUtf8();
    final outPtr = calloc<Pointer<Uint8>>();
    final outLenPtr = calloc<IntPtr>();
    try {
      inPtr.asTypedList(bytes.length).setAll(0, bytes);
      final fn = lib.lookupFunction<NativeCodec, DartCodec>(symbol);
      final rc = fn(inPtr, bytes.length, labelPtr, outPtr, outLenPtr);
      if (rc != 0) return null;

      final len = outLenPtr.value;
      if (len <= 0 || outPtr.value == nullptr) return Uint8List(0);

      final result = Uint8List.fromList(outPtr.value.asTypedList(len));
      final free = lib.lookupFunction<NativeBytesFree, DartBytesFree>(
        'legava_bytes_free',
      );
      free(outPtr.value, len);
      return result;
    } catch (_) {
      return null;
    } finally {
      calloc.free(inPtr);
      malloc.free(labelPtr);
      calloc.free(outPtr);
      calloc.free(outLenPtr);
    }
  }
}

/// 用 Rust 编解码器实现的 [Encoding]
///
/// 让 `AppCharset.getByName` 能把 Dart `charset` 包不支持的编码也返回成标准
/// [Encoding]，调用点（`StrResponse` / `TextFile` / 书源请求参数）无需改动。
class RustCharsetEncoding extends Encoding {
  const RustCharsetEncoding(this._label);

  final String _label;

  @override
  String get name => _label;

  @override
  Converter<List<int>, String> get decoder => _RustDecoder(_label);

  @override
  Converter<String, List<int>> get encoder => _RustEncoder(_label);
}

class _RustDecoder extends Converter<List<int>, String> {
  const _RustDecoder(this.label);

  final String label;

  @override
  String convert(List<int> input) {
    final decoded = RustEncoding.decode(Uint8List.fromList(input), label);
    // 原生库不可用 / 编码名失效时退回 UTF-8，至少不会抛异常打断解析
    return decoded ?? utf8.decode(input, allowMalformed: true);
  }
}

class _RustEncoder extends Converter<String, List<int>> {
  const _RustEncoder(this.label);

  final String label;

  @override
  List<int> convert(String input) {
    return RustEncoding.encode(input, label) ?? utf8.encode(input);
  }
}
