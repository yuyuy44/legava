import 'package:legado_flutter/data/entities/book_chapter.dart';
import 'base_manga_page.dart';

/// 漫画章节 - 对应原 Android 项目的 MangaChapter
class MangaChapter {
  final BookChapter chapter;
  final List<BaseMangaPage> pages;
  final int imageCount;

  const MangaChapter({
    required this.chapter,
    required this.pages,
    required this.imageCount,
  });
}
