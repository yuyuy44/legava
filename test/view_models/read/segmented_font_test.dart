// 分段绘制字体一致性：挤压行回退系统字体会导致标点错位（iOS 真机复现）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('drawSegmented 的 span 与逐列路径继承同一字体', () {
    final src = read('lib/view_models/read/page/entities/text_line.dart');
    final start = src.indexOf('TextSpan _spanFor(String text)');
    final body = src.substring(start, start + 700);
    expect(body.contains('fontFamily: base?.fontFamily'), isTrue);
    expect(body.contains('fontFamilyFallback: base?.fontFamilyFallback'), isTrue);
    expect(body.contains('wordSpacing: base?.wordSpacing'), isTrue);
  });

  test('宽度校验与段绘制共用 _spanFor', () {
    final src = read('lib/view_models/read/page/entities/text_line.dart');
    expect(src.contains('text: _spanFor(text)'), isTrue);
    expect(src.contains('_drawSpanText(text, startX, canvas'), isTrue);
  });
}
