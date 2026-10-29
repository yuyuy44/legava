import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/chinese_rust.dart';
import 'package:legava/utils/chinese_utils.dart';
import 'package:legava/utils/rust_lib.dart';

/// 简繁转换（Rust / hanconv，OpenCC 词典）
///
/// 原生库缺失时整组跳过。
void main() {
  final available = RustLib.isAvailable;

  group('Rust 简繁转换', () {
    test('词组级转换（逐字表做不到）', () {
      // 逐字表只能得到「頭發」，OpenCC 词典才能给「頭髮」
      expect(ChineseRust.s2t('头发'), '頭髮');
      expect(ChineseRust.t2s('頭髮'), '头发');
    }, skip: !available);

    test('整句转换', () {
      expect(ChineseRust.s2t('这是一段简体中文，用于测试转换。'), '這是一段簡體中文，用於測試轉換。');
      expect(ChineseRust.t2s('這是一段繁體中文，用於測試轉換。'), '这是一段繁体中文，用于测试转换。');
    }, skip: !available);

    test('台湾变体：s2tw 走字形，s2twp 才带词组', () {
      expect(ChineseRust.convert('软件', 's2tw'), '軟件');
      expect(ChineseRust.convert('软件', 's2twp'), '軟體');
      expect(ChineseRust.convert('軟體', 'tw2s'), '软体');
      expect(ChineseRust.convert('軟體', 'tw2sp'), '软件');
    }, skip: !available);

    test('未知类型 / 空串返回 null', () {
      expect(ChineseRust.convert('中文', 'no-such-kind'), isNull);
      expect(ChineseRust.s2t(''), isNull);
    }, skip: !available);
  });

  group('ChineseUtils 端到端', () {
    test('同步与异步入口结果一致', () async {
      const traditional = '頭髮';
      expect(
        ChineseUtils.t2s(traditional),
        await ChineseUtils.t2sConvert(traditional),
      );
      expect(ChineseUtils.s2t('头发'), '頭髮');
      expect(await ChineseUtils.s2tConvert('头发'), '頭髮');
    }, skip: !available);

    test('排除列表内的词保持原样', () {
      // 「雪梨」在排除列表里（地区惯用语），不应被转成「雪梨」以外的形式
      final converted = ChineseUtils.t2s('我到雪梨旅遊');
      expect(converted.contains('雪梨'), isTrue);
    }, skip: !available);
  });
}
