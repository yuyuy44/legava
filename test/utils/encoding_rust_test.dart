import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/encoding_rust.dart';
import 'package:legava/utils/rust_lib.dart';

/// Rust 编码探测/编解码
///
/// 原生库缺失时整组跳过——`tool/build_rust.ps1` 没跑过、或 iOS/Android 还没
/// 链接静态库的环境下，这些用例本来就不该有结论。
void main() {
  final available = RustLib.isAvailable;

  Uint8List bytes(List<int> v) => Uint8List.fromList(v);

  group('Rust 编解码', () {
    // 硬编码字节，避免「自己编、自己解」的循环验证
    const gbkZhongWen = [0xD6, 0xD0, 0xCE, 0xC4]; // GBK「中文」
    const big5ZhongWen = [0xA4, 0xA4, 0xA4, 0xE5]; // Big5「中文」

    test('GBK 解码', () {
      expect(RustEncoding.decode(bytes(gbkZhongWen), 'GBK'), '中文');
    }, skip: !available);

    test('Big5 解码', () {
      expect(RustEncoding.decode(bytes(big5ZhongWen), 'Big5'), '中文');
    }, skip: !available);

    test('GBK 编码', () {
      expect(RustEncoding.encode('中文', 'GBK'), gbkZhongWen);
    }, skip: !available);

    test('Big5 编码', () {
      expect(RustEncoding.encode('中文', 'Big5'), big5ZhongWen);
    }, skip: !available);

    test('Shift_JIS 往返', () {
      final encoded = RustEncoding.encode('日本語のテスト', 'shift_jis');
      expect(encoded, isNotNull);
      expect(RustEncoding.decode(encoded!, 'shift_jis'), '日本語のテスト');
    }, skip: !available);

    test('未知编码名按 UTF-8 兜底，supports 返回 false', () {
      expect(RustEncoding.supports('no-such-charset'), isFalse);
      // 直接解码时按 UTF-8 处理（与上游 Charset.forName 失败时的兜底一致）；
      // 上层 AppCharset 会先用 supports 判断，不会走到这里。
      expect(RustEncoding.decode(bytes([0x41, 0x42]), 'no-such-charset'), 'AB');
    }, skip: !available);
  });

  group('Rust 编码探测（chardetng）', () {
    const simplified = '这是一段用于测试编码探测的中文文本，包含标点符号，长度足够让统计模型给出稳定结果。';
    const traditional = '這是一段用於測試編碼探測的繁體中文文本，長度足夠讓統計模型給出穩定結果。';

    test('GBK 页面探测为 GBK 且可解码', () {
      final gbk = RustEncoding.encode(simplified, 'GBK')!;
      final detected = RustEncoding.detect(gbk);
      expect(detected, 'GBK');
      expect(RustEncoding.decode(gbk, detected!), simplified);
    }, skip: !available);

    test('Big5 页面探测为 Big5', () {
      final big5 = RustEncoding.encode(traditional, 'Big5')!;
      expect(RustEncoding.detect(big5), 'Big5');
    }, skip: !available);

    test('UTF-8 页面探测为 UTF-8', () {
      final utf8Bytes = Uint8List.fromList(utf8.encode(simplified));
      expect(RustEncoding.detect(utf8Bytes), 'UTF-8');
    }, skip: !available);

    test('空输入返回 null', () {
      expect(RustEncoding.detect(Uint8List(0)), isNull);
    }, skip: !available);
  });

  group('AppCharset 接入', () {
    test('Dart 包不支持的编码由 Rust 补上（GB18030）', () {
      final encoding = AppCharset.getByName('gb18030');
      expect(encoding, isNotNull);
      const text = '这是一段用于测试 GB18030 的中文文本，长度足够。';
      final encoded = RustEncoding.encode(text, 'gb18030')!;
      expect(encoding!.decode(encoded), text);
    }, skip: !available);

    test('原有编码不受影响（GBK / Big5 仍可取到）', () {
      expect(AppCharset.getByName('gbk'), isNotNull);
      expect(AppCharset.getByName('big5'), isNotNull);
    });

    test('真正未知的编码仍返回 null', () {
      expect(AppCharset.getByName('no-such-charset'), isNull);
    });
  });
}
