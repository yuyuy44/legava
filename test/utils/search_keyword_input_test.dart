import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/search_keyword.dart';

void main() {
  test('SearchKeywordInput 拒绝 Future 与异步字符串形态', () {
    expect(SearchKeywordInput.clean(Future.value('abc')), isNull);
    expect(SearchKeywordInput.clean("Instance of 'Future<dynamic>'"), isNull);
    expect(SearchKeywordInput.clean('[object Promise]'), isNull);
    expect(SearchKeywordInput.clean('Promise { <state>: "pending" }'), isNull);
    expect(SearchKeywordInput.clean('   '), isNull);
    expect(SearchKeywordInput.clean('  abc  '), 'abc');
    expect(SearchKeywordInput.isValid('abc'), isTrue);
  });
}
