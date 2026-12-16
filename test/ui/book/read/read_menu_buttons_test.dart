import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('阅读菜单按钮宽度按数量动态分配', () {
    final src = File('lib/ui/book/read/read_menu.dart').readAsStringSync();
    final start = src.indexOf('Widget _buildFunctionButtons(');
    final end = src.indexOf('/// 构建菜单按钮（ll_catalog', start);
    final section = src.substring(start, end);
    expect(section.contains('LayoutBuilder('), isTrue);
    expect(section.contains('buttonCount'), isTrue);
    expect(section.contains('constraints.maxWidth / buttonCount'), isTrue);
    expect(section.contains('clamp(44.0, 80.0)'), isTrue);

    final buttonStart = src.indexOf('Widget _buildMenuButton({');
    final button = src.substring(buttonStart, buttonStart + 600);
    expect(button.contains('width: 60'), isFalse);
    expect(button.contains('width: double.infinity'), isTrue);
  });
}
