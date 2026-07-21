import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/helpers/http/request_method.dart';

void main() {
  group('RequestMethod', () {
    test('enum has exactly 7 values', () {
      expect(RequestMethod.values.length, 7);
    });

    group('value property', () {
      test('get value is GET', () {
        expect(RequestMethod.get.value, 'GET');
      });

      test('post value is POST', () {
        expect(RequestMethod.post.value, 'POST');
      });

      test('put value is PUT', () {
        expect(RequestMethod.put.value, 'PUT');
      });

      test('delete value is DELETE', () {
        expect(RequestMethod.delete.value, 'DELETE');
      });

      test('head value is HEAD', () {
        expect(RequestMethod.head.value, 'HEAD');
      });

      test('options value is OPTIONS', () {
        expect(RequestMethod.options.value, 'OPTIONS');
      });

      test('patch value is PATCH', () {
        expect(RequestMethod.patch.value, 'PATCH');
      });
    });

    group('toString()', () {
      test('get toString returns GET', () {
        expect(RequestMethod.get.toString(), 'GET');
      });

      test('post toString returns POST', () {
        expect(RequestMethod.post.toString(), 'POST');
      });

      test('put toString returns PUT', () {
        expect(RequestMethod.put.toString(), 'PUT');
      });

      test('delete toString returns DELETE', () {
        expect(RequestMethod.delete.toString(), 'DELETE');
      });

      test('head toString returns HEAD', () {
        expect(RequestMethod.head.toString(), 'HEAD');
      });

      test('options toString returns OPTIONS', () {
        expect(RequestMethod.options.toString(), 'OPTIONS');
      });

      test('patch toString returns PATCH', () {
        expect(RequestMethod.patch.toString(), 'PATCH');
      });
    });

    group('enum access by name', () {
      test('can access get by name', () {
        expect(RequestMethod.values.byName('get'), RequestMethod.get);
      });

      test('can access post by name', () {
        expect(RequestMethod.values.byName('post'), RequestMethod.post);
      });

      test('accessing invalid name throws', () {
        expect(
          () => RequestMethod.values.byName('invalid'),
          throwsA(isA<ArgumentError>()),
        );
      });
    });
  });
}
