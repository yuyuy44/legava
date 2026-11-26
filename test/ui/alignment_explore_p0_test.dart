import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 探索结论落地 P0：替换规则示例随导出/分享带出、导入后回写
void main() {
  test('导出与分享都先附加示例再序列化', () {
    final src = File('lib/ui/replace/replace_rule_activity.dart')
        .readAsStringSync();
    // 两处 withSamples 调用：分享 + 导出
    expect(
      'ReplacePreviewConfig.withSamples(_selected)'.allMatches(src).length,
      greaterThanOrEqualTo(2),
      reason: '分享/导出未都附加示例',
    );
    // 序列化的是附带示例后的列表，不是原始 _selected
    expect(src.contains('withSamples.map((r) => r.toJson())'), isTrue);
  });

  test('导入成功后按入库 id 回写示例', () {
    final src = File('lib/ui/association/import_replace_rule_view_model.dart')
        .readAsStringSync();
    expect(src.contains('ReplacePreviewConfig.saveImportedSamples('), isTrue);
    expect(src.contains('selectedRules.map((r) => r.id).toList()'), isTrue);
    // clearMissing 保持默认 false（不误清本机旧示例）
    final m = src.substring(src.indexOf('saveImportedSamples('));
    expect(m.substring(0, 200).contains('clearMissing: true'), isFalse);
  });
}
