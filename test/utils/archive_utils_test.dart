import 'package:flutter_test/flutter_test.dart';

import 'package:legava_flutter/utils/archive_utils.dart';

void main() {
  group('ArchiveUtils.isArchive', () {
    test('识别 .zip（忽略大小写）', () {
      expect(ArchiveUtils.isArchive('book.zip'), isTrue);
      expect(ArchiveUtils.isArchive('BOOK.ZIP'), isTrue);
    });

    test('识别 tar 系列', () {
      expect(ArchiveUtils.isArchive('a.tar'), isTrue);
      expect(ArchiveUtils.isArchive('a.tar.gz'), isTrue);
      expect(ArchiveUtils.isArchive('a.tgz'), isTrue);
    });

    test('识别 .rar 与 .7z', () {
      expect(ArchiveUtils.isArchive('a.rar'), isTrue);
      expect(ArchiveUtils.isArchive('a.7z'), isTrue);
    });

    test('普通书籍格式不算压缩包', () {
      expect(ArchiveUtils.isArchive('book.txt'), isFalse);
      expect(ArchiveUtils.isArchive('book.epub'), isFalse);
      expect(ArchiveUtils.isArchive('book.pdf'), isFalse);
    });

    test('空字符串不是压缩包', () {
      expect(ArchiveUtils.isArchive(''), isFalse);
    });

    test('仅后缀相似但非压缩包时不误判', () {
      // 包含 .zip 但不以其结尾
      expect(ArchiveUtils.isArchive('book.zip.txt'), isFalse);
    });
  });
}
