import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/svg_utils.dart';

void main() {
  group('SvgSize', () {
    test('保存宽高', () {
      const size = SvgSize(100, 200);
      expect(size.width, 100);
      expect(size.height, 200);
    });

    test('toString 输出可读格式', () {
      expect(const SvgSize(1, 2).toString(), 'SvgSize(1, 2)');
    });

    test('支持零尺寸', () {
      expect(const SvgSize(0, 0).width, 0);
    });
  });
}
