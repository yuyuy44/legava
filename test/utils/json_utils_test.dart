import 'package:test/test.dart';
import 'package:legava_flutter/utils/json_utils.dart';

void main() {
  group('JsonUtils', () {
    group('fromJson', () {
      test('parses valid JSON string', () {
        final result = JsonUtils.fromJson(
          '{"name":"test","value":42}',
          (map) => map,
        );
        expect(result, isNotNull);
        expect(result!['name'], 'test');
        expect(result['value'], 42);
      });

      test('returns null for null input', () {
        final result = JsonUtils.fromJson(null, (map) => map);
        expect(result, isNull);
      });

      test('returns null for empty string', () {
        final result = JsonUtils.fromJson('', (map) => map);
        expect(result, isNull);
      });

      test('returns null for invalid JSON', () {
        final result = JsonUtils.fromJson('not json', (map) => map);
        expect(result, isNull);
      });
    });

    group('fromJsonList', () {
      test('parses valid JSON array', () {
        final result = JsonUtils.fromJsonList(
          '[{"name":"a"},{"name":"b"}]',
          (map) => map['name'] as String,
        );
        expect(result, isNotNull);
        expect(result!, ['a', 'b']);
      });

      test('returns null for null input', () {
        final result = JsonUtils.fromJsonList(null, (map) => map);
        expect(result, isNull);
      });

      test('returns null for invalid JSON', () {
        final result = JsonUtils.fromJsonList('not json', (map) => map);
        expect(result, isNull);
      });
    });

    group('toJson', () {
      test('encodes object to JSON string', () {
        final result = JsonUtils.toJson({'key': 'value'});
        expect(result, '{"key":"value"}');
      });

      test('encodes list', () {
        final result = JsonUtils.toJson([1, 2, 3]);
        expect(result, '[1,2,3]');
      });
    });

    group('toJsonPretty', () {
      test('encodes with indentation', () {
        final result = JsonUtils.toJsonPretty({'key': 'value'});
        expect(result, contains('\n'));
        expect(result, contains('  '));
      });
    });

    group('camelToSnakeKeys', () {
      test('converts simple camelCase keys', () {
        final result = JsonUtils.camelToSnakeKeys({
          'sourceUrl': 'https://example.com',
          'sourceName': 'test',
        });
        expect(result.containsKey('source_url'), true);
        expect(result.containsKey('source_name'), true);
        expect(result['source_url'], 'https://example.com');
      });

      test('converts nested Map keys', () {
        final result = JsonUtils.camelToSnakeKeys({
          'ruleSearch': {'checkKeyWord': 'test'},
        });
        expect(result.containsKey('rule_search'), true);
        final nested = result['rule_search'] as Map<String, dynamic>;
        expect(nested.containsKey('check_key_word'), true);
      });

      test('converts List of Maps', () {
        final result = JsonUtils.camelToSnakeKeys({
          'items': [
            {'bookUrl': 'url1'},
          ],
        });
        final items = result['items'] as List;
        final firstItem = items[0] as Map<String, dynamic>;
        expect(firstItem.containsKey('book_url'), true);
      });

      test('preserves already snake_case keys', () {
        final result = JsonUtils.camelToSnakeKeys({'book_url': 'url'});
        expect(result.containsKey('book_url'), true);
      });

      test('handles empty map', () {
        final result = JsonUtils.camelToSnakeKeys({});
        expect(result, {});
      });

      test('handles single character keys', () {
        final result = JsonUtils.camelToSnakeKeys({'a': 1});
        expect(result, {'a': 1});
      });

      test('handles uppercase first letter', () {
        final result = JsonUtils.camelToSnakeKeys({'BookUrl': 'url'});
        expect(result.containsKey('book_url'), true);
      });
    });

    group('snakeToCamelKeys', () {
      test('converts simple snake_case keys', () {
        final result = JsonUtils.snakeToCamelKeys({
          'book_url': 'https://example.com',
          'book_name': 'test',
        });
        expect(result.containsKey('bookUrl'), true);
        expect(result.containsKey('bookName'), true);
      });

      test('skips null values', () {
        final result = JsonUtils.snakeToCamelKeys({
          'book_url': 'url',
          'book_group': null,
        });
        expect(result.containsKey('bookUrl'), true);
        expect(result.containsKey('bookGroup'), false);
      });

      test('converts nested Map keys', () {
        final result = JsonUtils.snakeToCamelKeys({
          'rule_search': {'check_key_word': 'test'},
        });
        expect(result.containsKey('ruleSearch'), true);
        final nested = result['ruleSearch'] as Map<String, dynamic>;
        expect(nested.containsKey('checkKeyWord'), true);
      });

      test('converts List of Maps', () {
        final result = JsonUtils.snakeToCamelKeys({
          'items': [
            {'book_url': 'url1'},
          ],
        });
        final items = result['items'] as List;
        final firstItem = items[0] as Map<String, dynamic>;
        expect(firstItem.containsKey('bookUrl'), true);
      });

      test('handles empty map', () {
        final result = JsonUtils.snakeToCamelKeys({});
        expect(result, {});
      });
    });
  });
}
