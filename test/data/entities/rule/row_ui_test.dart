import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/rule/row_ui.dart';

void main() {
  group('RowUi.fromJson', () {
    test('补全字段解析', () {
      final r = RowUi.fromJson({
        'name': 'server',
        'type': RowUiType.select,
        'action': 'fn()',
        'chars': ['A', null, 'B'],
        'default': 'A',
        'viewName': '服务器',
        'key': 'srv',
        'hint': '请选择',
        'value': 'C',
        'options': ['D'],
        'countdown': 60,
      });
      expect(r.name, 'server');
      expect(r.type, RowUiType.select);
      expect(r.action, 'fn()');
      expect(r.chars, ['A', null, 'B']);
      expect(r.defaultValue, 'A');
      expect(r.viewName, '服务器');
      expect(r.key, 'srv');
      expect(r.hint, '请选择');
      expect(r.value, 'C');
      expect(r.options, ['D']);
      expect(r.countdown, 60);
    });

    test('缺省 type 为 text，缺省 name 为空串', () {
      final r = RowUi.fromJson({});
      expect(r.type, RowUiType.text);
      expect(r.name, '');
    });

    test('toJson 输出 default 键名而非 defaultValue', () {
      final json = const RowUi(name: 'u', defaultValue: 'abc').toJson();
      expect(json['default'], 'abc');
      expect(json.containsKey('defaultValue'), isFalse);
    });
  });

  group('RowUi.selectOptions', () {
    test('chars 优先且过滤 null', () {
      const r = RowUi(chars: ['A', null, 'B'], options: ['X']);
      expect(r.selectOptions, ['A', 'B']);
    });

    test('chars 全为 null 时视为无效，回退到 options', () {
      expect(const RowUi(chars: [null], options: ['X']).selectOptions, ['X']);
      expect(const RowUi(chars: [null]).selectOptions, isEmpty);
    });

    test('两者都无则为空', () {
      expect(const RowUi().selectOptions, isEmpty);
    });
  });

  group('RowUi.resolveValue', () {
    test('优先级 loginInfo > value > default', () {
      const r = RowUi(name: 'u', value: 'v', defaultValue: 'd');
      expect(r.resolveValue({'u': 'fromInfo'}), 'fromInfo');
      expect(r.resolveValue({}), 'v');
      expect(const RowUi(name: 'u', defaultValue: 'd').resolveValue(null), 'd');
    });

    test('都无则空串', () {
      expect(const RowUi(name: 'u').resolveValue(null), '');
    });
  });

  group('RowUi.displayName', () {
    test('优先级 value > viewName > key > name', () {
      expect(
        const RowUi(name: 'n', key: 'k', viewName: 'vn', value: 'va').displayName,
        'va',
      );
      expect(const RowUi(name: 'n', key: 'k', viewName: 'vn').displayName, 'vn');
      expect(const RowUi(name: 'n', key: 'k').displayName, 'k');
      expect(const RowUi(name: 'n').displayName, 'n');
    });
  });

  group('RowUiType 常量', () {
    test('覆盖六种类型', () {
      expect(
        <String>{
          RowUiType.text,
          RowUiType.password,
          RowUiType.button,
          RowUiType.label,
          RowUiType.toggle,
          RowUiType.select,
        }.length,
        6,
      );
    });
  });
}
