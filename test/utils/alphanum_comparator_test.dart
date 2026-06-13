import 'package:test/test.dart';
import 'package:legado_flutter/utils/alphanum_comparator.dart';

void main() {
  group('AlphanumComparator', () {
    group('compare', () {
      test('equal strings', () {
        expect(AlphanumComparator.compare('abc', 'abc'), 0);
      });

      test('empty strings', () {
        expect(AlphanumComparator.compare('', ''), 0);
      });

      test('first empty is less', () {
        expect(AlphanumComparator.compare('', 'abc'), -1);
      });

      test('second empty is less', () {
        expect(AlphanumComparator.compare('abc', ''), 1);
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
