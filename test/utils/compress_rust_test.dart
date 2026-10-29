import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/compress_rust.dart';
import 'package:legava/utils/rust_lib.dart';

/// Rust 解压
///
/// 原生库缺失时整组跳过（`tool/build_rust.ps1` 没跑过的环境）。
void main() {
  final available = RustLib.isAvailable;

  const text = '解压测试：中文与英文混排 payload 0123456789，长度足够触发多块读取。';
  final raw = Uint8List.fromList(utf8.encode(text));

  group('Rust 解压', () {
    test('gzip', () {
      final gz = Uint8List.fromList(gzip.encode(raw));
      expect(RustCompress.decompress(gz, 'gzip'), raw);
    }, skip: !available);

    test('zlib', () {
      final zl = Uint8List.fromList(zlib.encode(raw));
      expect(RustCompress.decompress(zl, 'zlib'), raw);
    }, skip: !available);

    test('裸 deflate', () {
      final def = Uint8List.fromList(ZLibCodec(raw: true).encode(raw));
      expect(RustCompress.decompress(def, 'deflate'), raw);
    }, skip: !available);

    test('brotli', () {
      // 用 node zlib.brotliCompressSync 预生成的字节（Dart 侧只有解码器）
      const hex =
          '8b1e80e8a7a3e58e8be6b58be8af95efbc9ae4b8ade69687e4b88ee88bb1e69687e6b7b7e68e92'
          '2062726f746c69207061796c6f6164203031323334353637383903';
      final out = RustCompress.decompress(_hex(hex), 'br');
      expect(out, isNotNull);
      expect(utf8.decode(out!), contains('brotli payload'));
    }, skip: !available);

    test('1MB 数据', () {
      final big = Uint8List.fromList(
        List<int>.generate(1024 * 1024, (i) => i % 251),
      );
      final out = RustCompress.decompress(
        Uint8List.fromList(gzip.encode(big)),
        'gzip',
      );
      expect(out?.length, big.length);
      expect(out?[12345], big[12345]);
    }, skip: !available);

    test('损坏数据 / 未知算法 / 空输入返回 null', () {
      expect(RustCompress.decompress(Uint8List.fromList([1, 2, 3]), 'gzip'),
          isNull);
      expect(RustCompress.decompress(raw, 'zstd'), isNull);
      expect(RustCompress.decompress(Uint8List(0), 'gzip'), isNull);
    }, skip: !available);

    test('按 Content-Encoding 分派（多段取最后一段）', () {
      final gz = Uint8List.fromList(gzip.encode(raw));
      expect(RustCompress.decompressByContentEncoding(gz, 'gzip'), raw);
      expect(RustCompress.decompressByContentEncoding(gz, 'identity'), isNull);
    }, skip: !available);
  });
}

Uint8List _hex(String s) {
  final out = Uint8List(s.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(s.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}
