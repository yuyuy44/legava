import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/highlight_rule.dart';
import 'package:legava/helpers/highlight/highlight_rule_merge.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/ui/highlight/import_highlight_rule_dialog.dart'
    show encodeRulesForExport;

void main() {
  const uuidA = '00000000-0000-4000-8000-00000000000a';
  const uuidB = '00000000-0000-4000-8000-00000000000b';

  HighlightRule rule({
    String uuid = uuidA,
    String name = 'n',
    String pattern = 'p',
    int id = 0,
    int order = 0,
    String? scope,
  }) =>
      HighlightRule(
        id: id,
        uuid: uuid,
        name: name,
        pattern: pattern,
        order: order,
        scope: scope,
      );

  String fileOf(List<HighlightRule> rules) =>
      encodeRulesForExport(rules);

  group('解析导入文件', () {
    test('正常往返', () {
      final json = fileOf([rule(), rule(uuid: uuidB, name: 'b')]);
      final parsed = parseHighlightRuleFile(json);
      expect(parsed.length, 2);
      expect(parsed.map((e) => e.name).toSet(), {'n', 'b'});
    });

    test('type 不对时报错', () {
      final json = jsonEncode({'type': 'other', 'rules': []});
      expect(
        () => parseHighlightRuleFile(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('缺少 rules 时报错', () {
      final json = jsonEncode({'type': HighlightRuleFile.typeValue});
      expect(
        () => parseHighlightRuleFile(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('uuid 非法时报错', () {
      final json = jsonEncode({
        'type': HighlightRuleFile.typeValue,
        'rules': [
          {'uuid': 'not-a-uuid', 'name': 'n', 'pattern': 'p'},
        ],
      });
      expect(
        () => parseHighlightRuleFile(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('uuid 重复时报错', () {
      final json = fileOf([rule(), rule(name: 'dup')]);
      expect(
        () => parseHighlightRuleFile(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('空 pattern 时报错', () {
      final json = fileOf([rule(pattern: '')]);
      expect(
        () => parseHighlightRuleFile(json),
        throwsA(isA<FormatException>()),
      );
    });

    test('uuid 统一规范化为小写', () {
      final upper = rule(uuid: uuidA.toUpperCase());
      final parsed = parseHighlightRuleFile(fileOf([upper]));
      expect(parsed.single.uuid, uuidA);
    });

    test('导出再导入能保留样式', () {
      // 样式是**嵌套的 JSON 字符串**，最容易在序列化时被破坏（转义或丢失）
      final r = rule();
      r.applyStyle(
        const HighlightStyle(
          fill: 0x80FFF176,
          fillShape: HighlightFillShape.pill,
        ),
      );
      final parsed = parseHighlightRuleFile(encodeRulesForExport([r]));
      expect(parsed.single.styleObj().fill, r.styleObj().fill);
      expect(
        parsed.single.styleObj().resolvedFillShape,
        HighlightFillShape.pill,
      );
    });

    test('空白 scope 归一为 null', () {
      final parsed = parseHighlightRuleFile(fileOf([rule(scope: '  ')]));
      expect(parsed.single.scope, isNull);
    });
  });

  group('与本地比对', () {
    test('本地没有 → 新增', () {
      final items = compareImportedHighlightRules([rule()], const []);
      expect(items.single.status, HighlightRuleImportStatus.newRule);
      expect(items.single.defaultSelected, isTrue);
    });

    test('内容完全相同 → 已有，且默认不勾选', () {
      final items = compareImportedHighlightRules(
        [rule(id: 0, order: 0)],
        [rule(id: 7, order: 3)],
      );
      // id / order 是本地存储字段，不参与比较
      expect(items.single.status, HighlightRuleImportStatus.existing);
      expect(items.single.defaultSelected, isFalse);
    });

    test('同 uuid 内容不同 → 更新', () {
      final items = compareImportedHighlightRules(
        [rule(name: '新')],
        [rule(name: '旧')],
      );
      expect(items.single.status, HighlightRuleImportStatus.update);
      expect(items.single.defaultSelected, isTrue);
    });

    test('uuid 大小写不同也能对上', () {
      final items = compareImportedHighlightRules(
        [rule(uuid: uuidA.toUpperCase(), name: '新')],
        [rule(name: '旧')],
      );
      expect(items.single.status, HighlightRuleImportStatus.update);
    });
  });
}
