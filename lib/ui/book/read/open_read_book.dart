import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/book.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/book/audio/audio_play_activity.dart';
import 'package:legava_flutter/ui/book/manga/read_manga_activity.dart';
import 'package:legava_flutter/ui/book/read/read_book_activity.dart';

/// 打开文本阅读器（对应原项目 startActivity\<ReadBookActivity\>）
Future<void> openReadBook(
  BuildContext context, {
  required Book book,
  bool inBookshelf = true,
}) {
  if (book.isAudio) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AudioPlayActivity(bookUrl: book.bookUrl),
      ),
    );
  }

  if (!book.isLocal && book.isImage && AppConfig.instance.showMangaUi) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReadMangaActivity(bookUrl: book.bookUrl),
      ),
    );
  }

  return Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ReadBookActivity(
        book: book,
        inBookshelf: inBookshelf,
      ),
    ),
  );
}
