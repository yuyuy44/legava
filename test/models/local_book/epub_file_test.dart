// EpubFile 解析回归测试（合成最小 EPUB 夹具）
//
// 锁定 EpubFile 对标准 EPUB2（NCX 目录）的解析：
//   1. 书籍信息（书名/作者）从 OPF metadata 解析
//   2. 章节列表从 NCX navMap 解析（标题正确）
//   3. 章节内容按资源文件提取（含正文本体）
//
// 不依赖外部二进制样本：在测试中用 archive 包合成一个最小合法 EPUB。
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:legava/constants/constants.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/models/local_book/epub_file.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<File> buildMinimalEpub() async {
    final dir = await Directory.systemTemp.createTemp('legado_epub_');
    final path = '${dir.path}/book.epub';
    final files = <String, String>{
      'mimetype': 'application/epub+zip',
      'META-INF/container.xml': '''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>''',
      'OEBPS/content.opf': '''
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="bookid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>测试书</dc:title>
    <dc:creator>测试作者</dc:creator>
    <dc:identifier id="bookid">urn:uuid:test-123</dc:identifier>
  </metadata>
  <manifest>
    <item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>
    <item id="c1" href="chapter1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="chapter2.xhtml" media-type="application/xhtml+xml"/>
  </manifest>
  <spine toc="ncx">
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>''',
      'OEBPS/toc.ncx': '''
<?xml version="1.0" encoding="UTF-8"?>
<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1">
  <head><meta name="dtb:uid" content="urn:uuid:test-123"/></head>
  <docTitle><text>测试书</text></docTitle>
  <navMap>
    <navPoint id="np1" playOrder="1"><navLabel><text>第一章</text></navLabel><content src="chapter1.xhtml"/></navPoint>
    <navPoint id="np2" playOrder="2"><navLabel><text>第二章</text></navLabel><content src="chapter2.xhtml"/></navPoint>
  </navMap>
</ncx>''',
      'OEBPS/chapter1.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>第一章</title></head><body><p>第一章正文内容。</p></body></html>',
      'OEBPS/chapter2.xhtml':
          '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>第二章</title></head><body><p>第二章正文内容。</p></body></html>',
    };

    final archive = Archive();
    files.forEach((name, content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    });
    final encoded = ZipEncoder().encode(archive);

    final file = File(path);
    await file.writeAsBytes(encoded);
    return file;
  }

  Book book0(String path) => Book(
        bookUrl: path,
        originName: 'book.epub',
        type: BookType.text | BookType.local,
      );

  group('EpubFile 解析回归', () {
    setUp(() => EpubFile.clear());
    tearDown(() => EpubFile.clear());

    test('最小 EPUB：书籍信息 / 目录 / 内容解析', () async {
      final file = await buildMinimalEpub();
      final book = book0(file.path);

      // 1. 书籍信息
      await EpubFile.parseUpBookInfo(book);
      expect(book.name, '测试书');
      expect(book.author, contains('测试作者'));

      // 2. 章节列表（来自 NCX navMap）
      final chapters = await EpubFile.parseChapterList(book);
      expect(chapters.length, 2);
      final titles = chapters.map((c) => c.title).toList();
      expect(titles.any((t) => t.contains('第一章')), isTrue);
      expect(titles.any((t) => t.contains('第二章')), isTrue);

      // 3. 章节内容按资源文件提取
      final content = await EpubFile.parseContent(book, chapters.first);
      expect(content, isNotNull);
      expect(content, contains('第一章正文内容'));

      // 预取/回翻会重复取同一章，缓存后结果必须一致
      final again = await EpubFile.parseContent(book, chapters.first);
      expect(again, content);
    });

    test('EpubFile 惰性读取：不预解码整本书的图片与全部章节', () {
      final src = File('lib/models/local_book/epub_file.dart').readAsStringSync();
      expect(src.contains('EpubBook.fromBytes('), isTrue);
      expect(src.contains('EpubReader.readBook('), isFalse);
      expect(src.contains('book.readString('), isTrue);
      expect(src.contains('epubBook.readBytes('), isTrue);
      expect(src.contains('epubBook.cover'), isTrue);
      expect(src.contains('_htmlTextCache'), isTrue);
      expect(src.contains('_contentCache'), isTrue);
      expect(src.contains('_sliceHtmlHrefs('), isTrue);
    });

    test('EPUB3 导航锚点、图片与封面解析', () async {
      final dir = await Directory.systemTemp.createTemp('legado_epub3_');
      final path = '${dir.path}/book3.epub';
      final pngBytes = img.encodePng(
        img.Image(width: 2, height: 2)
          ..clear(img.ColorRgb8(0x33, 0x66, 0x99)),
      );

      final files = <String, List<int>>{
        'mimetype': utf8.encode('application/epub+zip'),
        'META-INF/container.xml': utf8.encode('''
<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles>
    <rootfile full-path="OPS/package.opf" media-type="application/oebps-package+xml"/>
  </rootfiles>
</container>'''),
        'OPS/package.opf': utf8.encode('''
<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="bookid">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:title>EPUB3 测试</dc:title>
    <dc:creator>作者三</dc:creator>
    <dc:identifier id="bookid">urn:uuid:test-epub3</dc:identifier>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="c1" href="chapter1.xhtml" media-type="application/xhtml+xml"/>
    <item id="c2" href="chapter2.xhtml" media-type="application/xhtml+xml"/>
    <item id="cover" href="images/封面.png" media-type="image/png" properties="cover-image"/>
    <item id="pic" href="images/插图.png" media-type="image/png"/>
  </manifest>
  <spine>
    <itemref idref="c1"/>
    <itemref idref="c2"/>
  </spine>
</package>'''),
        'OPS/nav.xhtml': utf8.encode('''
<?xml version="1.0" encoding="UTF-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
  <body><nav epub:type="toc"><ol>
    <li><a href="chapter1.xhtml#sec1">第一节</a></li>
    <li><a href="chapter1.xhtml#sec2">第二节</a></li>
    <li><a href="chapter2.xhtml">第二章</a></li>
  </ol></nav></body>
</html>'''),
        'OPS/chapter1.xhtml': utf8.encode('''
<html xmlns="http://www.w3.org/1999/xhtml">
  <body>
    <h1 id="sec1">第一节标题</h1><p>第一节正文</p>
    <h2 id="sec2">第二节标题</h2><p>第二节正文</p>
    <img src="images/插图.png" alt="插图"/>
  </body>
</html>'''),
        'OPS/chapter2.xhtml': utf8.encode(
          '<html xmlns="http://www.w3.org/1999/xhtml"><body><p>第二章正文</p></body></html>',
        ),
        'OPS/images/封面.png': pngBytes,
        'OPS/images/插图.png': pngBytes,
      };

      final archiveFile = Archive();
      files.forEach((name, bytes) {
        archiveFile.addFile(ArchiveFile(name, bytes.length, bytes));
      });
      final epubFile = File(path);
      await epubFile.writeAsBytes(ZipEncoder().encode(archiveFile));

      final book = book0(path)
        ..coverUrl = '${dir.path}/cover.jpg';
      await EpubFile.parseUpBookInfo(book);
      expect(book.name, 'EPUB3 测试');
      expect(book.author, '作者三');
      // unawaited(_upBookCover) 异步写封面
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(File(book.coverUrl!).existsSync(), isTrue);

      final chapters = await EpubFile.parseChapterList(book);
      expect(chapters.length, 3);
      expect(chapters[0].title, '第一节');
      expect(chapters[0].url, 'OPS/chapter1.xhtml');
      expect(chapters[0].startFragmentId, 'sec1');
      expect(chapters[1].startFragmentId, 'sec2');
      expect(chapters[2].url, 'OPS/chapter2.xhtml');

      // 按 fragment 截取正文
      final firstContent = await EpubFile.parseContent(book, chapters[0]);
      expect(firstContent, contains('第一节正文'));
      expect(firstContent, isNot(contains('第二节正文')));
      final secondContent = await EpubFile.parseContent(book, chapters[1]);
      expect(secondContent, contains('第二节正文'));
      expect(secondContent, isNot(contains('第一节正文')));
      expect(secondContent, contains('images/插图.png'));

      // 图片路径含中文，按正文解析出的 href 取字节
      final image = await EpubFile.parseImage(book, 'OPS/images/插图.png');
      expect(image, isNotNull);
      expect(image, equals(pngBytes));
    });
  });
}
