import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/ui/widget/text/edit_entity.dart';

void main() {
  group('EditEntity', () {
    test('保存传入的键、值与提示', () {
      final entity = EditEntity(key: 'bookSourceName', value: '起点', hint: '书源名称');

      expect(entity.key, 'bookSourceName');
      expect(entity.value, '起点');
      expect(entity.hint, '书源名称');
    });

    test('默认视图类型为 normal、最大行数为 5、值为 null', () {
      final entity = EditEntity(key: 'k', hint: 'h');

      expect(entity.viewType, ViewType.normal);
      expect(entity.maxLines, 5);
      expect(entity.value, isNull);
    });

    test('可指定为 checkBox 视图类型', () {
      final entity = EditEntity(key: 'k', hint: 'h', viewType: ViewType.checkBox);
      expect(entity.viewType, ViewType.checkBox);
    });

    test('可自定义最大行数', () {
      final entity = EditEntity(key: 'k', hint: 'h', maxLines: 10);
      expect(entity.maxLines, 10);
    });
  });

  group('ViewType 常量', () {
    test('normal 为 0、checkBox 为 1', () {
      expect(ViewType.normal, 0);
      expect(ViewType.checkBox, 1);
    });
  });
}
