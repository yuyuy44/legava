import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/app_paths.dart';

void main() {
  setUp(() {
    AppPaths.setRootForTest(Directory.systemTemp.path);
  });

  tearDown(() {
    AppPaths.setRootForTest(null);
  });

  test('导出目录位于应用数据根目录下', () async {
    final dir = await AppPaths.exportDir;
    expect(dir, contains('export'));
    expect(Directory(dir).existsSync(), isTrue);
  });
}
