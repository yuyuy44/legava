import 'package:test/test.dart';
import 'package:legava/utils/alphanum_comparator.dart';

void main() {
  group('AlphanumComparator', () {
    group('compare', () {
      test('equal strings', () {
        expect(AlphanumComparator.compare('abc', 'abc'), 0);
      });

      test('empty strings', () {
        expect(AlphanumComparator.compare('', ''), 0);
      });

      // 注意：原项目末尾是 `return s1Length - s2Length`，返回的是**长度差**而非 ±1，
      // 比较器只用符号，故此处断言符号即可。
      test('first empty is less', () {
        expect(AlphanumComparator.compare('', 'abc'), lessThan(0));
      });

      test('second empty is less', () {
        expect(AlphanumComparator.compare('abc', ''), greaterThan(0));
      });

      test('natural number ordering', () {
        expect(AlphanumComparator.compare('2', '10'), lessThan(0));
      });

      test('string ordering for non-numeric', () {
        expect(AlphanumComparator.compare('abc', 'def'), lessThan(0));
      });

      test('mixed alphanumeric', () {
        final list = ['file10', 'file2', 'file1'];
        list.sortAlphanum();
        expect(list, ['file1', 'file2', 'file10']);
      });

      test('numbers only', () {
        final list = ['10', '2', '1', '20', '3'];
        list.sortAlphanum();
        expect(list, ['1', '2', '3', '10', '20']);
      });

      test('same prefix different numbers', () {
        expect(AlphanumComparator.compare('chapter1', 'chapter10'), lessThan(0));
        expect(AlphanumComparator.compare('chapter2', 'chapter10'), lessThan(0));
      });
    });

    // 以下期望值均来自本机 JDK 跑 AlphanumComparator.kt 的 Java 直译版取到的基准值
    // （53361 组随机 + 定向比对全部一致）。
    // 旧实现是「逐字符比较 + 前导零特判」，与原项目的「分段（chunk）比较」不等价，
    // 在 backup01.zip vs backup100.zip、backup1.zip vs backup-1 上结果相反。
    group('与原项目对齐：分段比较语义', () {
      test('前导零不做特殊处理，仍按数字段长度比较', () {
        expect(AlphanumComparator.compare('01', '100'), lessThan(0));
        expect(AlphanumComparator.compare('100', '01'), greaterThan(0));
        expect(
          AlphanumComparator.compare('file_007.txt', 'file_70.txt'),
          greaterThan(0),
        );
      });

      test('非数字段按整段字符串比较（分段级，非逐字符）', () {
        // 第一段 "backup" vs "backup-"："backup" 是前缀，故较小
        expect(AlphanumComparator.compare('backup1.zip', 'backup-1'), lessThan(0));
        expect(AlphanumComparator.compare('backup-1', 'backup1.zip'), greaterThan(0));
      });

      test('小数按段比较', () {
        expect(AlphanumComparator.compare('v1.9', 'v1.10'), lessThan(0));
      });

      test('备份文件名排序顺序与原项目一致', () {
        final files = [
          'backup1.zip',
          'backup2.zip',
          'backup10.zip',
          'backup100.zip',
          'backup01.zip',
          'backup001.zip',
          'backup2024-1-1.zip',
          'backup2024-01-01.zip',
          'backup2024-12-31.zip',
          'backup-1',
          'backup-0001',
          'backup-10000',
          'file_7.txt',
          'file_8.txt',
          'file_70.txt',
          'file_007.txt',
          'v1.0',
          'v1.9',
          'v1.00',
          'v1.10',
        ];
        files.sort(AlphanumComparator.compare);

        expect(files, [
          'backup1.zip',
          'backup2.zip',
          'backup01.zip',
          'backup10.zip',
          'backup001.zip',
          'backup100.zip',
          'backup2024-1-1.zip',
          'backup2024-01-01.zip',
          'backup2024-12-31.zip',
          'backup-1',
          'backup-0001',
          'backup-10000',
          'file_7.txt',
          'file_8.txt',
          'file_70.txt',
          'file_007.txt',
          'v1.0',
          'v1.9',
          'v1.00',
          'v1.10',
        ]);
      });
    });

    group('compareIgnoreCase', () {
      test('ignores case', () {
        expect(AlphanumComparator.compareIgnoreCase('ABC', 'abc'), 0);
      });

      test('case insensitive natural sort', () {
        final list = ['File10', 'file2', 'FILE1'];
        list.sortAlphanum(ignoreCase: true);
        expect(list[0].toLowerCase(), 'file1');
        expect(list[1].toLowerCase(), 'file2');
        expect(list[2].toLowerCase(), 'file10');
      });
    });

    group('sortedAlphanum', () {
      test('returns new sorted list', () {
        final original = ['b10', 'b2', 'a1', 'a10'];
        final sorted = original.sortedAlphanum();
        expect(original, ['b10', 'b2', 'a1', 'a10']); // original unchanged
        expect(sorted.first, 'a1');
      });
    });
  });
}
