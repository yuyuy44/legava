import 'package:test/test.dart';
import 'package:legava_flutter/utils/url_utils.dart';

void main() {
  group('UrlUtils', () {
    group('encode / decode', () {
      test('encodes URL', () {
        expect(UrlUtils.encode('hello world'), 'hello%20world');
      });

      test('decodes URL', () {
        expect(UrlUtils.decode('hello%20world'), 'hello world');
      });

      test('round-trip', () {
        const original = 'https://example.com/路径?q=中文';
        final encoded = UrlUtils.encode(original);
        final decoded = UrlUtils.decode(encoded);
        expect(decoded, original);
      });
    });

    group('encodeQueryParams / decodeQueryParams', () {
      test('encodes query params', () {
        final result = UrlUtils.encodeQueryParams({'key': 'value', 'q': 'test'});
        expect(result, contains('key=value'));
        expect(result, contains('q=test'));
      });

      test('decodes query params', () {
        final result = UrlUtils.decodeQueryParams('key=value&q=test');
        expect(result, {'key': 'value', 'q': 'test'});
      });

      test('empty query returns empty map', () {
        expect(UrlUtils.decodeQueryParams(''), {});
      });
    });

    group('isValidUrl', () {
      test('valid HTTP URL', () {
        expect(UrlUtils.isValidUrl('https://example.com'), true);
      });

      test('invalid URL', () {
        expect(UrlUtils.isValidUrl('not a url'), false);
      });

      test('relative URL is not valid', () {
        expect(UrlUtils.isValidUrl('/path/to/page'), false);
      });
    });

    group('isHttpUrl', () {
      test('HTTP URL', () {
        expect(UrlUtils.isHttpUrl('http://example.com'), true);
      });

      test('HTTPS URL', () {
        expect(UrlUtils.isHttpUrl('https://example.com'), true);
      });

      test('FTP URL', () {
        expect(UrlUtils.isHttpUrl('ftp://example.com'), false);
      });
    });

    group('getDomain', () {
      test('extracts domain', () {
        expect(UrlUtils.getDomain('https://www.example.com/path'), 'www.example.com');
      });

      test('invalid URL returns empty string', () {
        // Uri.parse('not a url').host returns '' for invalid URLs
        final result = UrlUtils.getDomain('not a url');
        expect(result, '');
      });
    });

    group('getPath', () {
      test('extracts path', () {
        expect(UrlUtils.getPath('https://example.com/path/to/page'), '/path/to/page');
      });
    });

    group('getQueryParams', () {
      test('extracts query params', () {
        final params = UrlUtils.getQueryParams('https://example.com?key=value&q=test');
        expect(params, {'key': 'value', 'q': 'test'});
      });

      test('no query returns empty', () {
        final params = UrlUtils.getQueryParams('https://example.com/path');
        expect(params, {});
      });
    });

    group('combineUrl', () {
      test('absolute URL returned as-is', () {
        expect(
          UrlUtils.combineUrl('https://example.com', 'https://other.com/page'),
          'https://other.com/page',
        );
      });

      test('relative path resolved', () {
        final result = UrlUtils.combineUrl('https://example.com/base/', 'page.html');
        expect(result, 'https://example.com/base/page.html');
      });

      test('root path resolved', () {
        final result = UrlUtils.combineUrl('https://example.com/base/', '/page.html');
        expect(result, 'https://example.com/page.html');
      });

      test('empty relative returns base', () {
        expect(UrlUtils.combineUrl('https://example.com', ''), 'https://example.com');
      });
    });

    group('getFileExtension', () {
      test('extracts extension', () {
        expect(UrlUtils.getFileExtension('https://example.com/image.jpg'), 'jpg');
      });

      test('no extension returns null', () {
        expect(UrlUtils.getFileExtension('https://example.com/page'), isNull);
      });
    });

    group('isImageUrl', () {
      test('jpg is image', () {
        expect(UrlUtils.isImageUrl('https://example.com/img.jpg'), true);
      });

      test('html is not image', () {
        expect(UrlUtils.isImageUrl('https://example.com/page.html'), false);
      });
    });

    group('trimTrailingSlash', () {
      test('removes trailing slash', () {
        expect(UrlUtils.trimTrailingSlash('https://example.com/'), 'https://example.com');
      });

      test('no trailing slash unchanged', () {
        expect(UrlUtils.trimTrailingSlash('https://example.com'), 'https://example.com');
      });
    });

    group('ensureProtocol', () {
      test('already has protocol', () {
        expect(UrlUtils.ensureProtocol('https://example.com'), 'https://example.com');
      });

      test('adds protocol', () {
        expect(UrlUtils.ensureProtocol('example.com'), 'https://example.com');
      });

      test('protocol-relative URL', () {
        expect(UrlUtils.ensureProtocol('//example.com'), 'https://example.com');
      });

      test('custom protocol', () {
        expect(UrlUtils.ensureProtocol('example.com', protocol: 'http'), 'http://example.com');
      });
    });
  });
}
