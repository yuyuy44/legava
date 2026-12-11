import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('本地书与通用 ZIP 解码均放入 isolate', () {
    for (final path in [
      'lib/view_models/local_book.dart',
      'lib/utils/zip_utils.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains("import 'dart:isolate';"), isTrue, reason: path);
      expect(src.contains('Isolate.run'), isTrue, reason: path);
    }
  });
}
