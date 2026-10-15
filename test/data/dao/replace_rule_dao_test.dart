import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart' hide ReplaceRule;
import 'package:legava/data/dao/replace_rule_dao.dart';
import 'package:legava/data/entities/replace_rule.dart';

/// 对应上游 ReplaceRuleDao.findManualCandidates：
/// 只列出对本书排版有作用的规则（作用标题或正文）。
AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ReplaceRuleDao dao;

  setUp(() {
    db = createTestDb();
    dao = ReplaceRuleDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  ReplaceRule rule(
    int id, {
    String name = 'r',
    bool scopeTitle = false,
    bool scopeContent = true,
    int order = 0,
  }) => ReplaceRule(
    id: id,
    name: name,
    pattern: 'a',
    replacement: 'b',
    scopeTitle: scopeTitle,
    scopeContent: scopeContent,
    order: order,
  );

  Future<void> save(ReplaceRule r) =>
      dao.insertReplaceRule(replaceRule: r);

  test('只保留作用标题或正文的规则', () async {
    await save(rule(1, name: 'body'));
    await save(rule(2, name: 'title', scopeTitle: true, scopeContent: false));
    // 两者都不作用的规则不应出现在候选里
    await save(
      rule(3, name: 'neither', scopeTitle: false, scopeContent: false),
    );

    final candidates = await dao.findManualCandidates();
    expect(
      candidates.map((r) => r.name),
      containsAll(['body', 'title']),
    );
    expect(candidates.map((r) => r.name), isNot(contains('neither')));
    expect(candidates, hasLength(2));
  });

  test('按 order 升序返回', () async {
    await save(rule(4, name: 'b', order: 2));
    await save(rule(5, name: 'a', order: 1));

    final candidates = await dao.findManualCandidates();
    expect(candidates.map((r) => r.name), ['a', 'b']);
  });

  test('findByIds 只返回存在的 id', () async {
    await save(rule(6, name: 'x'));
    await save(rule(7, name: 'y'));

    final found = await dao.findByIds([6, 999]);
    expect(found.map((r) => r.id), [6]);
  });
}
