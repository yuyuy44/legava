import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/browser/search_suggestion_parser.dart';

void main() {
  test('SearchSuggestionParser 解析 JSON / JSONP / HTML', () {
    expect(SearchSuggestionParser.parse('{"s":["abc","def"]}'), ['abc', 'def']);
    expect(
      SearchSuggestionParser.parse(
        'window.baidu.sug({q:"x",s:["abc","def"]});',
      ),
      ['abc', 'def'],
    );
    expect(SearchSuggestionParser.parse('< suggestion query="xml-result" >'), [
      'xml-result',
    ]);
  });

  test('SearchSuggestionParser 去重、过滤长文本并遵守 limit', () {
    final body = '{"s":["abc","abc","${'x' * 121}","def"]}';
    expect(SearchSuggestionParser.parse(body, limit: 2), ['abc', 'def']);
  });
}
