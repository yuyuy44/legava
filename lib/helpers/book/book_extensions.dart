/// Book扩展方法 - 对应原项目的 help/book/BookExtensions.kt
library;

import 'dart:io';
import 'dart:convert'; // jsonEncode

import 'package:legava_flutter/data/app_database.dart';
import 'package:legava_flutter/data/entities/book_source.dart';

import '../../data/entities/book.dart';
import '../../constants/book_type.dart';
import '../../constants/book_source_type.dart';
import '../../exceptions/no_stack_trace_exception.dart';
import '../../models/local_book/local_book.dart'; // LocalBookUtils
import '../../utils/string_extensions.dart'; // normalizeFileName, isUri
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import '../config/app_config.dart'; // AppConfig
import '../../constants/app_log.dart'; // AppLog
import 'content_processor.dart'; // ContentProcessor

/// 本地书籍 URI 缓存（对应原项目 localUriCache）
///
/// 使用 Map 缓存已解析的本地书籍 URI，避免重复解析
final Map<String, Uri> _localUriCache = {};

/// 在目录中递归查找指定名称的文件（对应原项目 FileDoc.find）
///
/// [dirPath] 目录路径
/// [fileName] 要查找的文件名
/// [maxDepth] 最大递归深度（对应原项目参数 5）
///
/// 返回找到的文件 URI，未找到返回 null
///
/// **注意**: 此实现使用 `dart:io` 处理普通文件路径。
/// Android SAF (content:// URI) 的支持需要平台特定代码。
Future<Uri?> _findFileInDirectory(
  String dirPath,
  String fileName, {
  int maxDepth = 5,
}) async {
  try {
    final dir = Directory(dirPath);
    if (!await dir.exists()) return null;

    return await _findFileRecursive(dir, fileName, 0, maxDepth);
  } catch (e) {
    return null;
  }
}

/// 递归查找文件的辅助方法
Future<Uri?> _findFileRecursive(
  Directory dir,
  String fileName,
  int currentDepth,
  int maxDepth,
) async {
  try {
    await for (final entity in dir.list()) {
      if (entity is File) {
        if (entity.uri.pathSegments.last == fileName) {
          return entity.uri;
        }
      } else if (entity is Directory && currentDepth < maxDepth) {
        final result = await _findFileRecursive(
          entity,
          fileName,
          currentDepth + 1,
          maxDepth,
        );
        if (result != null) return result;
      }
    }
  } catch (e) {
    // 忽略权限错误等
  }
  return null;
}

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
  ///
  /// 支持 .mobi、.azw3、.azw 扩展名
  bool get isMobi => isLocal &&
      (originName.toLowerCase().endsWith('.mobi') ||
          originName.toLowerCase().endsWith('.azw3') ||
          originName.toLowerCase().endsWith('.azw'));

  /// 检查是否为PDF文件（对应原项目 isPdf）
  bool get isPdf => isLocal && originName.toLowerCase().endsWith('.pdf');

  /// 检查是否为图片类书籍（对应原项目 isImage）
  bool get isImage => isType(BookType.image);

  /// 检查是否为音频类书籍（对应原项目 isAudio）
  bool get isAudio => isType(BookType.audio);

  /// 检查是否为压缩包导入的书籍（对应原项目 isArchive）
  bool get isArchive => isType(BookType.archive);

  /// 检查是否不在书架上（对应原项目 isNotShelf）
  ///
  /// 未正式加入到书架的临时阅读书籍
  bool get isNotShelf => isType(BookType.notShelf);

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

  /// 设置书籍类型（清除所有类型后添加新类型，对应原项目 setType）
  ///
  /// [types] 类型列表，使用位运算
  void setType(List<int> types) {
    type = 0;
    addType(types);
  }

  /// 添加书籍类型（使用位运算 OR，对应原项目 addType）
  ///
  /// [types] 类型列表，叠加到现有类型上
  void addType(List<int> types) {
    for (final t in types) {
      type = type | t;
    }
  }

  /// 移除书籍类型（使用位运算 AND NOT，对应原项目 removeType）
  ///
  /// [types] 类型列表，从现有类型中移除
  void removeType(List<int> types) {
    for (final t in types) {
      type = type & (~t);
    }
  }

  /// 移除所有书籍类型（对应原项目 removeAllBookType）
  void removeAllBookType() {
    removeType([BookType.allBookType]);
  }

  /// 清除所有类型（对应原项目 clearType）
  void clearType() {
    type = 0;
  }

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
  ///
  /// 当 [epubIndex] 不为空时，使用 [AppConfig.episodeExportFileName] 脚本生成分割文件名；
  /// 否则使用 [AppConfig.bookExportFileName] 脚本生成完整导出文件名。
  ///
  /// 脚本中可使用变量: name, author, epubIndex
  String getExportFileName(String suffix, [int? epubIndex, String? jsStr]) {
    final realAuthor = getRealAuthor();
    final normalizedSuffix = (suffix as String?).normalizeFileName();

    if (epubIndex != null) {
      // 分割导出文件名（对应原项目 getExportFileName(suffix, epubIndex, jsStr)）
      final script = jsStr ?? AppConfig.instance.episodeExportFileName;
      final defaultName = '$name 作者：$realAuthor [$epubIndex].$normalizedSuffix';
      if (script == null || script.isEmpty) {
        return defaultName;
      }
      try {
        final manager = JsEngineManager.createSync();
        final runtime = manager.createEngine('export-filename');
        final jsCode = '''
var name = "${_escapeJsString(name)}";
var author = "${_escapeJsString(realAuthor)}";
var epubIndex = $epubIndex;
$script
''';
        final result = runtime.evaluate(jsCode);
        return '${result.stringResult}.$normalizedSuffix'.normalizeFileName();
      } catch (e) {
        AppLog().put('导出书名规则错误,使用默认规则\n$e');
        return defaultName;
      }
    }

    // 完整导出文件名（对应原项目 getExportFileName(suffix)）
    final script = AppConfig.instance.bookExportFileName;
    final defaultName = '$name 作者：$realAuthor.$normalizedSuffix';
    if (script == null || script.isEmpty) {
      return defaultName;
    }
    try {
      final manager = JsEngineManager.createSync();
      final runtime = manager.createEngine('export-filename');
      final jsCode = '''
var epubIndex = "";
var name = "${_escapeJsString(name)}";
var author = "${_escapeJsString(realAuthor)}";
$script
''';
      final result = runtime.evaluate(jsCode);
      return '${result.stringResult}.$normalizedSuffix';
    } catch (e) {
      AppLog().put('导出书名规则错误,使用默认规则\n$e');
      return defaultName;
    }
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

    // 对应原项目: newBook.variable = GSON.toJson(newBook.variableMap)
    // 将 variableMap 序列化回 variable 字段，确保持久化时数据一致
    newBook.variable = jsonEncode(newBook.variableMap);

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

  // ==================== 以下为补全的缺失方法（对应原项目 BookExtensions.kt）===================

  /// 检查是否为更新错误类型（对应原项目 isUpError）
  bool get isUpError => isType(BookType.updateError);

  /// 类型升级（对应原项目 upType）
  ///
  /// 将旧版本类型（type < 8）转换为新版本类型
  void upType() {
    if (type < 8) {
      type = switch (type) {
        BookSourceType.image => BookType.image,
        BookSourceType.audio => BookType.audio,
        BookSourceType.file => BookType.webFile,
        _ => BookType.text,
      };
      if (origin == BookType.localTag || origin.startsWith(BookType.webDavTag)) {
        type = type | BookType.local;
      }
    }
  }

  /// 同步书籍信息（对应原项目 sync）
  ///
  /// 从数据库获取最新书籍信息，同步阅读进度等字段
  /// [oldBook] 旧书籍对象（使用其 bookUrl 从数据库查询）
  Future<void> sync(Book oldBook) async {
    final curBook = await appDb.bookDao.getBook(oldBook.bookUrl);
    if (curBook == null) return;

    durChapterTime = curBook.durChapterTime;
    durChapterPos = curBook.durChapterPos;
    if (durChapterIndex != curBook.durChapterIndex) {
      durChapterIndex = curBook.durChapterIndex;
      final replaceRules = (await ContentProcessor.getAsync(this)).getTitleReplaceRules();
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        bookUrl,
        durChapterIndex,
      );
      if (chapter != null) {
        durChapterTitle = chapter.getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: getUseReplaceRule(),
        );
      }
    }
    canUpdate = curBook.canUpdate;
    readConfig = curBook.readConfig;
  }

  /// 更新书籍到数据库（对应原项目 update）
  Future<void> update() async {
    await appDb.bookDao.updateBook(book: this);
  }

  /// 获取书源（对应原项目 getBookSource）
  Future<BookSource?> getBookSource() async {
    return await appDb.bookSourceDao.getBookSource(origin);
  }

  /// 同名同作者判断（对应原项目 isSameNameAuthor）
  ///
  /// 检查另一个对象是否为 BaseBook 且名称和作者相同
  bool isSameNameAuthor(Object? other) {
    if (other is Book) {
      return name == other.name && author == other.author;
    }
    return false;
  }

  /// 主字符串（对应原项目 primaryStr）
  ///
  /// 返回 origin + bookUrl，用于唯一标识
  String primaryStr() {
    return origin + bookUrl;
  }

  /// 获取本地 URI（对应原项目 getLocalUri）
  ///
  /// 获取本地书籍的文件 URI，支持缓存
  /// 如果 URI 无效，尝试在书籍保存目录中查找文件
  Future<Uri> getLocalUri() async {
    if (!isLocal) {
      throw const NoStackTraceException('不是本地书籍');
    }

    // 检查缓存
    var uri = _localUriCache[bookUrl];
    if (uri != null) {
      return uri;
    }

    // 解析 bookUrl 为 URI
    if (bookUrl.isUri()) {
      uri = Uri.parse(bookUrl);
    } else {
      uri = Uri.file(bookUrl);
    }

    // 检测 uri 是否有效（对应原项目 uri.inputStream）
    try {
      final file = File.fromUri(uri);
      if (await file.exists()) {
        _localUriCache[bookUrl] = uri;
        return uri;
      }
    } catch (e) {
      // URI 无法转换为文件，继续尝试查找
    }

    // 不同的设备书籍保存路径可能不一样，尝试寻找当前保存路径下的文件
    final defaultBookDir = AppConfig.instance.defaultBookTreeUri;
    final importBookDir = AppConfig.instance.importBookPath;

    // 查找书籍保存目录（对应原项目 Line 133-148）
    if (defaultBookDir != null && defaultBookDir.isNotEmpty) {
      final dir = Directory(defaultBookDir);
      if (!await dir.exists()) {
        // 对应原项目: appCtx.toastOnUi("书籍保存目录失效，请重新设置！")
        AppLog().put('书籍保存目录失效，请重新设置！');
      } else {
        // 对应原项目: treeFileDoc.find(originName, 5, 100)
        final fileUri = await _findFileInDirectory(
          defaultBookDir,
          originName,
          maxDepth: 5,
        );
        if (fileUri != null) {
          _localUriCache[bookUrl] = fileUri;
          // 更新 bookUrl 重启不用再找一遍（对应原项目 Line 143-144）
          bookUrl = fileUri.toString();
          await appDb.bookDao.updateBook(book: this);
          return fileUri;
        }
      }
    }

    // 查找添加本地选择的目录（对应原项目 Line 151-165）
    if (importBookDir != null &&
        importBookDir.isNotEmpty &&
        defaultBookDir != importBookDir) {
      // 对应原项目: treeFileDoc.find(originName, 5, 100)
      final fileUri = await _findFileInDirectory(
        importBookDir,
        originName,
        maxDepth: 5,
      );
      if (fileUri != null) {
        _localUriCache[bookUrl] = fileUri;
        // 更新 bookUrl 重启不用再找一遍（对应原项目 Line 161-162）
        bookUrl = fileUri.toString();
        await appDb.bookDao.updateBook(book: this);
        return fileUri;
      }
    }

    _localUriCache[bookUrl] = uri;
    return uri;
  }

  /// 获取压缩包 URI（对应原项目 getArchiveUri）
  ///
  /// 对于从压缩包解压的书籍，获取压缩包文件的 URI
  Future<Uri?> getArchiveUri() async {
    final defaultBookDir = AppConfig.instance.defaultBookTreeUri;
    if (isArchive && defaultBookDir != null && defaultBookDir.isNotEmpty) {
      // 对应原项目: FileDoc.fromUri(defaultBookDir.toUri(), true).find(archiveName)?.uri
      final fileUri = await _findFileInDirectory(
        defaultBookDir,
        archiveName,
        maxDepth: 5,
      );
      return fileUri;
    }
    return null;
  }

  /// 缓存本地 URI（对应原项目 cacheLocalUri）
  void cacheLocalUri(Uri uri) {
    _localUriCache[bookUrl] = uri;
  }

  /// 移除本地 URI 缓存（对应原项目 removeLocalUriCache）
  void removeLocalUriCache() {
    _localUriCache.remove(bookUrl);
  }

  /// 释放HTML缓存数据（对应原项目 releaseHtmlData）
  ///
  /// 清空详情页和目录页的HTML缓存，释放内存
  void releaseHtmlData() {
    infoHtml = null;
    tocHtml = null;
  }

  /// 根据当前日期计算章节总数（对应原项目 simulatedTotalChapterNum）
  ///
  /// 如果启用阅读模拟，则根据日期计算已解锁章节数；
  /// 否则返回 totalChapterNum
  int simulatedTotalChapterNum() {
    if (readSimulating()) {
      final currentDate = DateTime.now();
      final startDateStr = config.startDate;
      if (startDateStr != null) {
        final startDate = DateTime.parse(startDateStr);
        final daysPassed = currentDate.difference(startDate).inDays + 1;
        // 计算当前应该解锁到哪一章
        final startChapter = config.startChapter ?? 0;
        final chaptersToUnlock =
            startChapter + (daysPassed * config.dailyChapters);
        final result = chaptersToUnlock < 0 ? 0 : chaptersToUnlock;
        return result < totalChapterNum ? result : totalChapterNum;
      }
    }
    return totalChapterNum;
  }

  /// 是否阅读模拟（对应原项目 readSimulating）
  ///
  /// 返回 config.readSimulating
  bool readSimulating() => config.readSimulating;
}

/// 尝试解析导出文件名 JS 脚本（对应原项目 tryParesExportFileName）
///
/// 验证 [jsStr] 是否为可执行的 JS 脚本，使用测试变量进行评估。
/// 脚本中可使用变量: name, author, epubIndex
///
/// @param jsStr 待验证的 JS 脚本字符串
/// @return 脚本是否可正常执行
bool tryParesExportFileName(String jsStr) {
  try {
    final manager = JsEngineManager.createSync();
    final runtime = manager.createEngine('export-filename-verify');
    final jsCode = '''
var name = "name";
var author = "author";
var epubIndex = "epubIndex";
$jsStr
''';
    runtime.evaluate(jsCode);
    return true;
  } catch (e) {
    return false;
  }
}

/// 转义 JS 字符串中的特殊字符（用于安全注入 JS 代码）
String _escapeJsString(String text) {
  return text
      .replaceAll('\\', '\\\\')
      .replaceAll('"', '\\"')
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '\\r')
      .replaceAll('\t', '\\t');
}
