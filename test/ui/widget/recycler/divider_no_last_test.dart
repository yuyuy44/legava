import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/recycler/divider_no_last.dart';

void main() {
  group('noLastDivider', () {
    test('非最后一项返回分割线', () {
      final widget = noLastDivider(index: 0, itemCount: 3);
      expect(widget, isA<Divider>());
    });

    test('最后一项不显示分割线', () {
      final widget = noLastDivider(index: 2, itemCount: 3);
      expect(widget, isA<SizedBox>());
    });

    test('仅有单项时不显示分割线', () {
      final widget = noLastDivider(index: 0, itemCount: 1);
      expect(widget, isA<SizedBox>());
    });

    test('自定义分割线被原样返回', () {
      const custom = Divider(color: Colors.red, height: 8);
      final widget = noLastDivider(index: 0, itemCount: 3, divider: custom);
      expect(widget, same(custom));
    });

    test('倒数第二项仍显示分割线（边界）', () {
      // index = itemCount - 2 仍应显示
      final widget = noLastDivider(index: 1, itemCount: 3);
      expect(widget, isA<Divider>());
    });
  });

  group('DividerNoLast', () {
    test('可创建绘制器', () {
      const decoration = DividerNoLast();
      expect(decoration.createBoxPainter(), isA<BoxPainter>());
    });

    test('默认方向为垂直', () {
      const decoration = DividerNoLast();
      expect(decoration.orientation, DividerOrientation.vertical);
    });
  });
}
