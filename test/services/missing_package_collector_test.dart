import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/services/missing_package_collector.dart';

void main() {
  setUp(MissingPackageCollector.clear);
  tearDown(MissingPackageCollector.clear);

  test('按书源聚合缺包并按调用次数排序', () {
    MissingPackageCollector.record('a.Missing', url: 'u1');
    MissingPackageCollector.record('b.Missing', url: 'u1');
    MissingPackageCollector.record('b.Missing', url: 'u1');
    MissingPackageCollector.record('a.Missing', url: 'u2');

    expect(
      MissingPackageCollector.bySource['u1'],
      '2×  b.Missing\n1×  a.Missing',
    );
    expect(MissingPackageCollector.report(), contains('2×  b.Missing'));
    expect(MissingPackageCollector.report(), contains('2×  a.Missing'));
  });

  test('有缺口的书源写入固定兼容分组', () {
    MissingPackageCollector.record('a.Missing', url: 'u1');
    final source = BookSource(bookSourceUrl: 'u1', bookSourceName: 'test');
    MissingPackageCollector.applyGroup(source);
    expect(source.bookSourceGroup, MissingPackageCollector.compatGroup);
  });
}
