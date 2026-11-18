import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 书源编辑最大行数：从「只存不用」接通到弹窗编辑器
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('编辑器读取 sourceEditMaxLine，且与 expands 互斥', () {
    final source = read('lib/ui/book/source/edit/book_source_edit_adapter.dart');
    expect(source.contains('AppConfig.instance.sourceEditMaxLine'), isTrue);
    final start = source.indexOf('maxLines: AppConfig.instance.sourceEditMaxLine');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 500);
    expect(body.contains('0x7FFFFFFF'), isTrue);
    expect(body.contains('expands: AppConfig.instance.sourceEditMaxLine >='), isTrue);
  });

  test('注释说明与上游内联 EditText 形态差异', () {
    final source = read('lib/ui/book/source/edit/book_source_edit_adapter.dart');
    expect(source.contains('上游把 AppConfig.sourceEditMaxLine'), isTrue);
    expect(source.contains('预览 + 弹窗'), isTrue);
  });

  test('配置默认值与设置 UI 仍保持（10..99999，默认无限）', () {
    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('?? 0x7FFFFFFF'), isTrue);
    expect(config.contains('if (value < 10) return 0x7FFFFFFF'), isTrue);
    final ui = read('lib/ui/config/other_config_fragment.dart');
    expect(ui.contains("'source_edit_text_max_line'"), isTrue);
    expect(ui.contains('minValue: 10'), isTrue);
    expect(ui.contains('maxValue: 99999'), isTrue);
  });
}
