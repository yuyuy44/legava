import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/book/content_edit_projection.dart';

void main() {
  const image = '<img src="a.jpg">';

  group('ContentEditProjection', () {
    test('隐藏图片标记后文本只剩可见内容', () {
      final p = ContentEditProjection('甲$image乙');
      expect(p.text, '甲乙');
      expect(p.raw, '甲$image乙');
    });

    test('无图片时文本与原文一致', () {
      final p = ContentEditProjection('甲乙丙');
      expect(p.text, '甲乙丙');
      expect(p.displayOffset(2), 2);
      expect(p.rawOffset(2), 2);
    });

    test('显示坐标与原始坐标可逆映射', () {
      final p = ContentEditProjection('甲$image乙');
      // 图片起点 1，长度 image.length
      expect(p.displayOffset(1), 1);
      expect(p.displayOffset(1 + image.length), 1);
      expect(p.displayOffset(2 + image.length), 2);

      expect(p.rawOffset(0), 0);
      expect(p.rawOffset(1), 1 + image.length);
      expect(p.rawOffset(2), 2 + image.length);
    });

    test('rawOffset 的 afterImages 参数控制落点', () {
      final p = ContentEditProjection('甲$image乙');
      // 落在图片起点前：afterImages=false 时不越过图片
      expect(p.rawOffset(1, afterImages: false), 1);
      expect(p.rawOffset(1, afterImages: true), 1 + image.length);
    });

    test('替换可见文字时保留区间内的图片标记', () {
      final p = ContentEditProjection('甲$image乙');
      // 删掉全部可见文字「甲乙」，图片标记应被放回
      final result = p.replace(0, p.text.length, '');
      expect(result, image);
    });

    test('替换不跨越图片时正常拼接', () {
      final p = ContentEditProjection('甲$image乙');
      final result = p.replace(0, 1, 'A');
      expect(result, 'A$image乙');
    });

    test('多张图片连续与分散都能正确映射', () {
      final p = ContentEditProjection('$image甲$image乙');
      expect(p.text, '甲乙');
      // rawOffset(0) 默认 afterImages=true，会越过开头的图片
      expect(p.rawOffset(0), image.length);
      expect(p.rawOffset(0, afterImages: false), 0);
      expect(p.replace(0, 2, ''), '$image$image');
    });

    test('越界区间抛异常', () {
      final p = ContentEditProjection('甲$image乙');
      expect(() => p.replace(0, 3, 'x'), throwsArgumentError);
    });
  });
}
