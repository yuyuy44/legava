import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/utils/custom_export_utils.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
  });

  group('verificationField', () {
    test('单个数字通过', () {
      expect(verificationField('8'), isTrue);
    });

    test('区间通过', () {
      expect(verificationField('1-5'), isTrue);
    });

    test('逗号分隔的混合表达式通过', () {
      expect(verificationField('1-5,8,10-18'), isTrue);
    });

    test('含非法片段时拒绝（须完全匹配）', () {
      // 前半段合法，但整体含非法字符——因为要求完全匹配，应拒绝
      expect(verificationField('1-5,x'), isFalse);
      expect(verificationField('abc'), isFalse);
    });

    test('首尾空白会导致拒绝', () {
      expect(verificationField(' 1-5'), isFalse);
      expect(verificationField('1-5 '), isFalse);
    });

    test('空字符串被拒绝', () {
      expect(verificationField(''), isFalse);
    });
  });

  group('enableCustomExport', () {
    test('默认配置下不启用', () {
      // 需同时满足 enableCustomExport=true 且 exportType==1
      expect(enableCustomExport(), isFalse);
    });
  });
}
