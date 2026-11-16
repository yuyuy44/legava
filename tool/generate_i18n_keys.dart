/// 从 8 语言 i18n JSON 生成带占位符模板的强类型调用入口。
///
/// 运行：dart --packages=.dart_tool/package_config.json tool/generate_i18n_keys.dart
/// （不用 `dart run`，那会触发项目里 pdfium_dart 等 native build hooks）
/// 输出：lib/generated/i18n_keys.dart
///
/// 只生成含 `%s` / `%d` 等格式符的 key；无参文案继续用 AppI18n.t。
/// 参数个数取 8 语言中「顺序格式符个数」与「最大位置参数下标」的较大者，
/// 这样某一语言漏了占位符也不会让生成的方法少参数。
library;

import 'dart:convert';
import 'dart:io';

import 'package:legava/utils/i18n_template_spec.dart';

const _locales = <String>['zh', 'zh_TW', 'zh_HK', 'en', 'ja', 'pt', 'es', 'vi'];

const _outPath = 'lib/generated/i18n_keys.dart';

String _camelCase(String key) {
  final parts = key.split('_');
  if (parts.isEmpty) return key;
  final buffer = StringBuffer(parts.first);
  for (final part in parts.skip(1)) {
    if (part.isEmpty) continue;
    buffer
      ..write(part[0].toUpperCase())
      ..write(part.substring(1));
  }
  return buffer.toString();
}

void main() {
  final maps = <Map<String, dynamic>>[];
  for (final locale in _locales) {
    final file = File('assets/i18n/$locale.json');
    maps.add(jsonDecode(file.readAsStringSync()) as Map<String, dynamic>);
  }

  final keys = <String>{};
  for (final map in maps) {
    keys.addAll(map.keys);
  }

  final templates = <String, int>{};
  for (final key in keys) {
    var count = 0;
    for (final map in maps) {
      final value = map[key];
      if (value is! String) continue;
      final found = i18nArgCount(value);
      if (found > count) count = found;
    }
    if (count > 0) templates[key] = count;
  }

  final names = <String, String>{};
  for (final key in templates.keys) {
    final name = _camelCase(key);
    final previous = names.putIfAbsent(name, () => key);
    if (previous != key) {
      throw StateError('生成的方法名冲突：$key 与 $previous -> $name');
    }
  }

  final sorted = templates.keys.toList()..sort();
  final buffer = StringBuffer()
    ..writeln('// GENERATED CODE - DO NOT MODIFY BY HAND')
    ..writeln(
      '// 由 dart --packages=.dart_tool/package_config.json '
      'tool/generate_i18n_keys.dart 生成。',
    )
    ..writeln('// 格式模板数：${sorted.length}')
    ..writeln()
    ..writeln("import 'package:legava/utils/app_i18n.dart';")
    ..writeln()
    ..writeln('/// 带占位符 i18n 模板的强类型入口（编译期固定参数个数）。')
    ..writeln('///')
    ..writeln('/// 无参文案仍用 `AppI18n.t(key)`；跨函数传模板用 `AppI18n.format`。')
    ..writeln('class I18nFmt {')
    ..writeln('  I18nFmt._();')
    ..writeln();

  for (final key in sorted) {
    final args = List.generate(templates[key]!, (i) => 'Object? arg$i');
    final passed = List.generate(templates[key]!, (i) => 'arg$i');
    buffer
      ..writeln('  /// `${_escapeDoc(maps.first[key] as String? ?? key)}`')
      ..writeln('  static String ${_camelCase(key)}(${args.join(', ')}) =>')
      ..writeln("      AppI18n.tFormat('$key', [${passed.join(', ')}]);")
      ..writeln();
  }
  buffer.writeln('}');

  final out = File(_outPath);
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(buffer.toString());
  // 让产出自身就是 dart format 后的形态，重复生成不产生 diff。
  final formatted = Process.runSync('dart', <String>[
    'format',
    _outPath,
  ], runInShell: true);
  if (formatted.exitCode != 0) {
    throw StateError('dart format 失败：${formatted.stderr}');
  }
  stdout.writeln('已生成 $_outPath：${sorted.length} 个模板方法');
}

String _escapeDoc(String value) {
  return value.replaceAll('\n', ' ').replaceAll('*/', '* /');
}
