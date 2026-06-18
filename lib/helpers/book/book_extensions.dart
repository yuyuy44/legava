/// Book扩展方法 - 对应原项目的 help/book/BookExtensions.kt
library;

import '../../data/entities/book.dart';
import '../../constants/book_type.dart';
import '../../models/local_book/local_book.dart'; // LocalBookUtils
import '../../utils/string_extensions.dart'; // normalizeFileName

/// Book扩展方法
extension BookExtensions on Book {
  /// 检查是否为本地书籍（对应原项目 isLocal）
  bool get isLocal {
    if (type == 0) {
      return origin == BookType.localTag ||
          origin.startsWith(BookType.webDavTag);
    }
    return isType(BookType.local);
  }

  /// 检查是否为本地TXT文件（对应原项目 isLocalTxt）
  bool get isLocalTxt => isLocal && originName.toLowerCase().endsWith('.txt');

  /// 检查是否为在线TXT书籍（对应原项目 isOnLineTxt）
  ///
  /// 定义：不是本地书籍且类型为文本类型
  bool get isOnLineTxt => !isLocal && isType(BookType.text);

  /// 检查是否为EPUB文件（对应原项目 isEpub）
  bool get isEpub => isLocal && originName.toLowerCase().endsWith('.epub');

  /// 检查是否为UMD文件（对应原项目 isUmd）
  bool get isUmd => isLocal && originName.toLowerCase().endsWith('.umd');

  /// 检查是否为MOBI文件（对应原项目 isMobi）
  bool get isMobi => isLocal && originName.toLowerCase().endsWith('.mobi');

  /// 检查是否为PDF文件（对应原项目 isPdf）
  bool get isPdf => isLocal && originName.toLowerCase().endsWith('.pdf');

  /// 检查是否为图片类书籍（对应原项目 isImage）
  bool get isImage => isType(BookType.image);

  /// 检查是否为音频类书籍（对应原项目 isAudio）
  bool get isAudio => isType(BookType.audio);

  /// 检查是否为压缩包导入的书籍（对应原项目 isArchive）
  bool get isArchive => isType(BookType.archive);

  /// 获取压缩包名称（对应原项目 archiveName）
  ///
  /// origin 格式为 "loc_book::archive.rar" 或 "webDav::https://...../archive.rar"
  /// 提取最后的文件名部分
  String get archiveName {
    if (!isArchive) {
      throw Exception('Book is not deCompressed from archive');
    }
    // local_book::archive.rar -> archive.rar
    // webDav::https://...../archive.rar -> archive.rar
    final afterTag = origin.contains('::') ? origin.substring(origin.indexOf('::') + 2) : origin;
    return afterTag.split('/').last;
  }

  /// 获取远程 URL（对应原项目 getRemoteUrl）
  ///
  /// 如果 origin 以 "webDav::" 开头，返回其后的 URL 部分
  String? getRemoteUrl() {
    if (origin.startsWith(BookType.webDavTag)) {
      return origin.substring(BookType.webDavTag.length);
    }
    return null;
  }

  /// 检查是否为Web文件类书籍（对应原项目 isWebFile）
  bool get isWebFile => isType(BookType.webFile);

  /// 检查是否包含指定类型（对应原项目 isType）
  bool isType(int typeFlag) => (type & typeFlag) != 0;

  /// 搜索匹配（对应原项目 BookExtensions.kt contains）
  bool contains(String? word) {
    if (word == null || word.isEmpty) {
      return true;
    }
    return name.contains(word) ||
        author.contains(word) ||
        originName.contains(word) ||
        origin.contains(word) ||
        (kind?.contains(word) ?? false) ||
        (intro?.contains(word) ?? false);
  }

  /// 获取导出文件名（对应原项目 getExportFileName）
  String getExportFileName(String suffix, [int? epubIndex]) {
    // 对齐原项目：使用默认规则 "书名 作者：真实作者.后缀"
    // 如果有 epubIndex，则添加序号 "书名 作者：真实作者 [序号].后缀"
    final realAuthor = getRealAuthor();
    final normalizedSuffix = (suffix as String?).normalizeFileName();

    if (epubIndex != null && epubIndex > 0) {
      return '$name 作者：$realAuthor [$epubIndex].$normalizedSuffix';
    }

    return '$name 作者：$realAuthor.$normalizedSuffix';
  }

  /// 检查本地是否修改（对应原项目 isLocalModified）
  Future<bool> isLocalModified() async {
    // 对齐原项目：isLocal && LocalBook.getLastModified(this).getOrDefault(0L) > latestChapterTime
    if (!isLocal) {
      return false;
    }

    final lastModified = await LocalBookUtils.getLastModified(this);
    if (lastModified == null) {
      return false;
    }

    // latestChapterTime 是最新章节时间（毫秒时间戳）
    return lastModified > latestChapterTime;
  }

  /// 更新书籍信息（对应原项目 updateTo）
  Future<Book> updateTo(Book newBook) async {
    // 对齐原项目：保留阅读进度、分组、排序、自定义信息等
    newBook.durChapterIndex = durChapterIndex;
    newBook.durChapterTitle = durChapterTitle;
    newBook.durChapterPos = durChapterPos;
    newBook.durChapterTime = durChapterTime;
    newBook.group = group;
    newBook.order = order;
    newBook.customCoverUrl = customCoverUrl;
    newBook.customIntro = customIntro;
    newBook.customTag = customTag;
    newBook.canUpdate = canUpdate;
    newBook.readConfig = readConfig;

    // 合并变量映射
    final variableMapCopy = Map<String, String>.from(variableMap);
    // 过滤掉 newBook 中已存在的变量
    final keysToRemove = <String>[];
    for (final key in variableMapCopy.keys) {
      if (await newBook.hasVariable(key)) {
        keysToRemove.add(key);
      }
    }
    variableMapCopy.removeWhere((key, value) => keysToRemove.contains(key));
    newBook.variableMap.addAll(variableMapCopy);

    return newBook;
  }

  /// 获取真实作者（对应原项目 getRealAuthor）
  String getRealAuthor() {
    // 对齐原项目 AppPattern.authorRegex: "^\s*作\s*者[:：\s]+|\s+著"
    // 移除"作者："、"作者 "等前缀
    final authorRegex = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');
    return author.replaceAll(authorRegex, '');
  }

  /// 获取显示封面（对应原项目 getDisplayCover）
  String? getDisplayCover() {
    // 如果有自定义封面，优先使用；否则使用默认封面
    return customCoverUrl?.isNotEmpty == true ? customCoverUrl : coverUrl;
  }

  /// 获取显示简介（对应原项目 getDisplayIntro）
  String? getDisplayIntro() {
    // 如果有自定义简介，优先使用；否则使用默认简介
    return customIntro?.isNotEmpty == true ? customIntro : intro;
  }
}
