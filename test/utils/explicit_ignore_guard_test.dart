import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 手写代码不得靠抑制注释压告警；生成文件由模板产出，不受此约束。
void main() {
  test('lib 与 test 的手写 Dart 不含显式抑制注释', () {
    const needle = '// ' 'ignore';
    final offenders = <String>[];
    var scanned = 0;
    for (final root in const ['lib', 'test']) {
      for (final entity in Directory(root).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll(r'\', '/');
        if (path.endsWith('.g.dart') || path.endsWith('.freezed.dart')) continue;
        scanned++;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains(needle)) offenders.add('$path:${i + 1}');
        }
      }
    }
    expect(scanned, greaterThan(100), reason: '扫描路径失效会假绿');
    expect(offenders, isEmpty, reason: '应改用代码重构消除告警：$offenders');
  });
}
