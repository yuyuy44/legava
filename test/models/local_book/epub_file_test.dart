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
      expect(src.contains('EpubReader.openBook('), isTrue);
      expect(src.contains('EpubReader.readBook('), isFalse);
      expect(src.contains('readContentAsText'), isTrue);
      expect(src.contains('readContentAsBytes()'), isTrue);
      expect(src.contains('epubBook.readCover()'), isTrue);
      expect(src.contains('_htmlTextCache'), isTrue);
      expect(src.contains('_contentCache'), isTrue);
      expect(src.contains('_sliceHtmlEntries('), isTrue);
    });
  });
}
