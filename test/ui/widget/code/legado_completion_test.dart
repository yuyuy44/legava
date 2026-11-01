// 书源规则补全候选的单元测试
//
// 对应上游 `RuntimeObjectCompletionLanguage`：`java.` / `source.` 等走成员表，
// 其余走文档词元。这里只测纯函数，不依赖编辑器。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/widget/code/legado_completion.dart';

void main() {
  test('java. 前缀走成员表', () {
    final items = completionCandidates('java.aj', '');
    expect(items, contains('ajax'));
    expect(items, contains('ajaxAll'));
    // 成员表里没有的不该出现
    expect(items, isNot(contains('openConnection')));
  });

  test('source. 前缀走成员表', () {
    final items = completionCandidates('source.get', '');
    expect(items, contains('getKey'));
    expect(items, contains('getVariable'));
    expect(items.where((e) => !e.startsWith('get')), isEmpty);
  });

  test('book. 前缀走成员表', () {
    expect(completionCandidates('book.get', ''), contains('getVariable'));
  });

  test('空前缀列出成员并受上限约束', () {
    final items = completionCandidates('java.', '');
    expect(items, isNotEmpty);
    // 上限 40（列表太长反而难选）
    expect(items.length, 40);
  });

  test('未知对象回落到文档词元', () {
    const doc = 'var FQ_tabBooks = 1; FQ_tabBooks(2);';
    final items = completionCandidates('FQ_tab', doc);
    expect(items, contains('FQ_tabBooks'));
  });

  test('单词太短不提示', () {
    expect(completionCandidates('a', 'abc abd'), isEmpty);
  });

  test('超大文本跳过文档词补全（避免卡顿）', () {
    final big = 'x' * 100001;
    expect(completionCandidates('abc', big), isEmpty);
    // 但成员表补全仍然可用（查表，与文本长度无关）
    expect(completionCandidates('java.aj', big), contains('ajax'));
  });

  test('成员表按字母排序，便于稳定展示', () {
    final java = kRuntimeMembers['java']!;
    final sorted = [...java]..sort();
    expect(java, sorted);
  });
}
