/// UMD 格式解析主入口
library;

import 'dart:typed_data';
import 'umd_reader.dart';
import 'domain/umd_book.dart';

/// UMD 格式解析主入口
///
/// 提供简洁的 API 来解析 UMD 格式的电子书文件
class UmdParse {
  /// 解析 UMD 文件
  ///
  /// [filePath] UMD 文件路径
  /// 返回解析后的 UmdBook 对象，如果解析失败返回 null
  static UmdBook? parse(String filePath) {
    return UmdReader.read(filePath);
  }

  /// 获取书籍标题
  static String? getTitle(UmdBook? book) {
    return book?.header.title;
  }

  /// 获取书籍作者
  static String? getAuthor(UmdBook? book) {
    return book?.header.author;
  }

  /// 获取书籍类型
  static String? getBookType(UmdBook? book) {
    return book?.header.bookType;
  }

  /// 获取封面数据
  static Uint8List? getCoverData(UmdBook? book) {
    return book?.cover.coverData;
  }

  /// 获取章节数量
  static int getChapterCount(UmdBook? book) {
    return book?.chapters.titles.length ?? 0;
  }

  /// 获取章节标题列表
  static List<String> getChapterTitles(UmdBook? book) {
    if (book == null) return [];

    final titles = <String>[];
    for (int i = 0; i < book.chapters.titles.length; i++) {
      titles.add(book.chapters.getTitle(i));
    }
    return titles;
  }

  /// 获取章节内容
  static String? getChapterContent(UmdBook? book, int index) {
    if (book == null) return null;
    return book.chapters.getContentString(index);
  }
}
