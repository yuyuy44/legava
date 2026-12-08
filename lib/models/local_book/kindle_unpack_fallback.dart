/// kindle_unpack 失败兜底适配器。
///
/// 仅在 `lib/libs/mobi` 主解析器失败时启用：把 kindle_unpack 的 XHTML parts
/// 转成与 MobiFile 兼容的章节 URL / nextUrl / 图片 href，不替换主链路。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html_parser;
import 'package:kindle_unpack/kindle_unpack.dart';

import '../../constants/app_log.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';

class KindleUnpackFallbackBook {
  KindleUnpackFallbackBook._({
    required this.title,
    required this.authors,
    required this.description,
    required this.chapters,
    required this.contents,
    required this.images,
    required this.cover,
  });

  final String title;
  final List<String> authors;
  final String description;
  final List<BookChapter> chapters;
  final Map<String, String> contents;
  final Map<String, Uint8List> images;
  final Uint8List? cover;

  static final RegExp _resourceHref = RegExp(
    r'kindle:resource:/w+:id:(/w+):type:[/w/+.-]+',
    caseSensitive: false,
  );
  static final RegExp _recindexHref = RegExp(r'recindex:(\d+)');

  static Future<KindleUnpackFallbackBook?> tryLoad(Book book) async {
    try {
      final file = File(book.bookUrl);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final parsed = KindleBook.fromBytes(bytes);
      return _build(book, parsed);
    } catch (e) {
      AppLog().put('kindle_unpack 兜底解析失败: ${book.bookUrl}', error: e);
      return null;
    }
  }

  static KindleUnpackFallbackBook _build(Book book, KindleBook parsed) {
    final imagesByBlock = <int, Uint8List>{
      for (final image in parsed.images.all) image.blockIndex: image.data,
    };
    final chapters = <BookChapter>[];
    final contents = <String, String>{};

    for (var i = 0; i < parsed.parts.length; i++) {
      final raw = utf8.decode(parsed.parts[i].bytes, allowMalformed: true);
      final html = _rewriteImages(raw, imagesByBlock);
      final title = _titleOf(html, i);
      final chapter = BookChapter()
        ..bookUrl = book.bookUrl
        ..title = title
        ..url = 'kindle-unpack:${parsed.parts[i].fileNumber}';
      if (chapters.isNotEmpty) {
        chapters.last.putVariable('nextUrl', chapter.url);
      }
      chapters.add(chapter);
      contents[chapter.url] = html;
    }

    return KindleUnpackFallbackBook._(
      title: parsed.title,
      authors: parsed.exth?.authors ?? const [],
      description: parsed.exth?.description ?? '',
      chapters: chapters,
      contents: contents,
      images: imagesByBlock.map(
        (key, value) => MapEntry('kindle-unpack:$key', value),
      ),
      cover: parsed.images.cover?.data,
    );
  }

  static String _rewriteImages(String html, Map<int, Uint8List> imagesByBlock) {
    String rewrite(String href) {
      final resource = _resourceHref.firstMatch(href);
      if (resource != null) {
        final id = int.tryParse(resource.group(1)!, radix: 32);
        if (id != null && imagesByBlock.containsKey(id - 1)) {
          return 'kindle-unpack:${id - 1}';
        }
      }
      final recindex = _recindexHref.firstMatch(href);
      if (recindex != null) {
        final index = int.tryParse(recindex.group(1)!);
        if (index != null && imagesByBlock.containsKey(index - 1)) {
          return 'kindle-unpack:${index - 1}';
        }
      }
      return href;
    }

    return html.replaceAllMapped(
      RegExp('(src|href)=("[^"]+"|\'[^\']+\')', caseSensitive: false),
      (match) {
        final name = match.group(1)!;
        final quoted = match.group(2)!;
        final value = quoted.substring(1, quoted.length - 1);
        final rewritten = rewrite(value);
        return rewritten == value
            ? match.group(0)!
            : '$name=${quoted[0]}$rewritten${quoted[0]}';
      },
    );
  }

  static String _titleOf(String html, int index) {
    try {
      final document = html_parser.parse(html);
      final title = document.querySelector('title')?.text.trim();
      if (title != null && title.isNotEmpty) return title;
    } catch (_) {}
    return 'Part ${index + 1}';
  }

  String? content(BookChapter chapter) => contents[chapter.url];

  Uint8List? image(String href) {
    final direct = images[href];
    if (direct != null) return direct;
    final resource = _resourceHref.firstMatch(href);
    if (resource != null) {
      final id = int.tryParse(resource.group(1)!, radix: 32);
      if (id != null) return images['kindle-unpack:${id - 1}'];
    }
    final recindex = _recindexHref.firstMatch(href);
    if (recindex != null) {
      final index = int.tryParse(recindex.group(1)!);
      if (index != null) return images['kindle-unpack:${index - 1}'];
    }
    return null;
  }
}
