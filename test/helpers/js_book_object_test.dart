import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/js_source_runtime.dart';

/// JS 里 `book` 对象的构造
///
/// 上游 `bindings["book"] = book` 传的是实体，脚本可以调用
/// `book.getVariable()` / `book.putVariable()`；本端只能序列化字段，
/// 方法必须显式补上，否则书源脚本会报 `TypeError: not a function`
/// （书源调试里这类报错最常见的原因之一）。
void main() {
  test('注入字段的同时补上 getVariable / putVariable 等方法', () {
    final script = buildBookObjectScript('{"name":"测试书","bookUrl":"u"}');

    expect(script, contains('var book = {"name":"测试书","bookUrl":"u"}'));
    expect(script, contains('book.getVariable'));
    expect(script, contains('book.putVariable'));
    expect(script, contains('book.getName'));
    expect(script, contains('bookGetVariable'));
    expect(script, contains('bookPutVariable'));
  });

  test('没有 book 时注入 null，且不会拼出语法错误', () {
    final script = buildBookObjectScript('');
    expect(script, contains('var book = null'));
    // 不能出现 `var book = ;` 这种语法错误
    expect(script, isNot(contains('var book = ;')));
  });
}
