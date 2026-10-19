import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/http/str_response.dart';

void main() {
  group('StrResponse', () {
    group('constructor', () {
      test('with all fields', () {
        final response = StrResponse(
          body: 'hello',
          errorBody: 'error body',
          url: 'https://example.com',
          code: 200,
          message: 'OK',
        );

        expect(response.body, 'hello');
        expect(response.errorBody, 'error body');
        expect(response.url, 'https://example.com');
        expect(response.code, 200);
        expect(response.message, 'OK');
        expect(response.dioResponse, isNull);
        expect(response.httpResponse, isNull);
      });

      test('with minimal fields (url, code, message)', () {
        final response = StrResponse(
          url: 'https://example.com',
          code: 404,
          message: 'Not Found',
        );

        expect(response.url, 'https://example.com');
        expect(response.code, 404);
        expect(response.message, 'Not Found');
        expect(response.body, isNull);
        expect(response.errorBody, isNull);
        expect(response.dioResponse, isNull);
        expect(response.httpResponse, isNull);
      });

      test('with body only and no errorBody', () {
        final response = StrResponse(
          body: 'response content',
          url: 'https://example.com/api',
          code: 200,
          message: 'OK',
        );

        expect(response.body, 'response content');
        expect(response.errorBody, isNull);
      });

      test('with errorBody only and no body', () {
        final response = StrResponse(
          errorBody: 'something went wrong',
          url: 'https://example.com/api',
          code: 500,
          message: 'Internal Server Error',
        );

        expect(response.body, isNull);
        expect(response.errorBody, 'something went wrong');
      });

      test('with empty strings', () {
        final response = StrResponse(
          body: '',
          errorBody: '',
          url: '',
          code: 0,
          message: '',
        );

        expect(response.body, '');
        expect(response.errorBody, '');
        expect(response.url, '');
        expect(response.code, 0);
        expect(response.message, '');
      });

      test('callTime defaults to 0 and is included in bindings', () {
        final response = StrResponse(
          body: 'ok',
          url: 'https://example.com',
          code: 200,
          message: 'OK',
        );

        expect(response.callTime, 0);
        expect(response.toJsonBindings()['callTime'], 0);
      });

      test('callTime records elapsed milliseconds', () {
        final response = StrResponse(
          body: 'ok',
          url: 'https://example.com',
          code: 200,
          message: 'OK',
          callTime: 123,
        );

        expect(response.callTime, 123);
        expect(response.toJsonBindings()['callTime'], 123);
      });
    });

    group('StrResponse.error factory', () {
      test('creates error response with code 0', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Connection refused',
        );

        expect(response.code, 0);
      });

      test('sets errorBody to the error string', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Connection refused',
        );

        expect(response.errorBody, 'Connection refused');
      });

      test('sets message to the error string', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Connection refused',
        );

        expect(response.message, 'Connection refused');
      });

      test('sets body to empty string', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Connection refused',
        );

        expect(response.body, '');
      });

      test('sets url correctly', () {
        final response = StrResponse.error(
          url: 'https://example.com/fail',
          error: 'Timeout',
        );

        expect(response.url, 'https://example.com/fail');
      });

      test('has no dio or http response objects', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Error',
        );

        expect(response.dioResponse, isNull);
        expect(response.httpResponse, isNull);
      });

      test('isSuccessful is false for error response', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Error',
        );

        expect(response.isSuccessful, isFalse);
      });
    });

    group('isSuccessful', () {
      test('200 returns true', () {
        final response = StrResponse(url: '', code: 200, message: '');
        expect(response.isSuccessful, isTrue);
      });

      test('201 returns true', () {
        final response = StrResponse(url: '', code: 201, message: '');
        expect(response.isSuccessful, isTrue);
      });

      test('299 returns true', () {
        final response = StrResponse(url: '', code: 299, message: '');
        expect(response.isSuccessful, isTrue);
      });

      test('300 returns false', () {
        final response = StrResponse(url: '', code: 300, message: '');
        expect(response.isSuccessful, isFalse);
      });

      test('404 returns false', () {
        final response = StrResponse(url: '', code: 404, message: '');
        expect(response.isSuccessful, isFalse);
      });

      test('500 returns false', () {
        final response = StrResponse(url: '', code: 500, message: '');
        expect(response.isSuccessful, isFalse);
      });

      test('100 returns false', () {
        final response = StrResponse(url: '', code: 100, message: '');
        expect(response.isSuccessful, isFalse);
      });

      test('0 returns false', () {
        final response = StrResponse(url: '', code: 0, message: '');
        expect(response.isSuccessful, isFalse);
      });
    });

    group('headers', () {
      test('returns empty map when no response objects', () {
        final response = StrResponse(
          url: 'https://example.com',
          code: 200,
          message: 'OK',
        );

        expect(response.headers, isEmpty);
      });

      test('returns empty map for error response', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Error',
        );

        expect(response.headers, isEmpty);
      });
    });

    group('contentType', () {
      test('returns null when no headers', () {
        final response = StrResponse(
          url: 'https://example.com',
          code: 200,
          message: 'OK',
        );

        expect(response.contentType, isNull);
      });

      test('returns null for error response', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Error',
        );

        expect(response.contentType, isNull);
      });
    });

    group('toString', () {
      test('returns correct format', () {
        final response = StrResponse(
          url: 'https://example.com/page',
          code: 200,
          message: 'OK',
        );

        expect(
          response.toString(),
          'StrResponse{code: 200, url: https://example.com/page}',
        );
      });

      test('includes error code', () {
        final response = StrResponse(
          url: 'https://example.com',
          code: 500,
          message: 'Internal Server Error',
        );

        expect(
          response.toString(),
          'StrResponse{code: 500, url: https://example.com}',
        );
      });

      test('includes code 0 for error response', () {
        final response = StrResponse.error(
          url: 'https://example.com',
          error: 'Failed',
        );

        expect(
          response.toString(),
          'StrResponse{code: 0, url: https://example.com}',
        );
      });
    });

    group('field access', () {
      test('url returns the correct value', () {
        final response = StrResponse(
          url: 'https://example.com/test',
          code: 200,
          message: 'OK',
        );

        expect(response.url, 'https://example.com/test');
      });

      test('message returns the correct value', () {
        final response = StrResponse(url: '', code: 403, message: 'Forbidden');

        expect(response.message, 'Forbidden');
      });

      test('body returns null when not provided', () {
        final response = StrResponse(url: '', code: 200, message: '');

        expect(response.body, isNull);
      });

      test('errorBody returns null when not provided', () {
        final response = StrResponse(url: '', code: 200, message: '');

        expect(response.errorBody, isNull);
      });
    });
  });
}
