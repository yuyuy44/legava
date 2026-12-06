import 'dart:io';
import 'dart:ui' show PaintingStyle;

import 'package:code_forge/code_forge.dart';
import 'package:flutter_test/flutter_test.dart';

/// 括号高亮对齐上游 TextMateColorScheme2 的半透明「选中括号」色。
void main() {
  test('按亮暗套用上游色值，且用半透明填充', () {
    // 12.2.0 修复了上游默认值误设为 fill 的问题；本端仍显式使用 fill，
    // 对齐上游 TextMateColorScheme2 的半透明「选中括号」色。
    expect(BracketPairStyle().style, PaintingStyle.stroke);
    final src = File('lib/ui/widget/code/code_view.dart').readAsStringSync();
    expect(src.contains('bracketPairStyle: BracketPairStyle('), isTrue);
    expect(src.contains('Color(0x60FFFFFF)'), isTrue, reason: '暗色 #60FFFFFF');
    expect(src.contains('Color(0x60000000)'), isTrue, reason: '亮色 #60000000');
    expect(
      RegExp(r'isDark\s*\?\s*const Color\(0x60FFFFFF\)').hasMatch(src),
      isTrue,
      reason: '色值必须跟随编辑器亮暗，不能写死一边',
    );
    expect(src.contains('PaintingStyle.fill'), isTrue);
    expect(src.contains('PaintingStyle.stroke'), isFalse);
  });

  test('本端未使用 11.8.0 改名的查找高亮旧 API', () {
    final src = File('lib/ui/widget/code/code_view.dart').readAsStringSync();
    expect(src.contains('matchHighlightStyle'), isFalse);
    expect(src.contains('MatchHighlightStyle'), isFalse);
  });
}
