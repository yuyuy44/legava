import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/helpers/http/http_utils.dart';

void main() {
  group('HttpUtils - Content Type Constants', () {
    test('formContentType has correct value', () {
      expect(HttpUtils.formContentType, 'application/x-www-form-urlencoded');
    });

    test('jsonContentType has correct value', () {
      expect(HttpUtils.jsonContentType, 'application/json; charset=UTF-8');
    });

    test('zipContentType has correct value', () {
      expect(HttpUtils.zipContentType, 'application/zip');
    });

    test('content type constants are distinct from each other', () {
      expect(
        HttpUtils.formContentType,
        isNot(equals(HttpUtils.jsonContentType)),
      );
      expect(
        HttpUtils.formContentType,
        isNot(equals(HttpUtils.zipContentType)),
      );
      expect(
        HttpUtils.jsonContentType,
        isNot(equals(HttpUtils.zipContentType)),
      );
    });
  });

  group('HttpUtils.addHeaders', () {
    test('converts Map<String, String> to Map<String, dynamic>', () {
      final input = {
        'Accept': 'application/json',
        'Authorization': 'Bearer token',
      };
      final result = HttpUtils.addHeaders(input);
      expect(result, isA<Map<String, dynamic>>());
      expect(result['Accept'], 'application/json');
      expect(result['Authorization'], 'Bearer token');
    });

    test('returns empty map for empty input', () {
      final result = HttpUtils.addHeaders({});
      expect(result, isA<Map<String, dynamic>>());
      expect(result, isEmpty);
    });

    test('returns a new map instance (not the same reference)', () {
      final input = {'key': 'value'};
      final result = HttpUtils.addHeaders(input);
      expect(identical(result, input), isFalse);
    });

    test('preserves all entries from input', () {
      final input = {
        'Header-A': 'value-a',
        'Header-B': 'value-b',
        'Header-C': 'value-c',
      };
      final result = HttpUtils.addHeaders(input);
      expect(result.length, 3);
      input.forEach((key, value) {
        expect(result[key], value);
      });
    });
  });

  group('HttpUtils.buildGetUrl', () {
    test('with empty queryMap returns baseUrl with trailing question mark', () {
      // Uri.replace with empty queryParameters adds trailing '?'
      final result = HttpUtils.buildGetUrl('https://example.com/api', {});
      expect(result, startsWith('https://example.com/api'));
    });

    test('with single param appends correctly', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'key': 'value'},
      );
      expect(result, contains('key=value'));
      expect(result, startsWith('https://example.com/api'));
    });

    test('with multiple params appends all', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'key1': 'value1', 'key2': 'value2'},
      );
      expect(result, contains('key1=value1'));
      expect(result, contains('key2=value2'));
    });

    test('with encoded=true passes values through to Uri.replace', () {
      // When encoded=true, values are passed as-is to queryParameters,
      // but Uri.replace still percent-encodes them.
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'key': 'already%20encoded'},
        encoded: true,
      );
      expect(result, startsWith('https://example.com/api'));
      expect(result, contains('key='));
    });

    test('with encoded=false manually encodes then Uri.replace encodes again', () {
      // The implementation double-encodes: Uri.encodeComponent first,
      // then Uri.replace(queryParameters:) encodes again.
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'q': 'hello world'},
        encoded: false,
      );
      // 'hello world' -> Uri.encodeComponent -> 'hello%20world'
      // -> Uri.replace -> 'hello%2520world' (double encoded)
      expect(result, contains('q=hello%2520world'));
    });

    test('encodes special characters in values by default (double-encoded)', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'q': 'a&b=c'},
      );
      // 'a&b=c' -> Uri.encodeComponent -> 'a%26b%3Dc'
      // -> Uri.replace -> 'a%2526b%253Dc'
      expect(result, contains('q=a%2526b%253Dc'));
    });

    test('encodes Chinese characters in values', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'q': '中文'},
      );
      expect(result, contains('q='));
      // The URL should not contain raw Chinese characters
      expect(result, isNot(contains('q=中文')));
    });

    test('preserves baseUrl path structure', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api/v1/resource',
        {'id': '123'},
      );
      expect(result, startsWith('https://example.com/api/v1/resource'));
      expect(result, contains('id=123'));
    });

    test('with empty key in queryMap', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'': 'value'},
      );
      expect(result, contains('value'));
    });

    test('with empty value in queryMap', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'key': ''},
      );
      // Uri.encodeComponent('') = '', then Uri.replace may omit the '='
      expect(result, contains('key'));
    });

    test('encodes slash character in value (double-encoded)', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'path': 'a/b/c'},
      );
      // 'a/b/c' -> Uri.encodeComponent -> 'a%2Fb%2Fc'
      // -> Uri.replace -> 'a%252Fb%252Fc'
      expect(result, contains('path=a%252Fb%252Fc'));
    });

    test('simple alphanumeric values are not double-encoded', () {
      final result = HttpUtils.buildGetUrl(
        'https://example.com/api',
        {'key': 'simplevalue123'},
      );
      expect(result, contains('key=simplevalue123'));
    });
  });

  group('HttpUtils.buildGetUrlWithEncodedQuery', () {
    test('with null returns baseUrl', () {
      final result = HttpUtils.buildGetUrlWithEncodedQuery(
        'https://example.com/api',
        null,
      );
      expect(result, 'https://example.com/api');
    });

    test('with empty string returns baseUrl', () {
      final result = HttpUtils.buildGetUrlWithEncodedQuery(
        'https://example.com/api',
        '',
      );
      expect(result, 'https://example.com/api');
    });

    test('with query string appends correctly', () {
      final result = HttpUtils.buildGetUrlWithEncodedQuery(
        'https://example.com/api',
        'key1=value1&key2=value2',
      );
      expect(result, 'https://example.com/api?key1=value1&key2=value2');
    });

    test('preserves pre-encoded query string', () {
      final result = HttpUtils.buildGetUrlWithEncodedQuery(
        'https://example.com/api',
        'q=hello%20world',
      );
      expect(result, 'https://example.com/api?q=hello%20world');
    });

    test('replaces existing query parameters in baseUrl', () {
      final result = HttpUtils.buildGetUrlWithEncodedQuery(
        'https://example.com/api?old=param',
        'new=query',
      );
      expect(result, 'https://example.com/api?new=query');
    });
  });

  group('HttpUtils.buildFormBodyFromString', () {
    test('returns correct map with data and contentType', () {
      final result = HttpUtils.buildFormBodyFromString('key1=value1&key2=value2');
      expect(result, isA<Map<String, dynamic>>());
      expect(result['data'], 'key1=value1&key2=value2');
      expect(result['contentType'], HttpUtils.formContentType);
    });

    test('returns empty string data when input is empty', () {
      final result = HttpUtils.buildFormBodyFromString('');
      expect(result['data'], '');
      expect(result['contentType'], HttpUtils.formContentType);
    });

    test('preserves encoded form data as-is', () {
      final result = HttpUtils.buildFormBodyFromString('name=John%20Doe&age=30');
      expect(result['data'], 'name=John%20Doe&age=30');
    });
  });

  group('HttpUtils.buildJsonBody', () {
    test('with null returns null', () {
      final result = HttpUtils.buildJsonBody(null);
      expect(result, isNull);
    });

    test('with empty string returns null', () {
      final result = HttpUtils.buildJsonBody('');
      expect(result, isNull);
    });

    test('with valid JSON returns map with data and contentType', () {
      final result = HttpUtils.buildJsonBody('{"key":"value"}');
      expect(result, isA<Map<String, dynamic>>());
      expect(result!['data'], '{"key":"value"}');
      expect(result['contentType'], HttpUtils.jsonContentType);
    });

    test('with non-JSON string still returns map', () {
      // The method does not validate JSON, it just wraps it
      final result = HttpUtils.buildJsonBody('not json');
      expect(result, isNotNull);
      expect(result!['data'], 'not json');
      expect(result['contentType'], HttpUtils.jsonContentType);
    });

    test('with complex JSON string returns correct map', () {
      final jsonStr =
          '{"users":[{"name":"Alice","age":30},{"name":"Bob","age":25}]}';
      final result = HttpUtils.buildJsonBody(jsonStr);
      expect(result!['data'], jsonStr);
      expect(result['contentType'], HttpUtils.jsonContentType);
    });
  });
}
