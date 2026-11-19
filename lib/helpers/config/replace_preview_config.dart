import 'package:shared_preferences/shared_preferences.dart';

import '../../data/entities/replace_rule.dart';

/// 替换规则编辑示例（对应上游 ReplacePreviewConfig）
///
/// 上游把示例文本存在独立的 replace_preview SharedPreferences 里
/// （key = `sample_<ruleId>`），@Ignore 不进数据库；备份/导入时临时附加到
/// ReplaceRule.previewText 字段随 JSON 往返。本端用默认 prefs + 相同前缀隔离。
class ReplacePreviewConfig {
  ReplacePreviewConfig._();

  /// 上游 MAX_SAMPLE_LENGTH
  static const int maxSampleLength = 300;
  static const String _prefix = 'sample_';

  static Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  static String _key(int ruleId) => '$_prefix$ruleId';

  /// 读取示例（对应上游 sample）
  static Future<String> sample(int ruleId) async {
    return (await _prefs).getString(_key(ruleId)) ?? '';
  }

  /// 保存示例（对应上游 saveSample，空值即删除）
  static Future<void> saveSample(int ruleId, String value) async {
    final normalized = normalizeSample(value);
    final prefs = await _prefs;
    if (normalized.isEmpty) {
      await prefs.remove(_key(ruleId));
    } else {
      await prefs.setString(_key(ruleId), normalized);
    }
  }

  /// 删除示例（对应上游 removeSample）
  static Future<void> removeSample(int ruleId) async {
    await (await _prefs).remove(_key(ruleId));
  }

  /// 截断到 300 字符，且不在 UTF-16 代理对中间切断（对应上游 normalizeSample）
  static String normalizeSample(String value) {
    final normalized = value.length > maxSampleLength
        ? value.substring(0, maxSampleLength)
        : value;
    if (normalized.isNotEmpty &&
        normalized.codeUnitAt(normalized.length - 1) >= 0xD800 &&
        normalized.codeUnitAt(normalized.length - 1) <= 0xDBFF) {
      return normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }

  /// 为单条规则附加示例（对应上游 withSample）
  static Future<ReplaceRule> withSample(ReplaceRule rule) async {
    final value = await sample(rule.id);
    return rule.copyWith(previewText: value.isEmpty ? null : value);
  }

  /// 批量附加（对应上游 withSamples）
  static Future<List<ReplaceRule>> withSamples(
    Iterable<ReplaceRule> rules,
  ) async {
    final result = <ReplaceRule>[];
    for (final rule in rules) {
      result.add(await withSample(rule));
    }
    return result;
  }

  /// 导入后按实际入库 id 回写示例（对应上游 saveImportedSamples）
  ///
  /// [clearMissing] 为 true 时，备份中没有示例的规则会清掉本机旧示例
  /// （恢复场景，保证与备份完全一致）。
  static Future<void> saveImportedSamples(
    List<ReplaceRule> rules,
    List<int> insertedIds, {
    bool clearMissing = false,
  }) async {
    for (var i = 0; i < rules.length; i++) {
      final id = i < insertedIds.length && insertedIds[i] > 0
          ? insertedIds[i]
          : rules[i].id;
      if (id <= 0) continue;
      final sampleText = rules[i].previewText;
      if (sampleText == null) {
        if (clearMissing) await removeSample(id);
      } else {
        await saveSample(id, sampleText);
      }
    }
  }
}
