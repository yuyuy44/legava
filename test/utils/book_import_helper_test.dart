import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/book_import_helper.dart';

void main() {
  group('isSupportedBookFile', () {
    test('支持的书籍格式返回 true', () {
      for (final ext in <String>['txt', 'epub', 'pdf', 'umd', 'mobi', 'azw3']) {
        expect(
          isSupportedBookFile('book.$ext'),
          isTrue,
          reason: '.$ext 应受支持',
        );
      }
    });

    test('不受支持的格式返回 false', () {
      for (final ext in <String>['rar', '7z', 'zip', 'doc', 'exe', '']) {
        expect(
          isSupportedBookFile('book.$ext'),
          isFalse,
          reason: '.$ext 不应受支持',
        );
      }
    });

    test('忽略大小写与路径中的点', () {
      expect(isSupportedBookFile('BOOK.TXT'), isTrue);
      expect(isSupportedBookFile('my.book.v2.epub'), isTrue);
      expect(isSupportedBookFile('dir.name/book.PDF'), isTrue);
    });

    test('无扩展名返回 false', () {
      expect(isSupportedBookFile('book'), isFalse);
    });
  });

  group('kSupportedBookExtensions', () {
    test('包含原项目支持的全部格式', () {
      expect(
        kSupportedBookExtensions,
        containsAll(<String>['txt', 'epub', 'pdf', 'umd', 'mobi', 'azw3']),
      );
    });

    test('不含 RAR/7Z（当前无解码器支持）', () {
      expect(kSupportedBookExtensions, isNot(contains('rar')));
      expect(kSupportedBookExtensions, isNot(contains('7z')));
    });
  });
}
