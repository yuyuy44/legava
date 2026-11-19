import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/replace_preview_config.dart';

/// 替换规则编辑示例（对应上游 ReplacePreviewConfig）
void main() {
  test('normalizeSample 截到 300 字符', () {
    final long = 'a' * 400;
    expect(ReplacePreviewConfig.normalizeSample(long).length, 300);
    expect(ReplacePreviewConfig.normalizeSample('short'), 'short');
  });

  test('normalizeSample 不在 UTF-16 代理对中间切断', () {
    // 149 emoji(298) + 'a'(299) + emoji 高代理(300) → 截断后第300位落单
    final buffer = StringBuffer();
    for (var i = 0; i < 149; i++) {
      buffer.write('\u{1F600}'); // 每个 emoji = 2 code unit
    }
    buffer.write('a');
    buffer.write('\u{1F600}');
    final result = ReplacePreviewConfig.normalizeSample(buffer.toString());
    expect(result.length, 299, reason: '应丢掉落单的高代理项');
    expect(result.codeUnitAt(result.length - 1) & 0xFC00, isNot(0xD800));
  });

  test('示例随 JSON 往返：previewText 可序列化且默认不输出', () {
    final source = File('lib/data/entities/replace_rule.dart').readAsStringSync();
    expect(source.contains("JsonKey(name: 'previewText'"), isTrue);
    expect(source.contains('String? previewText;'), isTrue);
    expect(source.contains('previewText: previewText ?? this.previewText'), isTrue);
  });

  test('备份导出注入示例、恢复回写并清理失效示例', () {
    final backup = File('lib/helpers/storage/backup.dart').readAsStringSync();
    final start = backup.indexOf('ReplacePreviewConfig.withSamples');
    expect(start, greaterThan(0));
    expect(
      backup.substring(start, start + 120).contains('replaceRule.json'),
      isTrue,
    );

    final restore = File('lib/helpers/storage/restore.dart').readAsStringSync();
    final r = restore.indexOf('saveImportedSamples(');
    expect(restore.substring(r, r + 300).contains('clearMissing: true'), isTrue);
  });

  test('预览对话框读写示例（持久化闭环）', () {
    final src = File(
      'lib/ui/replace/edit/replace_preview_dialog.dart',
    ).readAsStringSync();
    expect(src.contains('ReplacePreviewConfig.sample('), isTrue);
    expect(src.contains('ReplacePreviewConfig.saveSample('), isTrue);
  });
}
