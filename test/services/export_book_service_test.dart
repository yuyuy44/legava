/// ExportBookService unit tests for pure-logic methods
library;

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:charset/charset.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/data/entities/book_chapter.dart';
import 'package:legava_flutter/services/export_book_service.dart';

// ============================================================================
// Pure-logic mirrors of private methods in ExportBookService.
// These replicate the exact logic so we can test it in isolation.
// ============================================================================

/// Mirrors ExportBookService._escapeXml
String escapeXml(String text) {
  return text
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}

/// Mirrors ExportBookService._getEncoding
Encoding getEncoding(String charset) {
  switch (charset.toUpperCase()) {
    case 'GBK':
    case 'GB2312':
      return gbk;
    case 'BIG5':
      return utf8;
    default:
      return utf8;
  }
}

/// Mirrors ExportBookService._generateCss
String generateCss() {
  return '''
@charset "UTF-8";
body {
  font-family: "Microsoft YaHei", Arial, sans-serif;
  line-height: 1.8;
  margin: 0;
  padding: 10px;
}
h1 {
  color: #333;
  border-bottom: 2px solid #eee;
  padding-bottom: 10px;
}
h2 {
  color: #666;
  margin-top: 30px;
}
p {
  text-indent: 2em;
  margin: 0.5em 0;
}
''';
}

/// Mirrors ExportBookService._generateContentOpf
String generateContentOpf(Book book, List<BookChapter> chapters) {
  final buffer = StringBuffer();
  buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
  buffer.writeln(
    '<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="BookId">',
  );

  buffer.writeln(
    '  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:opf="http://www.idpf.org/2007/opf">',
  );
  buffer.writeln('    <dc:title>${escapeXml(book.name)}</dc:title>');
  buffer.writeln(
    '    <dc:creator opf:role="aut">${escapeXml(book.getRealAuthor())}</dc:creator>',
  );
  buffer.writeln('    <dc:language>zh</dc:language>');
  buffer.writeln(
    '    <dc:date>${DateTime.now().toIso8601String()}</dc:date>',
  );
  buffer.writeln('    <dc:publisher>Legado</dc:publisher>');
  buffer.writeln(
    '    <dc:description>${escapeXml(book.getDisplayIntro() ?? '')}</dc:description>',
  );
  buffer.writeln('    <meta name="cover" content="cover-image"/>');
  buffer.writeln('  </metadata>');

  buffer.writeln('  <manifest>');
  buffer.writeln(
    '    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>',
  );
  buffer.writeln(
    '    <item id="cover" href="Text/cover.html" media-type="application/xhtml+xml"/>',
  );
  buffer.writeln(
    '    <item id="intro" href="Text/intro.html" media-type="application/xhtml+xml"/>',
  );
  buffer.writeln(
    '    <item id="css" href="styles/main.css" media-type="text/css"/>',
  );

  for (int i = 0; i < chapters.length; i++) {
    buffer.writeln(
      '    <item id="chapter_$i" href="Text/chapter_$i.html" media-type="application/xhtml+xml"/>',
    );
  }

  buffer.writeln('  </manifest>');

  buffer.writeln('  <spine toc="ncx">');
  buffer.writeln('    <itemref idref="cover"/>');
  buffer.writeln('    <itemref idref="intro"/>');
  for (int i = 0; i < chapters.length; i++) {
    buffer.writeln('    <itemref idref="chapter_$i"/>');
  }
  buffer.writeln('  </spine>');

  buffer.writeln('</package>');
  return buffer.toString();
}

/// Mirrors ExportBookService._generateTocNcx
String generateTocNcx(Book book, List<BookChapter> chapters) {
  final buffer = StringBuffer();
  buffer.writeln('<?xml version="1.0" encoding="UTF-8"?>');
  buffer.writeln(
    '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">',
  );
  buffer.writeln('  <head>');
  buffer.writeln('    <meta name="dtb:uid" content="${book.bookUrl}"/>');
  buffer.writeln('    <meta name="dtb:depth" content="1"/>');
  buffer.writeln('    <meta name="dtb:totalPageCount" content="0"/>');
  buffer.writeln('    <meta name="dtb:maxPageNumber" content="0"/>');
  buffer.writeln('  </head>');

  buffer.writeln(
    '  <docTitle><text>${escapeXml(book.name)}</text></docTitle>',
  );
  buffer.writeln('  <navMap>');

  for (int i = 0; i < chapters.length; i++) {
    final chapter = chapters[i];
    buffer.writeln(
      '    <navPoint id="navPoint-${i + 1}" playOrder="${i + 1}">',
    );
    buffer.writeln(
      '      <navLabel><text>${escapeXml(chapter.title)}</text></navLabel>',
    );
    buffer.writeln('      <content src="Text/chapter_$i.html"/>');
    buffer.writeln('    </navPoint>');
  }

  buffer.writeln('  </navMap>');
  buffer.writeln('</ncx>');
  return buffer.toString();
}

/// Mirrors ExportBookService._generateCoverHtml
String generateCoverHtml(Book book) {
  return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>封面</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>${escapeXml(book.name)}</h1>
  <p>作者：${escapeXml(book.getRealAuthor())}</p>
</body>
</html>''';
}

/// Mirrors ExportBookService._generateIntroHtml
String generateIntroHtml(Book book) {
  final introText = book.getDisplayIntro() ?? '';
  return '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml">
<head>
  <title>简介</title>
  <link rel="stylesheet" type="text/css" href="../styles/main.css"/>
</head>
<body>
  <h1>简介</h1>
  <p>${escapeXml(introText)}</p>
</body>
</html>''';
}

// ============================================================================
// Helper to create a Book instance for testing
// ============================================================================

Book createTestBook({
  String name = '测试书名',
  String author = '测试作者',
  String? intro,
  String? customIntro,
  String bookUrl = 'https://example.com/book1',
}) {
  return Book(
    name: name,
    author: author,
    bookUrl: bookUrl,
    intro: intro,
    customIntro: customIntro,
  );
}

BookChapter createTestChapter({
  String title = '第一章',
  String url = 'https://example.com/ch1',
  String bookUrl = 'https://example.com/book1',
  int index = 0,
}) {
  return BookChapter(
    title: title,
    url: url,
    bookUrl: bookUrl,
    index: index,
  );
}

// ============================================================================
// Tests
// ============================================================================

void main() {
  // -------------------------------------------------------------------------
  // _escapeXml
  // -------------------------------------------------------------------------
  group('escapeXml', () {
    test('escapes ampersand', () {
      expect(escapeXml('A & B'), 'A &amp; B');
    });

    test('escapes less-than', () {
      expect(escapeXml('A < B'), 'A &lt; B');
    });

    test('escapes greater-than', () {
      expect(escapeXml('A > B'), 'A &gt; B');
    });

    test('escapes double quote', () {
      expect(escapeXml('He said "hello"'), 'He said &quot;hello&quot;');
    });

    test('escapes single quote', () {
      expect(escapeXml("It's fine"), "It&apos;s fine");
    });

    test('escapes all special characters in one string', () {
      expect(
        escapeXml('&<>"\''),
        '&amp;&lt;&gt;&quot;&apos;',
      );
    });

    test('returns plain text unchanged', () {
      expect(escapeXml('Hello World'), 'Hello World');
    });

    test('handles empty string', () {
      expect(escapeXml(''), '');
    });

    test('escapes ampersand before other characters to avoid double-escaping',
        () {
      // If & is not escaped first, &lt; would become &amp;lt;
      expect(escapeXml('&lt;'), '&amp;lt;');
    });
  });

  // -------------------------------------------------------------------------
  // _getEncoding
  // -------------------------------------------------------------------------
  group('getEncoding', () {
    test('returns utf8 for UTF-8 (uppercase)', () {
      expect(getEncoding('UTF-8'), utf8);
    });

    test('returns utf8 for utf-8 (lowercase)', () {
      expect(getEncoding('utf-8'), utf8);
    });

    test('returns gbk for GBK', () {
      expect(getEncoding('GBK'), gbk);
    });

    test('returns gbk for gbk (lowercase)', () {
      expect(getEncoding('gbk'), gbk);
    });

    test('returns gbk for GB2312', () {
      expect(getEncoding('GB2312'), gbk);
    });

    test('returns gbk for gb2312 (lowercase)', () {
      expect(getEncoding('gb2312'), gbk);
    });

    test('returns utf8 for BIG5 (not supported, falls back)', () {
      expect(getEncoding('BIG5'), utf8);
    });

    test('returns utf8 for unknown charset', () {
      expect(getEncoding('iso-8859-1'), utf8);
    });

    test('returns utf8 for empty string', () {
      expect(getEncoding(''), utf8);
    });
  });

  // -------------------------------------------------------------------------
  // _generateCss
  // -------------------------------------------------------------------------
  group('generateCss', () {
    test('contains UTF-8 charset declaration', () {
      expect(generateCss(), contains('@charset "UTF-8"'));
    });

    test('contains body font-family', () {
      expect(generateCss(), contains('font-family: "Microsoft YaHei"'));
    });

    test('contains h1 styling', () {
      final css = generateCss();
      expect(css, contains('h1'));
      expect(css, contains('color: #333'));
    });

    test('contains h2 styling', () {
      final css = generateCss();
      expect(css, contains('h2'));
      expect(css, contains('color: #666'));
    });

    test('contains paragraph text-indent', () {
      expect(generateCss(), contains('text-indent: 2em'));
    });
  });

  // -------------------------------------------------------------------------
  // _generateContentOpf
  // -------------------------------------------------------------------------
  group('generateContentOpf', () {
    test('contains XML declaration', () {
      final book = createTestBook();
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<?xml version="1.0" encoding="UTF-8"?>'));
    });

    test('contains book title in metadata', () {
      final book = createTestBook(name: '我的书');
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<dc:title>我的书</dc:title>'));
    });

    test('contains book author in metadata', () {
      final book = createTestBook(author: '张三');
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<dc:creator opf:role="aut">张三</dc:creator>'));
    });

    test('escapes XML special characters in title and author', () {
      final book = createTestBook(name: 'A&B', author: 'C<D');
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<dc:title>A&amp;B</dc:title>'));
      expect(opf, contains('<dc:creator opf:role="aut">C&lt;D</dc:creator>'));
    });

    test('contains chapter manifest items', () {
      final book = createTestBook();
      final chapters = [
        createTestChapter(title: '第一章', index: 0),
        createTestChapter(title: '第二章', index: 1),
      ];
      final opf = generateContentOpf(book, chapters);
      expect(opf, contains('id="chapter_0"'));
      expect(opf, contains('id="chapter_1"'));
    });

    test('contains spine with chapter references', () {
      final book = createTestBook();
      final chapters = [
        createTestChapter(title: '第一章', index: 0),
      ];
      final opf = generateContentOpf(book, chapters);
      expect(opf, contains('<itemref idref="cover"/>'));
      expect(opf, contains('<itemref idref="intro"/>'));
      expect(opf, contains('<itemref idref="chapter_0"/>'));
    });

    test('contains language zh', () {
      final book = createTestBook();
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<dc:language>zh</dc:language>'));
    });

    test('contains publisher Legado', () {
      final book = createTestBook();
      final opf = generateContentOpf(book, []);
      expect(opf, contains('<dc:publisher>Legado</dc:publisher>'));
    });
  });

  // -------------------------------------------------------------------------
  // _generateTocNcx
  // -------------------------------------------------------------------------
  group('generateTocNcx', () {
    test('contains XML declaration', () {
      final book = createTestBook();
      final ncx = generateTocNcx(book, []);
      expect(ncx, contains('<?xml version="1.0" encoding="UTF-8"?>'));
    });

    test('contains book URL as uid', () {
      final book = createTestBook(bookUrl: 'https://example.com/book1');
      final ncx = generateTocNcx(book, []);
      expect(ncx, contains('content="https://example.com/book1"'));
    });

    test('contains book title in docTitle', () {
      final book = createTestBook(name: '测试书');
      final ncx = generateTocNcx(book, []);
      expect(ncx, contains('<text>测试书</text>'));
    });

    test('contains navPoint for each chapter', () {
      final book = createTestBook();
      final chapters = [
        createTestChapter(title: '第一章', index: 0),
        createTestChapter(title: '第二章', index: 1),
      ];
      final ncx = generateTocNcx(book, chapters);
      expect(ncx, contains('id="navPoint-1"'));
      expect(ncx, contains('id="navPoint-2"'));
      expect(ncx, contains('playOrder="1"'));
      expect(ncx, contains('playOrder="2"'));
    });

    test('escapes chapter titles in navLabel', () {
      final book = createTestBook();
      final chapters = [
        createTestChapter(title: 'A&B章', index: 0),
      ];
      final ncx = generateTocNcx(book, chapters);
      expect(ncx, contains('<text>A&amp;B章</text>'));
    });

    test('references correct chapter HTML files', () {
      final book = createTestBook();
      final chapters = [
        createTestChapter(title: '第一章', index: 0),
      ];
      final ncx = generateTocNcx(book, chapters);
      expect(ncx, contains('src="Text/chapter_0.html"'));
    });
  });

  // -------------------------------------------------------------------------
  // _generateCoverHtml
  // -------------------------------------------------------------------------
  group('generateCoverHtml', () {
    test('contains XML declaration', () {
      final book = createTestBook();
      final html = generateCoverHtml(book);
      expect(html, contains('<?xml version="1.0" encoding="UTF-8"?>'));
    });

    test('contains book name in h1', () {
      final book = createTestBook(name: '封面书名');
      final html = generateCoverHtml(book);
      expect(html, contains('<h1>封面书名</h1>'));
    });

    test('contains author with label', () {
      final book = createTestBook(author: '李四');
      final html = generateCoverHtml(book);
      expect(html, contains('作者：李四'));
    });

    test('escapes XML in book name and author', () {
      final book = createTestBook(name: 'A"B', author: "C'D");
      final html = generateCoverHtml(book);
      expect(html, contains('<h1>A&quot;B</h1>'));
      expect(html, contains('作者：C&apos;D'));
    });

    test('references CSS stylesheet', () {
      final book = createTestBook();
      final html = generateCoverHtml(book);
      expect(html, contains('href="../styles/main.css"'));
    });
  });

  // -------------------------------------------------------------------------
  // _generateIntroHtml
  // -------------------------------------------------------------------------
  group('generateIntroHtml', () {
    test('contains XML declaration', () {
      final book = createTestBook(intro: '简介内容');
      final html = generateIntroHtml(book);
      expect(html, contains('<?xml version="1.0" encoding="UTF-8"?>'));
    });

    test('contains intro heading', () {
      final book = createTestBook(intro: '简介内容');
      final html = generateIntroHtml(book);
      expect(html, contains('<h1>简介</h1>'));
    });

    test('displays intro text', () {
      final book = createTestBook(intro: '这是一本好书');
      final html = generateIntroHtml(book);
      expect(html, contains('<p>这是一本好书</p>'));
    });

    test('prefers customIntro over intro', () {
      final book = createTestBook(
        intro: '原始简介',
        customIntro: '自定义简介',
      );
      final html = generateIntroHtml(book);
      expect(html, contains('<p>自定义简介</p>'));
      expect(html, isNot(contains('原始简介')));
    });

    test('escapes XML in intro text', () {
      final book = createTestBook(intro: 'A<B&C');
      final html = generateIntroHtml(book);
      expect(html, contains('A&lt;B&amp;C'));
    });

    test('handles null intro gracefully', () {
      final book = createTestBook(intro: null);
      final html = generateIntroHtml(book);
      expect(html, contains('<p></p>'));
    });
  });

  // -------------------------------------------------------------------------
  // ExportTask.progressPercent
  // -------------------------------------------------------------------------
  group('ExportTask.progressPercent', () {
    test('returns 0.0 when totalChapters is 0', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        currentChapterIndex: 0,
        totalChapters: 0,
      );
      expect(task.progressPercent, 0.0);
    });

    test('returns 0.0 at the start (0 of 10)', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        currentChapterIndex: 0,
        totalChapters: 10,
      );
      expect(task.progressPercent, closeTo(0.0, 0.001));
    });

    test('returns 50.0 at halfway (5 of 10)', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        currentChapterIndex: 5,
        totalChapters: 10,
      );
      expect(task.progressPercent, closeTo(50.0, 0.001));
    });

    test('returns 100.0 when complete (10 of 10)', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        currentChapterIndex: 10,
        totalChapters: 10,
      );
      expect(task.progressPercent, closeTo(100.0, 0.001));
    });

    test('calculates fractional progress correctly (1 of 3)', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        currentChapterIndex: 1,
        totalChapters: 3,
      );
      expect(task.progressPercent, closeTo(33.333, 0.01));
    });
  });

  // -------------------------------------------------------------------------
  // ExportTask.copyWith
  // -------------------------------------------------------------------------
  group('ExportTask.copyWith', () {
    test('preserves unchanged fields', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.epub,
        outputPath: '/tmp/test.epub',
        currentChapterIndex: 3,
        totalChapters: 10,
        status: ExportStatus.exporting,
      );
      final copied = task.copyWith(currentChapterIndex: 5);
      expect(copied.format, ExportFormat.epub);
      expect(copied.outputPath, '/tmp/test.epub');
      expect(copied.totalChapters, 10);
      expect(copied.currentChapterIndex, 5);
    });

    test('updates status correctly', () {
      final task = ExportTask(
        book: createTestBook(),
        format: ExportFormat.txt,
        outputPath: '/tmp/test.txt',
        status: ExportStatus.exporting,
      );
      final completed = task.copyWith(status: ExportStatus.completed);
      expect(completed.status, ExportStatus.completed);
    });
  });

  // -------------------------------------------------------------------------
  // ExportStatus enum
  // -------------------------------------------------------------------------
  group('ExportStatus', () {
    test('has all expected values', () {
      expect(ExportStatus.values, contains(ExportStatus.waiting));
      expect(ExportStatus.values, contains(ExportStatus.exporting));
      expect(ExportStatus.values, contains(ExportStatus.completed));
      expect(ExportStatus.values, contains(ExportStatus.failed));
      expect(ExportStatus.values, contains(ExportStatus.cancelled));
    });
  });

  // -------------------------------------------------------------------------
  // ExportFormat enum
  // -------------------------------------------------------------------------
  group('ExportFormat', () {
    test('has all expected values', () {
      expect(ExportFormat.values, contains(ExportFormat.txt));
      expect(ExportFormat.values, contains(ExportFormat.epub));
      expect(ExportFormat.values, contains(ExportFormat.html));
    });

    test('name property returns correct strings', () {
      expect(ExportFormat.txt.name, 'txt');
      expect(ExportFormat.epub.name, 'epub');
      expect(ExportFormat.html.name, 'html');
    });
  });
}
