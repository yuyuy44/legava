import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/api/return_data.dart';
import '../helpers/i18n_test_helper.dart';

void main() {
  setUp(() {
    initTestI18n();
  });

  group('ReturnData', () {
    test('默认状态为失败且带默认错误信息', () {
      final data = ReturnData();
      expect(data.isSuccess, isFalse);
      expect(data.errorMsg, isNotEmpty);
      expect(data.data, isNull);
    });

    test('setErrorMsg 返回自身以支持链式调用', () {
      final data = ReturnData();
      final returned = data.setErrorMsg('出错了');

      expect(returned, same(data), reason: '应返回同一实例以支持链式调用');
      expect(data.isSuccess, isFalse);
      expect(data.errorMsg, '出错了');
    });

    test('setData 置为成功态并清空错误信息', () {
      final data = ReturnData();
      final returned = data.setData({'a': 1});

      expect(returned, same(data));
      expect(data.isSuccess, isTrue);
      expect(data.errorMsg, isEmpty, reason: '成功时错误信息应被清空');
      expect(data.data, {'a': 1});
    });

    test('toJson / fromJson 往返一致', () {
      final original = ReturnData()..setData({
        'name': 'Legado',
        'count': 1,
      });

      final restored = ReturnData.fromJson(original.toJson());

      expect(restored.isSuccess, original.isSuccess);
      expect(restored.errorMsg, original.errorMsg);
      expect(restored.data, original.data);
    });

    test('fromJson 对空 Map 回退到默认值', () {
      final restored = ReturnData.fromJson(<String, dynamic>{});

      expect(restored.isSuccess, isFalse);
      expect(restored.errorMsg, isNotEmpty, reason: '缺失 errorMsg 应回退默认文案');
      expect(restored.data, isNull);
    });
  });
}
