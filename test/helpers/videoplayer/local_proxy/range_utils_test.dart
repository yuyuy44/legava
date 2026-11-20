import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/videoplayer/local_proxy/range_utils.dart';

void main() {
  const total = 1000;

  group('parseRangeHeader', () {
    test('无 Range 头返回全量', () {
      final result = RangeUtils.parseRangeHeader(null, total);
      expect(result.range, isNull);
      expect(result.isUnsatisfiable, isFalse);
    });

    test('bytes=0-99', () {
      final result = RangeUtils.parseRangeHeader('bytes=0-99', total);
      expect(result.range, const ByteRange(0, 100));
    });

    test('bytes=100- 到末尾', () {
      final result = RangeUtils.parseRangeHeader('bytes=100-', total);
      expect(result.range, const ByteRange(100, 1000));
    });

    test('bytes=-500 后缀范围', () {
      final result = RangeUtils.parseRangeHeader('bytes=-500', total);
      expect(result.range, const ByteRange(500, 1000));
    });

    test('后缀大于总长取全部', () {
      final result = RangeUtils.parseRangeHeader('bytes=-5000', total);
      expect(result.range, const ByteRange(0, 1000));
    });

    test('越界 end 钳制到 total', () {
      final result = RangeUtils.parseRangeHeader('bytes=900-2000', total);
      expect(result.range, const ByteRange(900, 1000));
    });

    test('非法与不满足返回 416', () {
      for (final h in [
        'items=0-9',
        'bytes=abc',
        'bytes=1000-',
        'bytes=500-100',
        'bytes=-0',
      ]) {
        final result = RangeUtils.parseRangeHeader(h, total);
        expect(result.isUnsatisfiable, isTrue, reason: h);
      }
      expect(RangeUtils.parseRangeHeader('bytes=0-', 0).isUnsatisfiable, isTrue);
    });

    test('多段取第一段', () {
      final result = RangeUtils.parseRangeHeader('bytes=0-9,20-29', total);
      expect(result.range, const ByteRange(0, 10));
    });
  });

  test('buildContentRange 的 end 为含端点', () {
    expect(
      RangeUtils.buildContentRange(const ByteRange(0, 100), total),
      'bytes 0-99/1000',
    );
  });

  group('覆盖区间合并与命中', () {
    test('重叠与相邻合并', () {
      final merged = RangeUtils.mergeCoverage([
        const ByteRange(100, 200),
        const ByteRange(150, 250),
        const ByteRange(300, 400),
      ]);
      expect(merged, [
        const ByteRange(100, 250),
        const ByteRange(300, 400),
      ]);
    });

    test('完全覆盖判定', () {
      final coverage = [
        const ByteRange(100, 250),
        const ByteRange(300, 400),
      ];
      expect(
        RangeUtils.isFullyCovered(const ByteRange(120, 200), coverage),
        isTrue,
      );
      expect(
        RangeUtils.isFullyCovered(const ByteRange(200, 350), coverage),
        isFalse,
        reason: '250-300 缺口',
      );
    });
  });
}
