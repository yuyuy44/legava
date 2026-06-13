import 'package:test/test.dart';
import 'package:legado_flutter/utils/json_extensions.dart';

void main() {
  group('JsonExtensions', () {
    group('encode / decode', () {
      test('encode object to JSON', () {
        expect(JsonExtensions.encode({'key': 'value'}), '{"key":"value"}');
      });

      test('encode null returns "null"', () {
        expect(JsonExtensions.encode(null), 'null');
      });

      test('encode pretty has indentation', () {
        final result = JsonExtensions.encodePretty({'key': 'value'});
        expect(result, contains('\n'));
      });

      test('decode valid JSON', () {
        final result = JsonExtensions.decode('{"key":"value"}');
        expect(result, isA<Map>());
        expect(result['key'], 'value');
      });

      test('decode empty string returns null', () {
        expect(JsonExtensions.decode(''), isNull);
      });
    });

    group('parseJson', () {
      test('parses valid JSON object', () {
        final result = JsonExtensions.parseJson('{"name":"test","value":42}');
        expect(result, isNotNull);
        expect(result!['name'], 'test');
        expect(result['value'], 42);
      });

      test('returns null for invalid JSON', () {
        expect(JsonExtensions.parseJson('not json'), isNull);
      });

      test('returns null for empty string', () {
        expect(JsonExtensions.parseJson(''), isNull);
      });

      test('returns null for JSON array', () {
        expect(JsonExtensions.parseJson('[1,2,3]'), isNull);
      });
    });

    group('parseJsonList', () {
      test('parses valid JSON array', () {
        final result = JsonExtensions.parseJsonList('[1,2,3]');
        expect(result, [1, 2, 3]);
      });

      test('returns null for JSON object', () {
        expect(JsonExtensions.parseJsonList('{"key":"value"}'), isNull);
      });
    });

    group('getString', () {
      test('gets string value', () {
        expect(JsonExtensions.getString({'name': 'test'}, 'name'), 'test');
      });

      test('returns default for missing key', () {
        expect(JsonExtensions.getString({}, 'name', defaultValue: 'default'), 'default');
      });

      test('converts non-string to string', () {
        expect(JsonExtensions.getString({'count': 42}, 'count'), '42');
      });
    });

    group('getInt', () {
      test('gets int value', () {
        expect(JsonExtensions.getInt({'count': 42}, 'count'), 42);
      });

      test('converts double to int', () {
        expect(JsonExtensions.getInt({'count': 42.9}, 'count'), 42);
      });

      test('parses string to int', () {
        expect(JsonExtensions.getInt({'count': '42'}, 'count'), 42);
      });

      test('returns default for missing key', () {
        expect(JsonExtensions.getInt({}, 'count', defaultValue: -1), -1);
      });
    });

    group('getDouble', () {
      test('gets double value', () {
        expect(JsonExtensions.getDouble({'price': 3.14}, 'price'), 3.14);
      });

      test('converts int to double', () {
        expect(JsonExtensions.getDouble({'price': 42}, 'price'), 42.0);
      });

      test('parses string to double', () {
        expect(JsonExtensions.getDouble({'price': '3.14'}, 'price'), 3.14);
      });
    });

    group('getBool', () {
      test('gets bool value', () {
        expect(JsonExtensions.getBool({'active': true}, 'active'), true);
      });

      test('converts int to bool', () {
        expect(JsonExtensions.getBool({'active': 1}, 'active'), true);
        expect(JsonExtensions.getBool({'active': 0}, 'active'), false);
      });

      test('converts string to bool', () {
        expect(JsonExtensions.getBool({'active': 'true'}, 'active'), true);
        expect(JsonExtensions.getBool({'active': '1'}, 'active'), true);
        expect(JsonExtensions.getBool({'active': 'false'}, 'active'), false);
      });
    });

    group('getMap', () {
      test('gets nested map', () {
        final json = {'rule': {'content': 'div.content'}};
        final result = JsonExtensions.getMap(json, 'rule');
        expect(result, isNotNull);
        expect(result!['content'], 'div.content');
      });

      test('returns null for non-map', () {
        expect(JsonExtensions.getMap({'rule': 'string'}, 'rule'), isNull);
      });
    });

    group('getList', () {
      test('gets list value', () {
        final json = {'items': [1, 2, 3]};
        expect(JsonExtensions.getList(json, 'items'), [1, 2, 3]);
      });

      test('returns null for non-list', () {
        expect(JsonExtensions.getList({'items': 'string'}, 'items'), isNull);
      });
    });

    group('hasKey', () {
      test('returns true for existing non-null key', () {
        expect(JsonExtensions.hasKey({'name': 'test'}, 'name'), true);
      });

      test('returns false for null value', () {
        expect(JsonExtensions.hasKey({'name': null}, 'name'), false);
      });

      test('returns false for missing key', () {
        expect(JsonExtensions.hasKey({}, 'name'), false);
      });
    });

    group('deepMergeJson', () {
      test('merges flat maps', () {
        final base = {'a': 1, 'b': 2};
        final override = {'b': 3, 'c': 4};
        final result = JsonExtensions.deepMergeJson(base, override);
        expect(result, {'a': 1, 'b': 3, 'c': 4});
      });

      test('recursively merges nested maps', () {
        final base = {'config': {'a': 1, 'b': 2}};
        final override = {'config': {'b': 3, 'c': 4}};
        final result = JsonExtensions.deepMergeJson(base, override);
        expect(result['config'], {'a': 1, 'b': 3, 'c': 4});
      });
    });

    group('getValueByPath', () {
      test('gets value by dot-separated path', () {
        final json = {'a': {'b': {'c': 42}}};
        expect(JsonExtensions.getValueByPath(json, 'a.b.c'), 42);
      });

      test('returns null for missing path', () {
        final json = {'a': {'b': 1}};
        expect(JsonExtensions.getValueByPath(json, 'a.x.y'), isNull);
      });

      test('gets top-level value', () {
        final json = {'name': 'test'};
        expect(JsonExtensions.getValueByPath(json, 'name'), 'test');
      });
    });

    group('isValidJson', () {
      test('valid JSON object', () {
        expect(JsonExtensions.isValidJson('{"key":"value"}'), true);
      });

      test('valid JSON array', () {
        expect(JsonExtensions.isValidJson('[1,2,3]'), true);
      });

      test('invalid JSON', () {
        expect(JsonExtensions.isValidJson('not json'), false);
      });

      test('empty string', () {
        expect(JsonExtensions.isValidJson(''), false);
      });
    });

    group('fromJsonArrayStrict', () {
      test('parses valid JSON array', () {
        final result = JsonExtensions.fromJsonArrayStrict('[1,2,3]');
        expect(result.isSuccess, true);
        expect(result.value, [1, 2, 3]);
      });

      test('returns error for null elements', () {
        final result = JsonExtensions.fromJsonArrayStrict('[1,null,3]');
        expect(result.isSuccess, false);
      });

      test('returns error for non-array', () {
        final result = JsonExtensions.fromJsonArrayStrict('{"key":"value"}');
        expect(result.isSuccess, false);
      });

      test('returns error for empty input', () {
        final result = JsonExtensions.fromJsonArrayStrict('');
        expect(result.isSuccess, false);
      });
    });

    group('fromJsonObjectStrict', () {
      test('parses valid JSON object', () {
        final result = JsonExtensions.fromJsonObjectStrict('{"key":"value"}');
        expect(result.isSuccess, true);
        expect(result.value!['key'], 'value');
      });

      test('returns error for non-object', () {
        final result = JsonExtensions.fromJsonObjectStrict('[1,2,3]');
        expect(result.isSuccess, false);
      });
    });

    group('formatJson / minifyJson', () {
      test('formatJson adds indentation', () {
        final result = JsonExtensions.formatJson('{"key":"value"}');
        expect(result, contains('\n'));
      });

      test('minifyJson removes whitespace', () {
        final result = JsonExtensions.minifyJson('{\n  "key": "value"\n}');
        expect(result, '{"key":"value"}');
      });
    });

    group('toJsonQuery / fromJsonQuery', () {
      test('converts map to query string', () {
        final result = JsonExtensions.toJsonQuery({'key': 'value', 'q': 'test'});
        expect(result, contains('key=value'));
        expect(result, contains('q=test'));
      });

      test('parses query string to map', () {
        final result = JsonExtensions.fromJsonQuery('key=value&q=test');
        expect(result, {'key': 'value', 'q': 'test'});
      });
    });

    group('String extensions', () {
      test('decodeJson extension', () {
        final result = '{"key":"value"}'.decodeJson();
        expect(result, isA<Map>());
      });

      test('isValidJson extension', () {
        expect('{"key":"value"}'.isValidJson, true);
        expect('not json'.isValidJson, false);
      });

      test('toJsonMap extension', () {
        final result = '{"key":"value"}'.toJsonMap();
        expect(result, isNotNull);
        expect(result!['key'], 'value');
      });

      test('toJsonList extension', () {
        final result = '[1,2,3]'.toJsonList();
        expect(result, [1, 2, 3]);
      });
    });
  });
}
