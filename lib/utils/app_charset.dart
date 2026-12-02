/// 字符集查询的统一入口
///
/// 原项目跑在 JVM 上，书源声明的编码名直接交给 `Charset.forName`。legava 用
/// `charset` 包代替，但它**不支持 Big5**（`Charset.getByName('BIG5')` 会静默
/// 回退 UTF-8，导致繁体书源的请求参数与网页内容全错），EUC-KR 的码表也不全
/// （缺希腊字母等映射，`encode` 直接返回**空**）。所以这里在委托给 `charset`
/// 包之前先补上这两张自带的码表。
///
/// **为什么用统一入口而不是在启动时 `Charset.register`**：legava 有后台 isolate
/// 走自己的入口、不执行 `main()`，注册会漏掉；统一入口没有时序依赖。
///
/// 长尾编码（GB18030 / Shift_JIS / windows-125x / ISO-8859-x …）交给 Rust 的
/// `encoding_rs`：`charset` 包对不认识的名字会静默回退 UTF-8，整页乱码且没有
/// 任何提示。详见 [RustEncoding]。
library;

import 'dart:convert';

import 'package:charset/charset.dart';

import 'package:legava/utils/big5_codec.dart';
import 'package:legava/utils/euc_kr_codec.dart';
import 'package:legava/utils/encoding_rust.dart';

/// 按编码名取 [Encoding]
class AppCharset {
  const AppCharset._();

  /// 对应原项目 `Charset.forName(name)`
  ///
  /// [defaultEncoding] 与原项目不同：原项目对认不出的名字会抛
  /// `UnsupportedCharsetException`，这里按调用点的既有约定回退到它。
  ///
  /// 查找顺序：自带码表（Big5 / EUC-KR）→ `charset` 包 → Rust
  /// （`encoding_rs`，覆盖 GB18030 / Shift_JIS / windows-125x 等长尾）
  /// → [defaultEncoding]。
  ///
  /// 最后一步很重要：`charset` 包对不认识的名字会**静默返回默认值**，
  /// 以前 GB18030、Shift_JIS 这类编码一律变成 UTF-8，整页乱码却毫无提示。
  static Encoding? getByName(String? name, [Encoding? defaultEncoding]) {
    if (name == null) return defaultEncoding;
    if (Big5Codec.isBig5(name)) return Big5Codec.instance;
    if (EucKrCodec.isEucKr(name)) return EucKrCodec.instance;
    // charset 包把 utf-16le/be、utf-32le/be 都映射到同一个 BE codec；
    // 直接用它解码 LE 文件会整本乱码（BOM 探测虽对，落盘解析仍失败）。
    final normalized = name.trim().toLowerCase().replaceAll('_', '-');
    if (normalized == 'utf-16le' || normalized == 'utf16le') {
      return const _EndianEncoding('UTF-16LE', utf16, littleEndian: true);
    }
    if (normalized == 'utf-32le' || normalized == 'utf32le') {
      return const _EndianEncoding('UTF-32LE', utf32, littleEndian: true);
    }
    // 注意：这里**不能**把 defaultEncoding 传进去，否则不认识的名字会直接
    // 拿到默认值，永远走不到 Rust 分支。
    final dartEncoding = Charset.getByName(name);
    if (dartEncoding != null) return dartEncoding;
    return RustEncoding.encodingFor(name) ?? defaultEncoding;
  }
}

/// 小端 UTF-16/32 编码：charset 包默认只按大端解码，这里显式走小端。
class _EndianEncoding extends Encoding {
  const _EndianEncoding(this._label, this._base, {required this.littleEndian});

  final String _label;
  final Encoding _base;
  final bool littleEndian;

  @override
  String get name => _label;

  @override
  Converter<List<int>, String> get decoder =>
      _EndianDecoder(_base, littleEndian);

  @override
  Converter<String, List<int>> get encoder => _base.encoder;
}

class _EndianDecoder extends Converter<List<int>, String> {
  const _EndianDecoder(this._base, this.littleEndian);

  final Encoding _base;
  final bool littleEndian;

  @override
  String convert(List<int> input) {
    if (_base == utf16) {
      final decoder = _base.decoder as Utf16Decoder;
      return littleEndian
          ? decoder.decodeUtf16Le(input)
          : decoder.decodeUtf16Be(input);
    }
    final decoder = _base.decoder as Utf32Decoder;
    return littleEndian
        ? decoder.decodeUtf32Le(input)
        : decoder.decodeUtf32Be(input);
  }
}
