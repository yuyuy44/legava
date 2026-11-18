import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 正文/标题下划线开关从「只序列化」接通到绘制层
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('drawUnderline 按 isTitle 分别检查两个开关', () {
    final source = read('lib/view_models/read/page/entities/text_line.dart');
    final start = source.indexOf('void drawUnderline(Canvas canvas)');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 2400);
    expect(body.contains('isTitle ? !cfg.underlineTitleEnabled'), isTrue);
    expect(body.contains('!cfg.underlineBodyEnabled'), isTrue);
    // 守卫必须在画线之前，避免仍在画但透明
    final guard = body.indexOf('underlineTitleEnabled');
    // 注释里也提到 drawKind，必须用带括号的实际调用作为锚点
    final draw = body.indexOf('HighlightUnderlinePainter.drawKind(');
    expect(guard, lessThan(draw));
  });

  test('配置默认值与上游一致（两项均 true）', () {
    final config = read('lib/helpers/config/read_book_config.dart');
    expect(config.contains('this.underlineBodyEnabled = true'), isTrue);
    expect(config.contains('this.underlineTitleEnabled = true'), isTrue);
  });

  test('序列化仍保留两个字段（老配置迁移不受影响）', () {
    final config = read('lib/helpers/config/read_book_config.dart');
    expect(config.contains("'underlineBodyEnabled': underlineBodyEnabled"), isTrue);
    expect(config.contains("'underlineTitleEnabled': underlineTitleEnabled"), isTrue);
  });
}
