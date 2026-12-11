/// UMD文件解析器 - 对应原 Android 项目的 model/localBook/UmdFile.kt
///
/// UMD (Universal Mobile Device) 是一种专有的电子书格式
/// 使用 libs/umd 模块进行解析
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../local_book/base_local_book_parse.dart';
import '../../utils/app_i18n.dart'; // AppI18n
import '../../utils/file_utils.dart';
import '../../utils/md5_utils.dart';
import '../../libs/umd/umd_parse.dart';
import '../../libs/umd/domain/umd_book.dart';

/// UMD文件解析器
class UmdFile implements BaseLocalBookParse {
  Book _book;

  /// 当前缓存对应的文件指纹：修改时间 + 长度
  String? _loadedFingerprint;

  /// 单例缓存（对应原项目 Line 15-25）
  static UmdFile? _instance;
  static String? _instanceBookUrl;

  UmdFile(this._book);

  /// 获取或创建 UmdFile 实例（对应原项目 getUFile）
  static UmdFile _getUFile(Book book) {
    if (_instance == null || _instanceBookUrl != book.bookUrl) {
      _instance = UmdFile(book);
      _instanceBookUrl = book.bookUrl;
      return _instance!;
    }
    // 更新书籍引用
    _instance!._updateBook(book);
    return _instance!;
  }

  /// 更新书籍引用（内部方法）
  void _updateBook(Book book) {
    _book = book;
  }

  /// UMD 书籍对象（懒加载）
  UmdBook? _umdBook;

  static String? _fingerprint(String path) {
    try {
      final stat = File(path).statSync();
      return '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    } catch (_) {
      return null;
    }
  }

  /// 读取 UMD 文件（使用 libs/umd 模块）
  UmdBook? _readUmd() {
    return UmdParse.parse(_book.bookUrl);
  }

  /// 获取 UMD 书籍数据（懒加载）
  UmdBook? get _umdBookData {
    final fingerprint = _fingerprint(_book.bookUrl);
    if (_loadedFingerprint != null &&
        fingerprint != null &&
        fingerprint != _loadedFingerprint) {
      _umdBook = null;
    }
    if (_umdBook != null) return _umdBook;
    _loadedFingerprint = fingerprint;
    _umdBook = _readUmd();
    return _umdBook;
  }

  @override
  Future<void> upBookInfo(Book book) async {
    try {
      final umdData = _getUFile(book)._umdBookData;

      if (umdData == null) {
        // 重置单例
        _instance = null;
        _instanceBookUrl = null;
        book.intro = AppI18n.t('book_import_error'); // 对应原项目 Line 90
        return;
      }

      // 更新封面
      await _upBookCover(umdData);

      // 更新书籍信息（对应原项目 Line 93-97）
      book.name = umdData.header.title ?? '';
      book.author = umdData.header.author ?? '';
      book.kind = umdData.header.bookType ?? '';
    } catch (e) {
      book.intro = AppI18n.t('book_import_error');
    }
  }

  /// 更新封面（对应原项目 Line 71-85）
  Future<void> _upBookCover(UmdBook umdData, {bool fastCheck = false}) async {
    try {
      if (_book.coverUrl == null || _book.coverUrl!.isEmpty) {
        _book.coverUrl = await _getCoverPath(_book);
      }

      final coverPath = _book.coverUrl;
      if (coverPath == null) return;

      if (fastCheck && File(coverPath).existsSync()) {
        return;
      }

      // 写入封面数据
      final coverData = umdData.cover.coverData;
      if (coverData != null && coverData.isNotEmpty) {
        await FileUtils.writeBytesAsync(coverPath, coverData);
      }
    } catch (e) {
      // 更新 UMD 封面失败
    }
  }

  /// 获取封面路径（对应原项目 LocalBook.getCoverPath Line 205-215）
  Future<String> _getCoverPath(Book book) async {
    // 1. 获取外部存储目录（对应原项目 appCtx.externalFiles）
    final externalDir = await getExternalStorageDirectory();
    if (externalDir == null) {
      // 降级方案：使用应用文档目录
      final docDir = await getApplicationDocumentsDirectory();
      return FileUtils.getPath(docDir.path, [
        'covers',
        '${MD5Utils.md5Encode16(book.bookUrl)}.jpg',
      ]);
    }

    // 2. 构建封面路径（对应原项目 FileUtils.getPath）
    return FileUtils.getPath(externalDir.path, [
      'covers',
      '${MD5Utils.md5Encode16(book.bookUrl)}.jpg',
    ]);
  }

  @override
  Future<List<BookChapter>> getChapterList(Book book) async {
    final umdFile = _getUFile(book);
    return umdFile._getChapterList();
  }

  /// 获取章节列表（对应原项目 Line 104-117）
  List<BookChapter> _getChapterList() {
    final chapterList = <BookChapter>[];
    final umdData = _umdBookData;

    if (umdData == null) {
      return chapterList;
    }

    // 遍历所有章节标题（对应原项目 Line 106-115）
    for (int index = 0; index < umdData.chapters.titles.length; index++) {
      final title = umdData.chapters.getTitle(index);
      final chapter = BookChapter();
      chapter.title = title;
      chapter.index = index;
      chapter.bookUrl = _book.bookUrl;
      chapter.url = index.toString();
      chapterList.add(chapter);
    }

    return chapterList;
  }

  /// 获取章节内容（对应原项目 Line 100-102）
  String? _getContent(BookChapter chapter) {
    final umdData = _umdBookData;

    if (umdData == null) {
      return null;
    }

    // 获取章节内容字符串
    return umdData.chapters.getContentString(chapter.index);
  }

  // ==================== UMD 工具方法 ====================

  @override
  Future<String?> getContent(Book book, BookChapter chapter) async {
    final umdFile = _getUFile(book);
    return umdFile._getContent(chapter);
  }

  @override
  Future<Uint8List?> getImage(Book book, String href) async {
    // UMD 格式不支持内嵌图片（对应原项目 Line 119-121）
    return null;
  }
}
