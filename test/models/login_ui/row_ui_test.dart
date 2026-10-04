import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/login_ui/row_ui.dart';

void main() {
  group('RowUi.parseLoginUi', () {
    test('解析文本与密码行', () {
      final rows = RowUi.parseLoginUi('''
        [{"name":"user","type":"text"},{"name":"pwd","type":"password"}]
      ''')!;
      expect(rows.length, 2);
      expect(rows[0].name, 'user');
      expect(rows[0].type, RowUiType.text);
      expect(rows[1].name, 'pwd');
      expect(rows[1].type, RowUiType.password);
    });

    test('缺省 type 时按 text 处理', () {
      final rows = RowUi.parseLoginUi('[{"name":"u"}]')!;
      expect(rows.single.type, RowUiType.text);
    });

    test('读取 default / action / viewName / hint', () {
      final rows = RowUi.parseLoginUi('''
        [{"name":"code","type":"button","default":"abc",
          "action":"fn()","viewName":"'标题'","hint":"点我"}]
      ''')!;
      expect(rows.single.defaultValue, 'abc');
      expect(rows.single.action, 'fn()');
      expect(rows.single.viewName, "'标题'");
      expect(rows.single.hint, '点我');
    });

    test('读取 select 的 options 与 countdown', () {
      final rows = RowUi.parseLoginUi('''
        [{"name":"server","type":"select","options":["A","B"],"countdown":60}]
      ''')!;
      expect(rows.single.options, ['A', 'B']);
      expect(rows.single.countdown, 60);
    });

    test('解析 layout_ 前缀的样式', () {
      final rows = RowUi.parseLoginUi('''
        [{"name":"u","type":"text","style":{"layout_flexGrow":1.0,
          "layout_alignSelf":"center","layout_justifySelf":"flex_end"}}]
      ''')!;
      final s = rows.single.style!;
      expect(s.flexGrow, 1.0);
      expect(s.alignSelf, 'center');
      expect(s.justifySelf, 'flex_end');
    });

    test('未指定样式时取默认样式', () {
      final rows = RowUi.parseLoginUi('[{"name":"u"}]')!;
      expect(rows.single.style, isNull);
      expect(rows.single.styleOrDefault().flexShrink, 1);
    });

    test('空值返回 null', () {
      expect(RowUi.parseLoginUi(null), isNull);
      expect(RowUi.parseLoginUi(''), isNull);
      expect(RowUi.parseLoginUi('   '), isNull);
    });

    test('非法 JSON 返回 null 而不抛异常', () {
      expect(RowUi.parseLoginUi('{not json}'), isNull);
    });

    test('顶层不是数组时返回 null', () {
      expect(RowUi.parseLoginUi('{"name":"u"}'), isNull);
    });
  });

  group('RowUi 相等性（reUiView 增量刷新依赖）', () {
    test('name/type/action/default 相同即视为同一行', () {
      final a = RowUi(name: 'u', type: 'text', action: 'x', defaultValue: 'd');
      final b = RowUi(name: 'u', type: 'text', action: 'x', defaultValue: 'd');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('name 不同则不是同一行', () {
      expect(RowUi(name: 'a'), isNot(RowUi(name: 'b')));
    });

    test('仅 viewName 变化不影响身份（同位置复用）', () {
      final a = RowUi(name: 'u', viewName: 'old');
      final b = RowUi(name: 'u', viewName: 'new');
      expect(a, b);
    });

    test('default 变化视为不同的行', () {
      expect(RowUi(name: 'u', defaultValue: '1'),
          isNot(RowUi(name: 'u', defaultValue: '2')));
    });
  });
}
