import 'package:flutter_test/flutter_test.dart';

import 'package:legava/helpers/loose_json.dart';

void main() {
  test('严格 JSON 原样解析', () {
    final v = LooseJson.decode('{"a":1,"b":[1,2]}') as Map;
    expect(v['a'], 1);
    expect((v['b'] as List).length, 2);
  });

  test('未加引号的键名', () {
    // style 内层写成 JS 对象字面量（书源常见）
    const raw = '[{"title":"排行榜","url":"","'
        'style":{layout_flexGrow: 1,layout_flexBasisPercent:1}}]';
    final list = LooseJson.decode(raw) as List;
    final style = (list.first as Map)['style'] as Map;
    expect(style['layout_flexGrow'], 1);
    expect(style['layout_flexBasisPercent'], 1);
  });

  test('单引号包键与值', () {
    const raw = "[{'title':'科幻','url':'/lists/71.html'}]";
    final list = LooseJson.decode(raw) as List;
    expect((list.first as Map)['title'], '科幻');
  });

  test('尾逗号', () {
    const raw = '[{"title":"a"},{"title":"b"},\n]';
    final list = LooseJson.decode(raw) as List;
    expect(list.length, 2);
  });

  test('字符串内的裸换行', () {
    // @js: 多行脚本直接写进 url 字段，导出时换行没转义
    const raw = '[{"title":"推荐","url":"@js:\nvar a=1;\na;"}]';
    final list = LooseJson.decode(raw) as List;
    expect(((list.first as Map)['url'] as String).contains('var a=1;'), true);
  });

  test('组合场景：单引号 + 无引号键 + 尾逗号', () {
    const raw = "[{'title':'x','style':{layout_flexGrow: 1,},},]";
    final list = LooseJson.decode(raw) as List;
    final style = (list.first as Map)['style'] as Map;
    expect(style['layout_flexGrow'], 1);
  });

  test('值里的标识符不会被误加引号', () {
    const raw = '{"a": b}';
    // 这不是合法 JSON（b 未加引号），宽松解析应仍然失败，
    // 而不是把 b 当成键名改成 `{"a": "b"}` 这类错误结构。
    expect(() => LooseJson.decode(raw), throwsFormatException);
  });
}
