import 'dart:io';
import 'dart:ui' show PaintingStyle;

import 'package:code_forge/code_forge.dart';
import 'package:flutter_test/flutter_test.dart';

/// 上游 11.8.0 把括号高亮默认改成 fill，本端补偿成原来的描边外观。
void main() {
  test('code_forge 默认仍是 fill，本端显式传 stroke', () {
    expect(BracketPairStyle().style, PaintingStyle.fill);
    final src = File('lib/ui/widget/code/code_view.dart').readAsStringSync();
    expect(src.contains('bracketPairStyle: BracketPairStyle('), isTrue);
    expect(src.contains('style: PaintingStyle.stroke'), isTrue);
  });

  test('本端未使用 11.8.0 改名的查找高亮旧 API', () {
    final src = File('lib/ui/widget/code/code_view.dart').readAsStringSync();
    expect(src.contains('matchHighlightStyle'), isFalse);
    expect(src.contains('MatchHighlightStyle'), isFalse);
  });
}
