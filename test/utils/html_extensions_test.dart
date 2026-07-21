import 'package:test/test.dart';
import 'package:legava_flutter/utils/html_extensions.dart';

void main() {
  group('HtmlExtensions', () {
    group('parseHtml', () {
      test('parses valid HTML', () {
        final doc = HtmlExtensions.parseHtml(
          '<html><body><h1>Hello</h1></body></html>',
        );
        expect(doc, isNotNull);
      });

      test('returns null for empty string', () {
        final doc = HtmlExtensions.parseHtml('');
        expect(doc, isNull);
      });
    });

    group('parseFragment', () {
      test('parses HTML fragment', () {
        final frag = HtmlExtensions.parseFragment('<p>Hello</p>');
        expect(frag, isNotNull);
      });

      test('returns null for empty string', () {
        final frag = HtmlExtensions.parseFragment('');
        expect(frag, isNull);
      });
    });

    group('selectOne', () {
      test('selects element by CSS selector', () {
        final doc = HtmlExtensions.parseHtml(
          '<div class="content"><p>Hello</p></div>',
        );
        final element = HtmlExtensions.selectOne(doc!, 'p');
        expect(element, isNotNull);
        expect(element!.text, 'Hello');
      });

      test('returns null for no match', () {
        final doc = HtmlExtensions.parseHtml('<div>Hello</div>');
        final element = HtmlExtensions.selectOne(doc!, 'p');
        expect(element, isNull);
      });
    });

    group('selectAll', () {
      test('selects multiple elements', () {
        final doc = HtmlExtensions.parseHtml(
          '<ul><li>A</li><li>B</li><li>C</li></ul>',
        );
        final elements = HtmlExtensions.selectAll(doc!, 'li');
        expect(elements.length, 3);
      });

      test('returns empty list for no match', () {
        final doc = HtmlExtensions.parseHtml('<div>Hello</div>');
        final elements = HtmlExtensions.selectAll(doc!, 'li');
        expect(elements, []);
      });
    });

    group('getText', () {
      test('gets text from element', () {
        final doc = HtmlExtensions.parseHtml('<p>Hello World</p>');
        final element = doc!.querySelector('p');
        expect(HtmlExtensions.getText(element), 'Hello World');
      });

      test('returns default for null element', () {
        expect(HtmlExtensions.getText(null), '');
        expect(HtmlExtensions.getText(null, defaultValue: 'N/A'), 'N/A');
      });
    });

    group('getAttribute', () {
      test('gets attribute value', () {
        final doc = HtmlExtensions.parseHtml(
          '<a href="https://example.com">Link</a>',
        );
        final element = doc!.querySelector('a');
        expect(
          HtmlExtensions.getAttribute(element, 'href'),
          'https://example.com',
        );
      });

      test('returns default for missing attribute', () {
        final doc = HtmlExtensions.parseHtml('<a>Link</a>');
        final element = doc!.querySelector('a');
        expect(
          HtmlExtensions.getAttribute(element, 'href', defaultValue: ''),
          '',
        );
      });
    });

    group('getLinkHref', () {
      test('gets href from link', () {
        final doc = HtmlExtensions.parseHtml(
          '<a href="https://example.com">Link</a>',
        );
        final element = doc!.querySelector('a');
        expect(HtmlExtensions.getLinkHref(element), 'https://example.com');
      });
    });

    group('getImageSrc', () {
      test('gets src from image', () {
        final doc = HtmlExtensions.parseHtml('<img src="image.jpg">');
        final element = doc!.querySelector('img');
        expect(HtmlExtensions.getImageSrc(element), 'image.jpg');
      });
    });

    group('getAllLinks', () {
      test('extracts all links', () {
        final doc = HtmlExtensions.parseHtml(
          '<a href="https://a.com">A</a><a href="https://b.com">B</a>',
        );
        final links = HtmlExtensions.getAllLinks(doc!);
        expect(links.length, 2);
        expect(links[0]['href'], 'https://a.com');
        expect(links[1]['href'], 'https://b.com');
      });
    });

    group('getAllImages', () {
      test('extracts all images', () {
        final doc = HtmlExtensions.parseHtml(
          '<img src="1.jpg" alt="A"><img src="2.jpg" alt="B">',
        );
        final images = HtmlExtensions.getAllImages(doc!);
        expect(images.length, 2);
        expect(images[0]['src'], '1.jpg');
        expect(images[1]['src'], '2.jpg');
      });
    });

    group('removeTags', () {
      test('removes HTML tags', () {
        expect(
          HtmlExtensions.removeTags('<p>Hello <b>World</b></p>'),
          'Hello World',
        );
      });

      test('returns original for empty input', () {
        expect(HtmlExtensions.removeTags(''), '');
      });
    });

    group('cleanHtml', () {
      test('removes script tags', () {
        final result = HtmlExtensions.cleanHtml(
          '<p>Hello</p><script>alert("xss")</script>',
        );
        expect(result, isNot(contains('script')));
        expect(result, contains('Hello'));
      });

      test('removes style tags', () {
        final result = HtmlExtensions.cleanHtml(
          '<p>Hello</p><style>body{color:red}</style>',
        );
        expect(result, isNot(contains('style')));
      });
    });

    group('toAbsoluteUrl', () {
      test('absolute URL returned as-is', () {
        expect(
          HtmlExtensions.toAbsoluteUrl(
            'https://example.com',
            'https://other.com/page',
          ),
          'https://other.com/page',
        );
      });

      test('protocol-relative URL', () {
        expect(
          HtmlExtensions.toAbsoluteUrl(
            'https://example.com',
            '//cdn.example.com/img.jpg',
          ),
          'https://cdn.example.com/img.jpg',
        );
      });

      test('root-relative URL', () {
        expect(
          HtmlExtensions.toAbsoluteUrl(
            'https://example.com/base/',
            '/page.html',
          ),
          'https://example.com/page.html',
        );
      });

      test('relative URL', () {
        final result = HtmlExtensions.toAbsoluteUrl(
          'https://example.com/base/',
          'page.html',
        );
        expect(result, 'https://example.com/base/page.html');
      });

      test('empty relative returns base', () {
        expect(
          HtmlExtensions.toAbsoluteUrl('https://example.com', ''),
          'https://example.com',
        );
      });
    });

    group('extractTitle', () {
      test('extracts h1 title', () {
        final doc = HtmlExtensions.parseHtml(
          '<html><body><h1>My Title</h1></body></html>',
        );
        expect(HtmlExtensions.extractTitle(doc!), 'My Title');
      });

      test('extracts title tag', () {
        final doc = HtmlExtensions.parseHtml(
          '<html><head><title>Page Title</title></head><body></body></html>',
        );
        expect(HtmlExtensions.extractTitle(doc!), 'Page Title');
      });
    });

    group('extractMetadata', () {
      test('extracts meta tags', () {
        final doc = HtmlExtensions.parseHtml(
          '<html><head><meta name="description" content="Test page"><meta property="og:title" content="OG Title"></head><body></body></html>',
        );
        final metadata = HtmlExtensions.extractMetadata(doc!);
        expect(metadata['description'], 'Test page');
        expect(metadata['og:title'], 'OG Title');
      });
    });

    group('String extensions', () {
      test('parseHtml extension', () {
        final doc = '<p>Hello</p>'.parseHtml();
        expect(doc, isNotNull);
      });

      test('removeHtmlTags extension', () {
        expect('<p>Hello</p>'.removeHtmlTags(), 'Hello');
      });
    });
  });
}
