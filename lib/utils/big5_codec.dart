/// Big5 编解码器
///
/// 原项目跑在 Android JVM 上，书源声明的编码名直接交给 `Charset.forName`，
/// 编解码全部由 **JDK 的 Big5** 决定。legava 用的 `charset` 包不支持 Big5
/// （`Charset.getByName('BIG5')` 会静默回退 UTF-8），而 pub 上的第三方 Big5
/// 实现与 JDK **不是同一张表**（实测 `dart3_big5`：13831 个可映射码位里
/// 287 处不一致、3083 处假映射，且查不到映射时直接截断整串）。
///
/// 所以这里用**从本机 JDK 25 导出**的码表（见 `big5_table.dart`），
/// 保证与原项目逐字节一致。背景见 `legava_architecture_review.md` 待办 25-A。
///
/// 两个关键语义都按 JDK 默认的 `CodingErrorAction.REPLACE` 实现：
/// - 编码：目标字符集表示不了的字符 -> `?`（`0x3F`）
/// - 解码：非法 / 无法映射的字节 -> U+FFFD
library;

import 'dart:convert';

import 'package:legava/utils/big5_table.dart';

/// Big5 编解码器
class Big5Codec extends Encoding {
  const Big5Codec();

  /// 单例（`Encoding` 本身是不可变无状态的类型，复用一个即可）
  static const Big5Codec instance = Big5Codec();

  /// 本 codec 能认的编码名（`Charset.forName` 大小写不敏感，这里统一小写比对）
  ///
  /// **不含 `big5-hkscs`**：JDK 里 `Big5-HKSCS` 是**另一张表**（香港增补字符集），
  /// 与 `Big5` 不同，不能拿这里的码表顶替。书源 / `CharsetDetector` 只会产出
  /// `Big5`，所以只覆盖这两个别名。
  static const List<String> names = ['big5', 'csbig5'];

  @override
  String get name => 'big5';

  @override
  Converter<String, List<int>> get encoder => const _Big5Encoder();

  @override
  Converter<List<int>, String> get decoder => const _Big5Decoder();

  /// 编码表：Unicode 码位 -> Big5 码（懒加载）
  static Map<int, int> get encodeMap => _encodeMap ??= _parse(big5EncodeTable);

  /// 解码表：Big5 码 -> Unicode 码位（懒加载）
  static Map<int, int> get decodeMap => _decodeMap ??= _parse(big5DecodeTable);

  /// 只消耗 **1 个字节**的 Big5 码集合（懒加载）
  ///
  /// 这些组合 JDK 判为 malformed2：首字节单独替换成一个 U+FFFD，**尾字节留给下一轮**。
  /// 证据：`A3 CD` -> `FFFD FFFD`，而 `A3 CD 55` -> `FFFD 7084`
  ///（第二个 FFFD 其实来自「CD 是 lead 但已到末尾」，7084 才是 `CD 55` 的解）。
  static Set<int> get malformed2Set =>
      _malformed2Set ??= _parseSingle(big5DecodeMalformed2);

  static Map<int, int>? _encodeMap;
  static Map<int, int>? _decodeMap;
  static Set<int>? _malformed2Set;

  /// 解析 `big5_table.dart` 里的紧凑十六进制串：每 8 个字符一组（key+value）
  static Map<int, int> _parse(String table) {
    final map = <int, int>{};
    for (var i = 0; i < table.length; i += 8) {
      map[int.parse(table.substring(i, i + 4), radix: 16)] =
          int.parse(table.substring(i + 4, i + 8), radix: 16);
    }
    return map;
  }

  /// 解析每 4 个字符一组的十六进制串（只有 key）
  static Set<int> _parseSingle(String table) {
    final set = <int>{};
    for (var i = 0; i < table.length; i += 4) {
      set.add(int.parse(table.substring(i, i + 4), radix: 16));
    }
    return set;
  }

  /// 是否由 [name] 指定的 Big5（忽略大小写）
  static bool isBig5(String? name) {
    if (name == null) return false;
    final lower = name.toLowerCase().trim();
    return names.contains(lower);
  }
}

/// Big5 编码器
class _Big5Encoder extends Converter<String, List<int>> {
  const _Big5Encoder();

  @override
  List<int> convert(String input, [int start = 0, int? end]) {
    end = RangeError.checkValidRange(start, end, input.length);
    final map = Big5Codec.encodeMap;
    final units = input.codeUnits;
    final out = <int>[];
    var i = start;
    while (i < end) {
      final unit = units[i];
      int? code;
      if (_isLeadSurrogate(unit) && i + 1 < end && _isTailSurrogate(units[i + 1])) {
        // 代理对：Big5 只覆盖 BMP，必然不可映射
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
  void add(String data) => _out.add(const _Big5Encoder().convert(data));

  @override
  void close() => _out.close();
}

/// Big5 解码器
class _Big5Decoder extends Converter<List<int>, String> {
  const _Big5Decoder();

  /// 解码规则是**实测**出来的（不是从 Big5 标准推的），逐条对过 JDK 25：
  ///
  /// - `b1 <= 0x7F`：单字节区，与 ASCII 一致，消耗 1
  /// - `b1` 是 lead（实测 `0xA1-0xF9`，**不含 0xC8**）：
  ///   - 末尾没有下一字节 -> 一个 U+FFFD，消耗 1
  ///   - 尾字节合法（`0x40-0x7E` / `0xA1-0xFE`）：查表，命中写字符；
  ///     未命中写一个 U+FFFD（少数组合写两个，见 `big5DecodeDoubleFffd`），消耗 2
  ///   - 尾字节 `0x80-0xA0` 或 `0xFF`：JDK 会**把这个字节一起吃掉**，
  ///     只写一个 U+FFFD，消耗 2
  ///   - 尾字节 `0x00-0x3F` 或 `0x7F`：JDK 只消耗首字节写一个 U+FFFD，
  ///     尾字节留给下一轮（所以 `A1 7F` 解成 `FFFD 007F`）
  /// - 其余高位字节（`0x80-0xA0`、`0xC8`、`0xFA-0xFF`）：一个 U+FFFD，消耗 1
  @override
  String convert(List<int> input, [int start = 0, int? end]) {
    end = RangeError.checkValidRange(start, end, input.length);
    final map = Big5Codec.decodeMap;
    final malformed2 = Big5Codec.malformed2Set;
    final sb = StringBuffer();
    var i = start;
    while (i < end) {
      final b1 = input[i];
      if (b1 <= 0x7F) {
        sb.writeCharCode(b1);
        i += 1;
        continue;
      }
      if (!_isLead(b1)) {
        // 非 lead 的高位字节
        sb.writeCharCode(0xFFFD);
        i += 1;
        continue;
      }
      if (i + 1 >= end) {
        // 结尾孤立的 lead
        sb.writeCharCode(0xFFFD);
        i += 1;
        continue;
      }
      final b2 = input[i + 1];
      final legalTail = (b2 >= 0x40 && b2 <= 0x7E) || (b2 >= 0xA1 && b2 <= 0xFE);
      if (legalTail) {
        final key = (b1 << 8) | b2;
        final code = map[key];
        if (code != null) {
          sb.writeCharCode(code);
          i += 2;
        } else if (malformed2.contains(key)) {
          // 首字节单独替换，尾字节留给下一轮继续解
          sb.writeCharCode(0xFFFD);
          i += 1;
        } else {
          sb.writeCharCode(0xFFFD);
          i += 2;
        }
        continue;
      }
      if ((b2 >= 0x80 && b2 <= 0xA0) || b2 == 0xFF) {
        // JDK 吃掉尾字节
        sb.writeCharCode(0xFFFD);
        i += 2;
        continue;
      }
      // 0x00-0x3F / 0x7F：只消耗首字节，尾字节留给下一轮
      sb.writeCharCode(0xFFFD);
      i += 1;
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
  void add(List<int> data) => _out.add(const _Big5Decoder().convert(data));

  @override
  void close() => _out.close();
}

/// Big5 的首字节（lead）范围，实测自 JDK：**不含 0xC8**
bool _isLead(int b1) => b1 >= 0xA1 && b1 <= 0xF9 && b1 != 0xC8;

bool _isLeadSurrogate(int unit) => unit >= 0xD800 && unit <= 0xDBFF;

bool _isTailSurrogate(int unit) => unit >= 0xDC00 && unit <= 0xDFFF;
