import 'package:flutter/material.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/book/audio/audio_play_activity.dart';
import 'package:legava/ui/book/manga/read_manga_activity.dart';
import 'package:legava/ui/book/read/read_book_activity.dart';
import 'package:legava/ui/video/video_player_activity.dart';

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

  // 视频书 → 视频播放页（对应上游 BookInfoActivity: book.isVideo -> VideoPlayerActivity）
  if (book.isVideo) {
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VideoPlayerActivity(
          bookUrl: book.bookUrl,
          inBookshelf: inBookshelf,
        ),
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
