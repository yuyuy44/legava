import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_charset.dart';

/// 导出服务的编码解析：必须走统一的 AppCharset，Big5 不再回退 UTF-8
void main() {
  test('_getEncoding 委托 AppCharset，不再手写 switch', () {
    final source = File(
      'lib/services/export_book_service.dart',
    ).readAsStringSync();
    expect(source.contains('AppCharset.getByName(charset, utf8)'), isTrue);
    expect(source.contains('BIG5 暂不支持，回退到 UTF-8'), isFalse);
    // 不能把 Big5-HKSCS 顶替成 Big5（JDK 里是另一张表）
    expect(source.contains("case 'BIG5-HKSCS':"), isFalse);
    expect(source.contains('package:legava/utils/app_charset.dart'), isTrue);
  });

  test('Big5 别名走项目自带码表，繁体字导出不乱码', () {
    for (final name in ['BIG5', 'big5', 'csBig5']) {
      final encoding = AppCharset.getByName(name);
      expect(encoding?.name, 'big5', reason: name);
      expect(encoding?.encode('中文'), [0xA4, 0xA4, 0xA4, 0xE5]);
      expect(encoding?.decode([0xA4, 0xA4, 0xA4, 0xE5]), '中文');
    }
  });

  test('Big5-HKSCS 不被当成 Big5，GBK 仍走 charset 包', () {
    expect(AppCharset.getByName('Big5-HKSCS')?.name, isNot('big5'));
    expect(AppCharset.getByName('GBK')?.name, 'gbk');
  });
}
