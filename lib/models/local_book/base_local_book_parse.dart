/// 本地书籍解析基类 - 对应原 Android 项目的 model/localBook/BaseLocalBookParse.kt
///
/// 定义本地书籍解析器的统一接口
library;

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';

/// 本地书籍解析器接口
abstract class BaseLocalBookParse {
  /// 更新书籍信息
  Future<void> upBookInfo(Book book);

  /// 获取章节列表
  Future<List<BookChapter>> getChapterList(Book book);

  /// 获取章节内容
  Future<String?> getContent(Book book, BookChapter chapter);

  /// 获取图片（用于EPUB等包含图片的格式）
  Future<List<int>?> getImage(Book book, String href);
}
