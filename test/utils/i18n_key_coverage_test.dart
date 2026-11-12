import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// i18n 引用完整性测试
///
/// 背景：B8/C10 曾引入 6 个在 8 个语言文件中全部缺失的键
/// （login_ui_v2_*、restore_default_path、local_password_set），
/// 用户界面直接显示原始 key。本测试静态扫描 lib/ 下的引用，
/// 强制「代码里用到的键必须在所有语言文件中存在」。
///
/// 后来 `scope_source` 又暴露出两个盲区：它以
/// `label: 'scope_source'` 的参数形式传入（不是 `'key'.getString`），
/// 且只在简体中文文件里补了译文。因此新增两项检查：
/// - 以参数形式传入的 key 字面量也纳入扫描；
/// - 8 个语言文件的 key 集合必须完全一致，且不能有空值。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];

  Map<String, dynamic> loadLocale(String locale) =>
      jsonDecode(File('assets/i18n/$locale.json').readAsStringSync())
          as Map<String, dynamic>;

  /// 从 lib/ 源码中收集被引用的 i18n 键
  ///
  /// 覆盖三种调用形式：
  /// - AppI18n.t('key') / AppI18n.tFormat('key'
  /// - 'key'.getString(context)
  /// - AppI18n.tFormat('key', [...])
  Set<String> collectReferencedKeys(Set<String> knownKeys) {
    final keys = <String>{};
    final libDir = Directory('lib');
    if (!libDir.existsSync()) return keys;
    final directPatterns = [
      RegExp(r"""AppI18n\.t\(\s*'([a-zA-Z0-9_]+)'"""),
      RegExp(r"""AppI18n\.tFormat\(\s*'([a-zA-Z0-9_]+)'"""),
      RegExp(r"""'([a-zA-Z0-9_]+)'\.getString\("""),
    ];
    // 以参数形式传给组件、最终在组件内 `xxx.getString(context)` 的 key。
    // 这类参数名同时也会传普通字符串常量（如 label: 'ZIP'、key: 图标键名），
    // 因此只有当字面量本身已存在于某个语言文件时才当作 i18n key 纳入。
    final keyArgPattern = RegExp(
      r"(?:label|titleKey|subtitleKey|hintKey|textKey|messageKey|nameKey|"
      r"descKey|i18nKey|stringKey|emptyText|actionLabel|summaryKey)"
      r"\s*:\s*'([a-zA-Z0-9_]+)'",
    );
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File) continue;
      if (!entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('/.g.dart') || entity.path.endsWith('.g.dart')) {
        continue;
      }
      final content = entity.readAsStringSync();
      for (final pattern in directPatterns) {
        for (final match in pattern.allMatches(content)) {
          keys.add(match.group(1)!);
        }
      }
      for (final match in keyArgPattern.allMatches(content)) {
        final key = match.group(1)!;
        if (knownKeys.contains(key)) keys.add(key);
      }
    }
    return keys;
  }

  test('代码引用的 i18n 键在所有语言文件中都存在', () {
    final localeMaps = <String, Map<String, dynamic>>{};
    for (final locale in locales) {
      final file = File('assets/i18n/$locale.json');
      if (!file.existsSync()) {
        fail('语言文件缺失: assets/i18n/$locale.json');
      }
      localeMaps[locale] = loadLocale(locale);
    }
    final knownKeys = localeMaps.values
        .expand((map) => map.keys)
        .toSet();
    final referenced = collectReferencedKeys(knownKeys);
    expect(referenced, isNotEmpty, reason: '未收集到任何 i18n 引用，扫描逻辑可能失效');

    final missing = <String>[];
    for (final key in referenced) {
      for (final locale in locales) {
        if (!localeMaps[locale]!.containsKey(key)) {
          missing.add('$key [$locale]');
        }
      }
    }
    expect(
      missing,
      isEmpty,
      reason: '以下 i18n 键在语言文件中缺失，界面会显示原始 key:\n${missing.join('\n')}',
    );
  });

  test('8 个语言文件的 key 集合完全一致', () {
    final maps = <String, Map<String, dynamic>>{
      for (final locale in locales) locale: loadLocale(locale),
    };
    final baseline = maps['zh']!.keys.toSet();
    final problems = <String>[];
    for (final locale in locales) {
      final keys = maps[locale]!.keys.toSet();
      for (final key in baseline.difference(keys)) {
        problems.add('$locale 缺少 $key');
      }
      for (final key in keys.difference(baseline)) {
        problems.add('$locale 多出 $key');
      }
    }
    expect(
      problems,
      isEmpty,
      reason: '语言文件 key 不一致，部分语言会显示原始 key:\n${problems.join('\n')}',
    );
  });

  test('8 个语言文件没有空文案', () {
    // 上游 follow_public_account_summary 是「关注【开源阅读】点击广告支持我」，
    // 本端没有公众号入口，该 key 有意留空（且代码里没有引用）。
    const intentionalEmpty = {'follow_public_account_summary'};
    final empty = <String>[];
    for (final locale in locales) {
      for (final entry in loadLocale(locale).entries) {
        final value = entry.value;
        if (value is String &&
            value.trim().isEmpty &&
            !intentionalEmpty.contains(entry.key)) {
          empty.add('${entry.key} [$locale]');
        }
      }
    }
    expect(
      empty,
      isEmpty,
      reason: '以下文案为空，界面会显示空白:\n${empty.join('\n')}',
    );
  });
}
