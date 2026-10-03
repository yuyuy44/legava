/// EUC-KR 编解码器
///
/// 原项目跑在 Android JVM 上，书源声明的编码名直接交给 `Charset.forName`，
/// 编解码全部由 **JDK 的 EUC-KR** 决定。legava 用的 `charset` 包的 EUC-KR
/// 码表是坏的：`charset` 2.0.1 把两张码表**用反了**（详见
/// `legava_architecture_review.md` 待办 25-C），非 ASCII 字符 `encode`
/// 直接返回**空**（原项目给 `%A5%C1`），实测编码 63488 组里错 63360 组、
/// 解码 8836 组里错 8827 组——不是「缺几条映射」，是整体不可用。
///
/// 所以这里用**从本机 JDK 25 导出**的码表（见 `euc_kr_table.dart`），
/// 保证与原项目逐字节一致。背景见 `legava_architecture_review.md` 待办 25-C
/// （与待办 25-A 的 Big5 是同一个办法）。
///
/// 全量对拍（全 BMP 逐码位编码 + 全部双字节组合 + 三字节序列）73349 组、
/// 固定 seed 的模糊语料 80020 组，**0 差异**。
///
/// 两个关键语义都按 JDK 默认的 `CodingErrorAction.REPLACE` 实现：
/// - 编码：目标字符集表示不了的字符 -> `?`（`0x3F`）
/// - 解码：非法 / 无法映射的字节 -> U+FFFD
///
/// 解码逻辑**照抄 JDK `sun.nio.cs.DoubleByte.Decoder`**，不是从 EUC-KR
/// 标准推的——「吃掉 1 个字节还是 2 个」的判定被实测验证过 73349 组。
library;

import 'dart:convert';

import 'package:legava/utils/euc_kr_table.dart';

/// EUC-KR 编解码器
class EucKrCodec extends Encoding {
  const EucKrCodec();

  /// 单例（`Encoding` 本身是不可变无状态的类型，复用一个即可）
  static const EucKrCodec instance = EucKrCodec();

  /// 本 codec 能认的编码名（`Charset.forName` 大小写不敏感，这里统一小写比对）
  ///
  /// 就是 JDK 25 里 `Charset.forName("EUC-KR").aliases()` 加规范名，**一个不多**：
  /// `[5601, euckr, euc_kr, ks_c_5601-1987, csEUCKR, ksc5601-1987, ksc_5601,
  /// ksc5601, ksc5601_1987]`。
  ///
  /// **不含 `cp949` / `ms949` / `windows949` / `949` / `korean`**：`charset` 包
  /// 把它们也指向 euc-kr，但 JDK 里它们是**另外两张表**（`x-IBM949`、
  /// `x-windows-949`，都是 EUC-KR 的超集），拿这里的码表顶替会算错扩展区字符。
  /// 记在 `legava_architecture_review.md` 待办 25-C 的「未修」里。
  static const List<String> names = [
    'euc-kr',
    '5601',
    'euckr',
    'euc_kr',
    'ks_c_5601-1987',
    'cseuckr',
    'ksc5601-1987',
    'ksc_5601',
    'ksc5601',
    'ksc5601_1987',
  ];

  @override
  String get name => 'euc-kr';

  @override
  Converter<String, List<int>> get encoder => const _EucKrEncoder();

  @override
  Converter<List<int>, String> get decoder => const _EucKrDecoder();

  /// 编码表：Unicode 码位 -> EUC-KR 码（懒加载）
  static Map<int, int> get encodeMap => _encodeMap ??= _parse(eucKrEncodeTable);

  /// 解码表：EUC-KR 码 -> Unicode 码位（懒加载）
  static Map<int, int> get decodeMap => _decodeMap ??= _parse(eucKrDecodeTable);

  /// 可作首字节的字节集合（懒加载）
  ///
  /// 对应 JDK 的 `b2c[b] != B2C_UNMAPPABLE`。范围大致是 `0xA1-0xFD`，但
  /// **不含 `0xAD-0xAF`、`0xC9`、`0xFE`**——这几个字节在 JDK 里整行都是
  /// 「不可映射」，解码失败时判定「吃 1 个还是 2 个字节」要用它。
  static Set<int> get leadBytes => _leadBytes ??= {
    for (var i = 0; i < eucKrLeadBytes.length; i += 2)
      int.parse(eucKrLeadBytes.substring(i, i + 2), radix: 16),
  };

  /// 单字节表：字节 -> Unicode 码位（懒加载）
  ///
  /// 对应 JDK 的 `b2cSB`。EUC-KR 是 ASCII 兼容的，实测只有 `0x00-0x7F`
  /// 的恒等映射，`0x80-0xFF` 全部不可映射。
  static Map<int, int> get singleMap =>
      _singleMap ??= _parse(eucKrSingleTable, keyWidth: 2, valueWidth: 2);

  static Map<int, int>? _encodeMap;
  static Map<int, int>? _decodeMap;
  static Set<int>? _leadBytes;
  static Map<int, int>? _singleMap;

  /// 解析 `euc_kr_table.dart` 里的紧凑十六进制串
  static Map<int, int> _parse(
    String table, {
    int keyWidth = 4,
    int valueWidth = 4,
  }) {
    final step = keyWidth + valueWidth;
    final map = <int, int>{};
    for (var i = 0; i < table.length; i += step) {
      map[int.parse(table.substring(i, i + keyWidth), radix: 16)] = int.parse(
        table.substring(i + keyWidth, i + step),
        radix: 16,
      );
    }
    return map;
  }

  /// 是否由 [name] 指定的 EUC-KR（忽略大小写）
  static bool isEucKr(String? name) {
    if (name == null) return false;
    final lower = name.toLowerCase().trim();
    return names.contains(lower);
  }
}

/// EUC-KR 编码器
class _EucKrEncoder extends Converter<String, List<int>> {
  const _EucKrEncoder();

  @override
  List<int> convert(String input, [int start = 0, int? end]) {
    end = RangeError.checkValidRange(start, end, input.length);
    final map = EucKrCodec.encodeMap;
    final units = input.codeUnits;
    final out = <int>[];
    var i = start;
    while (i < end) {
      final unit = units[i];
      int? code;
      if (_isLeadSurrogate(unit) &&
          i + 1 < end &&
          _isTailSurrogate(units[i + 1])) {
        // 代理对：EUC-KR 只覆盖 BMP，必然不可映射（JDK 同样只出一个替换字符）
        code = null;
        i += 2;
      } else {
        code = map[unit];
        i += 1;
      }
      if (code == null) {
        // JDK CharsetEncoder 的默认 replacement
        out.add(0x3F);
      } else if (code <= 0xFF) {
        out.add(code);
      } else {
        out.add(code >> 8);
        out.add(code & 0xFF);
      }
    }
    return out;
  }

  @override
  StringConversionSink startChunkedConversion(Sink<List<int>> sink) =>
      StringConversionSink.from(_EncodeBridge(sink));
}

/// 把 [Sink] `<List<int>>` 适配成 `StringConversionSink.from` 需要的 `Sink<String>`
class _EncodeBridge implements Sink<String> {
  final Sink<List<int>> _out;

  _EncodeBridge(this._out);

  @override
  void add(String data) => _out.add(const _EucKrEncoder().convert(data));

  @override
  void close() => _out.close();
}

/// EUC-KR 解码器
///
/// 逐条对应 JDK `sun.nio.cs.DoubleByte.Decoder.decodeArrayLoop` +
/// `crMalformedOrUnmappable`（`b2Min = 0xA1`、`b2Max = 0xFE`）：
///
/// 1. `b1` 在单字节表里有映射（只有 `0x00-0x7F` 恒等）-> 写字符，消耗 1
/// 2. 已经到输入末尾（`sl - sp < 2`）-> 一个 U+FFFD，消耗 1
///    （JDK 这里返回 UNDERFLOW，`CharsetDecoder.decode` 在 `endOfInput` 时
///    改成 `malformedForLength(剩余字节数)`）
/// 3. `b2` 不在 `0xA1-0xFE`，或双字节查表未命中 -> 走 `crMalformedOrUnmappable`：
///    - `b1` 不是首字节 / `b2` 是首字节 / `b2` 有单字节映射
///      -> `malformedForLength(1)`：一个 U+FFFD，**只消耗 1**
///    - 否则 -> `unmappableForLength(2)`：一个 U+FFFD，**消耗 2**
/// 4. 命中 -> 写字符，消耗 2
///
/// 第 3 条是 EUC-KR 比 Big5 规整的地方：只要 `b2` 落在 `0x80-0xA0` 或 `0xFF`
/// 且 `b1` 是合法首字节，两个字节会被**一起吃掉**（Big5 也是这样），
/// 但 `b2` 本身是首字节时（例如 `A2 E9`，`0xE9` 是首字节）只吃掉 1 个，
/// 剩下的 `E9` 会再解一次 —— 所以 `A2 E9` 解出**两个** U+FFFD 而不是一个。
class _EucKrDecoder extends Converter<List<int>, String> {
  const _EucKrDecoder();

  @override
  String convert(List<int> input, [int start = 0, int? end]) {
    end = RangeError.checkValidRange(start, end, input.length);
    final pairs = EucKrCodec.decodeMap;
    final leads = EucKrCodec.leadBytes;
    final single = EucKrCodec.singleMap;
    final sb = StringBuffer();
    var i = start;
    while (i < end) {
      final b1 = input[i] & 0xFF;
      final c = single[b1];
      if (c != null) {
        sb.writeCharCode(c);
        i += 1;
        continue;
      }
      if (end - i < 2) {
        // 结尾孤立的字节
        sb.writeCharCode(0xFFFD);
        i += 1;
        continue;
      }
      final b2 = input[i + 1] & 0xFF;
      final mapped = (b2 >= 0xA1 && b2 <= 0xFE) ? pairs[(b1 << 8) | b2] : null;
      if (mapped == null) {
        // crMalformedOrUnmappable
        if (!leads.contains(b1) ||
            leads.contains(b2) ||
            single.containsKey(b2)) {
          sb.writeCharCode(0xFFFD);
          i += 1;
        } else {
          sb.writeCharCode(0xFFFD);
          i += 2;
        }
        continue;
      }
      sb.writeCharCode(mapped);
      i += 2;
    }
    return sb.toString();
  }

  @override
  ByteConversionSink startChunkedConversion(Sink<String> sink) =>
      ByteConversionSink.from(_DecodeBridge(sink));
}

/// 把 `Sink<String>` 适配成 `ByteConversionSink.from` 需要的 `Sink<List<int>>`
class _DecodeBridge implements Sink<List<int>> {
  final Sink<String> _out;

  _DecodeBridge(this._out);

  @override
  void add(List<int> data) => _out.add(const _EucKrDecoder().convert(data));

  @override
  void close() => _out.close();
}

bool _isLeadSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

bool _isTailSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
