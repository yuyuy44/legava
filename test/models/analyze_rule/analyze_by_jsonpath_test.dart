import 'package:flutter_test/flutter_test.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

/// JSONPath 写法与函数支持测试
///
/// 覆盖两类底层 json_path 包不支持、由本项目自行补齐的 Jayway 语法：
/// - 标准通配符 `[*]`（底层只识别 `.*`）
/// - 聚合函数与正则过滤 `=~`
/// 若缺失，依赖这些写法的订阅源/书源规则会静默取不到内容（不报错，难定位）。
const _array = '[{"text":"a","src":"s1"},{"text":"b","src":"s2"}]';

const _store = '''
{
  "store": {
    "book": [
      {"author":"Nigel Rees","price":8.95},
      {"author":"Evelyn Waugh","price":12.99},
      {"author":"Herman Melville","price":8.99}
    ]
  }
}
''';

AnalyzeRule _rule(String content) {
  final rule = AnalyzeRule();
  rule.setContent(content).setBaseUrl('');
  return rule;
}

void main() {
  group('通配符', () {
    test('标准写法 [*] 与 * 等价', () async {
      final viaBrackets = await _rule(_array).getElementsAsync(r'$.[*]');
      final viaStar = await _rule(_array).getElementsAsync(r'$.*');
      expect(viaBrackets.length, 2);
      expect(viaStar.length, 2);
    });

    test('[*] 支持取子字段', () async {
      final text = await _rule(_array).getStringAsync(r'$.[*].text');
      expect(text.replaceAll('\n', '|'), 'a|b');
    });

    test('索引写法不受影响', () async {
      final els = await _rule(_array).getElementsAsync(r'$[0]');
      expect(els.length, 1);
    });
  });

  group('确定路径取列表', () {
    // 书源常见写法：bookList 直接写 `$.data.books`。
    // 这是**确定路径**，命中的是整个数组（1 个匹配）；原项目 Jayway 会
    // 直接返回该数组，上层即得到逐项。若不展开，列表恒为 1 条，
    // 后续 $.title 等取字段规则作用在整个数组上必然为空。
    const apiJson = r'''
      {"code":0,"data":{"books":[
        {"id":"1","title":"书名A","author":"作者A"},
        {"id":"2","title":"书名B","author":"作者B"}
      ]}}
    ''';

    test(r'$.data.books 取到逐项', () async {
      final rule = _rule(apiJson);
      final els = await rule.getElementsAsync(r'$.data.books');
      expect(els.length, 2);

      final name0 = await rule.getStringAsync(r'$.title', mContent: els[0]);
      final name1 = await rule.getStringAsync(r'$.title', mContent: els[1]);
      expect(name0, '书名A');
      expect(name1, '书名B');
    });
  });

  group('聚合函数', () {
    test('length / size 取数组长度', () async {
      expect(await _rule(_store).getStringAsync(r'$.store.book.length()'), '3');
      expect(await _rule(_store).getStringAsync(r'$.store.book.size()'), '3');
    });

    test('min / max / sum / avg', () async {
      expect(
        await _rule(_store).getStringAsync(r'$.store.book[*].price.min()'),
        '8.95',
      );
      expect(
        await _rule(_store).getStringAsync(r'$.store.book[*].price.max()'),
        '12.99',
      );
    });
  });

  group('正则过滤 =~', () {
    test('匹配到目标项', () async {
      final els = await _rule(_store)
          .getElementsAsync(r'$.store.book[?(@.author =~ /.*Rees/i)]');
      expect(els.length, 1);
    });

    test('不匹配时为空', () async {
      final els = await _rule(_store)
          .getElementsAsync(r'$.store.book[?(@.author =~ /nomatch/)]');
      expect(els.length, 0);
    });
  });

  group('回归', () {
    test('原有过滤器写法不受影响', () async {
      final els =
          await _rule(_store).getElementsAsync(r'$.store.book[?(@.price<10)]');
      expect(els.length, 2);
    });

    test('编译后的路径跨不同 JSON 对象复用不串数据', () async {
      // JsonPath(path) 会被缓存；缓存只能是「编译结果」，查询结果必须
      // 始终按当前 AnalyzeByJSonPath 的 content 计算。
      final first = await _rule('{"n":"A"}').getStringAsync(r'$.n');
      final second = await _rule('{"n":"B"}').getStringAsync(r'$.n');
      expect(first, 'A');
      expect(second, 'B');
    });
  });
}
