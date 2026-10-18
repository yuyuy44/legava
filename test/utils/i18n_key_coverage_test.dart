import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// i18n 引用完整性测试
///
/// 背景：B8/C10 曾引入 6 个在 8 个语言文件中全部缺失的键
/// （login_ui_v2_*、restore_default_path、local_password_set），
/// 用户界面直接显示原始 key。本测试静态扫描 lib/ 下的引用，
/// 强制「代码里用到的键必须在所有语言文件中存在」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];

  /// 从 lib/ 源码中收集被引用的 i18n 键
  ///
  /// 覆盖三种调用形式：
  /// - AppI18n.t('key') / AppI18n.tFormat('key'
  /// - 'key'.getString(context)
  /// - AppI18n.tFormat('key', [...])
  Set<String> collectReferencedKeys() {
    final keys = <String>{};
    final libDir = Directory('lib');
    if (!libDir.existsSync()) return keys;
    final patterns = [
      RegExp(r"""AppI18n\.t\(\s*'([a-zA-Z0-9_]+)'"""),
      RegExp(r"""AppI18n\.tFormat\(\s*'([a-zA-Z0-9_]+)'"""),
      RegExp(r"""'([a-zA-Z0-9_]+)'\.getString\("""),
      RegExp(r"""AppI18n\.tFormat\(\s*'([a-zA-Z0-9_]+)'"""),
    ];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is! File) continue;
      if (!entity.path.endsWith('.dart')) continue;
      if (entity.path.contains('/.g.dart') || entity.path.endsWith('.g.dart')) {
        continue;
      }
      final content = entity.readAsStringSync();
      for (final pattern in patterns) {
        for (final match in pattern.allMatches(content)) {
          keys.add(match.group(1)!);
        }
      }
    }
    return keys;
  }

  test('代码引用的 i18n 键在所有语言文件中都存在', () {
    final referenced = collectReferencedKeys();
    expect(referenced, isNotEmpty, reason: '未收集到任何 i18n 引用，扫描逻辑可能失效');

    final localeMaps = <String, Map<String, dynamic>>{};
    for (final locale in locales) {
      final file = File('assets/i18n/$locale.json');
      if (!file.existsSync()) {
        fail('语言文件缺失: assets/i18n/$locale.json');
      }
      localeMaps[locale] =
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    }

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
}
