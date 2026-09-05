import 'dart:io';

import 'package:test/test.dart';
import 'package:legava_flutter/ui/book/import/local/import_book.dart';

void main() {
  group('ImportBook', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('import_book_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    group('文件属性', () {
      test('普通文件返回正确的大小与类型', () async {
        final file = File('${tempDir.path}/book.txt');
        await file.writeAsString('hello');

        final importBook = ImportBook(file: file);

        expect(importBook.isDir, isFalse);
        expect(importBook.size, 5);
        expect(importBook.lastModified, isA<DateTime>());
      });

      test('目录的 isDir 为 true 且 size 为 0', () async {
        final dir = Directory('${tempDir.path}/subdir');
        await dir.create();

        final importBook = ImportBook(file: File(dir.path));

        expect(importBook.isDir, isTrue);
        expect(importBook.size, 0);
      });

      test('name 取路径最后一段', () async {
        final file = File('${tempDir.path}/我的书籍.txt');
        await file.writeAsString('x');

        expect(ImportBook(file: file).name, '我的书籍.txt');
      });

      test('文件不存在时降级为默认值而不抛异常', () {
        final importBook = ImportBook(file: File('${tempDir.path}/不存在.txt'));

        expect(() => importBook.isDir, returnsNormally);
        expect(() => importBook.size, returnsNormally);
        expect(() => importBook.lastModified, returnsNormally);
        expect(importBook.isDir, isFalse);
        expect(importBook.size, 0);
      });
    });

    group('文件属性缓存', () {
      test('重复读取只查询一次：删除文件后仍返回缓存值', () async {
        final file = File('${tempDir.path}/cached.txt');
        await file.writeAsString('content');
        final importBook = ImportBook(file: file);

        // 首次访问触发 stat
        expect(importBook.size, 7);

        // 删除底层文件
        await file.delete();

        // 若未缓存，此处会重新 stat 并降级为 0；
        // 缓存生效则应继续返回首次读取到的 7。
        expect(importBook.size, 7);
        expect(importBook.isDir, isFalse);
      });

      test('prefetchStat 后读取不再触发 stat', () async {
        final file = File('${tempDir.path}/prefetch.txt');
        await file.writeAsString('abc');
        final importBook = ImportBook(file: file);

        importBook.prefetchStat();
        await file.delete();

        expect(importBook.size, 3);
      });

      test('prefetchStat 幂等，多次调用结果一致', () async {
        final file = File('${tempDir.path}/idempotent.txt');
        await file.writeAsString('12345');
        final importBook = ImportBook(file: file);

        importBook.prefetchStat();
        final first = importBook.size;
        importBook.prefetchStat();

        expect(importBook.size, first);
        expect(first, 5);
      });
    });

    group('相等性', () {
      test('相同路径视为相等', () {
        final a = ImportBook(file: File('/tmp/a.txt'));
        final b = ImportBook(file: File('/tmp/a.txt'));

        expect(a, equals(b));
        expect(a.hashCode, b.hashCode);
      });

      test('不同路径不相等', () {
        final a = ImportBook(file: File('/tmp/a.txt'));
        final b = ImportBook(file: File('/tmp/b.txt'));

        expect(a, isNot(equals(b)));
      });
    });
  });
}
