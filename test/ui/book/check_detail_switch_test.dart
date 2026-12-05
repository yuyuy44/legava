// 详细校验信息开关：必须控制实际有差异的内容（完整日志）
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('详细校验开关控制完整日志显示', () {
    final src = File(
      'lib/ui/book/source/manage/book_source_check_dialogs.dart',
    ).readAsStringSync();
    expect(
      RegExp(r'checkDetailFullMessage\s*&&\s*fullLog\.isNotEmpty')
          .hasMatch(src),
      isTrue,
      reason: '开关必须控制真正有差异的完整日志块',
    );
    // error 不应再受开关控制（构造时已拼成单行，split 恒等原文）
    final errorBlock = src.substring(src.indexOf("error.split('\\n').first"));
    expect(errorBlock.contains('AppConfig.instance.checkDetailFullMessage'), isFalse);
  });
}
