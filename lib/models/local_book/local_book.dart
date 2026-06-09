/// 本地书籍服务 - 对应原 Android 项目的 model/localBook/LocalBook.kt
///
/// 负责本地书籍的导入、解析、章节识别等功能
library;

import 'dart:io';
import 'dart:convert'; // jsonEncode, jsonDecode
import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // 路径提供者
import 'package:archive/archive_io.dart'; // 压缩/解压库
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart'; // BookChapter
import '../../constants/constants.dart';
// Book扩展方法
import '../../helpers/book/book_help.dart'; // BookHelp
import '../../helpers/book/content_processor.dart'; // ContentProcessor
import '../../helpers/config/app_config.dart'; // AppConfig
import '../../utils/js_engine/js_engine_manager.dart'; // JsEngineManager
import 'text_file.dart'; // TextFile解析器
import 'epub_file.dart'; // EpubFile解析器
import 'pdf_file.dart'; // PdfFile解析器
import 'mobi_file.dart'; // MobiFile解析器
import 'umd_file.dart'; // UmdFile解析器
// BaseLocalBookParse接口

/// LocalBook 工具类（静态方法）
class LocalBookUtils {
  /// 获取本地书籍文件的最后修改时间（对应原项目 getLastModified）
  ///
  /// 返回文件最后修改时间的毫秒时间戳
  static Future<int?> getLastModified(Book book) async {
    if (!book.isLocal) {
      return null;
    }

    try {
      final file = File(book.bookUrl);
      if (await file.exists()) {
        final stat = await file.stat();
        return stat.modified.millisecondsSinceEpoch;
      }
      return null;
    } catch (e) {
      print('获取文件修改时间失败: $e');
      return null;
    }
  }

  /// 检查文件是否已在书架上（对应原项目 isOnBookShelf Line 459-463）
  ///
  /// [fileName] 文件名
  /// 返回 true 如果该文件名的书籍已在书架上
  static Future<bool> isOnBookShelf(String fileName) async {
    try {
      return await appDb.bookDao.hasFile(fileName);
    } catch (e) {
      print('检查书籍是否在书架上失败: $e');
      return false;
    }
  }

  /// 获取章节列表（对应原项目 LocalBook.getChapterList Line 119-160）
  ///
  /// 根据书籍格式调用相应的解析器，并进行后处理：
  /// 1. 章节列表去重（基于 url+title）
  /// 2. 空标题填充为"无标题章节"
  /// 3. 设置章节 index
  /// 4. 应用替换规则
  /// 5. 设置 durChapterTitle 和 latestChapterTitle
  /// [book] 书籍实体
  /// 返回：章节列表
  static Future<List<BookChapter>> getChapterList(Book book) async {
    try {
      // 根据文件扩展名选择解析器（对应原项目 Line 120-139）
      final extension = book.bookUrl.split('.').last.toLowerCase();

      List<BookChapter> chapters;

      switch (extension) {
        case 'epub':
          chapters = await EpubFile.parseChapterList(book);
          break;
        case 'pdf':
          chapters = await PdfFile.parseChapterList(book);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          chapters = await mobiFile.getChapterList(book);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          chapters = await umdFile.getChapterList(book);
          break;
        default:
          // 默认为 TXT 格式
          chapters = await TextFile.parseChapterList(book);
          break;
      }

      // 后处理（对应原项目 Line 141-159）

      // 1. 章节列表去重（对应原项目 ArrayList(LinkedHashSet(chapters))）
      // 基于 url+title 去重，保持顺序
      final seen = <String>{};
      chapters = chapters.where((ch) {
        final key = '${ch.url}_${ch.title}';
        if (seen.contains(key)) return false;
        seen.add(key);
        return true;
      }).toList();

      // 2. 空标题填充 + 3. 设置章节 index（对应原项目 Line 145-149）
      for (int i = 0; i < chapters.length; i++) {
        chapters[i].index = i;
        if (chapters[i].title.isEmpty) {
          chapters[i].title = '无标题章节';
        }
      }

      // 4. 应用替换规则（对应原项目 Line 151-156）
      final replaceRules = ContentProcessor.get(book).getTitleReplaceRules();

      // 5. 设置 durChapterTitle 和 latestChapterTitle（对应原项目 Line 152-158）
      final durChapterIndex = book.durChapterIndex;
      final useReplace = book.getUseReplaceRule();
      if (durChapterIndex < chapters.length) {
        book.durChapterTitle = chapters[durChapterIndex].getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      } else if (chapters.isNotEmpty) {
        book.durChapterTitle = chapters.last.getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      }

      final totalChapterNum = book.simulatedTotalChapterNum();
      final latestIndex =
          totalChapterNum > 0 && totalChapterNum <= chapters.length
              ? totalChapterNum - 1
              : chapters.length - 1;
      if (latestIndex >= 0 && latestIndex < chapters.length) {
        book.latestChapterTitle = chapters[latestIndex].getDisplayTitle(
          replaceRules: replaceRules,
          useReplace: useReplace,
        );
      }

      book.totalChapterNum = chapters.length;
      book.latestChapterTime = DateTime.now().millisecondsSinceEpoch;

      return chapters;
    } catch (e) {
      print('LocalBookUtils.getChapterList - 获取章节列表失败: $e');
      rethrow;
    }
  }

  /// 获取章节内容（对应原项目 LocalBook.getContent Line 145-179）
  ///
  /// 根据书籍格式调用相应的解析器获取章节内容
  /// [book] 书籍实体
  /// [chapter] 章节实体
  /// 返回：章节内容字符串，如果不存在则返回 null
  static Future<String?> getContent(Book book, BookChapter chapter) async {
    try {
      // 根据文件扩展名选择解析器（对应原项目 Line 146-176）
      final extension = book.bookUrl.split('.').last.toLowerCase();

      String? content;

      switch (extension) {
        case 'epub':
          content = await EpubFile.parseContent(book, chapter);
          break;
        case 'pdf':
          content = await PdfFile.parseContent(book, chapter);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          content = await mobiFile.getContent(book, chapter);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          content = await umdFile.getContent(book, chapter);
          break;
        default:
          // 默认为 TXT 格式
          content = await TextFile.parseContent(book, chapter);
          break;
      }

      return content;
    } catch (e) {
      print('LocalBookUtils.getContent - 获取章节内容失败: $e');
      return null;
    }
  }

  /// 保存书籍文件（对应原项目 Line 293: LocalBook.saveBookFile）
  ///
  /// **参数**：
  /// - `fileStream`: 文件流
  /// - `fileName`: 文件名
  ///
  /// **返回**：文件路径（字符串）
  ///
  /// **异常**：IO 错误、权限错误等
  static Future<String> saveBookFile(
    Stream<List<int>> fileStream,
    String fileName,
  ) async {
    try {
      // 1. 获取应用文档目录（对应原项目使用 getExternalFilesDir 或内部存储）
      final appDir = await getApplicationDocumentsDirectory();

      // 2. 创建书籍文件夹（对应原项目 books 目录）
      final bookDir = Directory('${appDir.path}/books');
      if (!await bookDir.exists()) {
        await bookDir.create(recursive: true);
      }

      // 3. 生成唯一的文件名（避免冲突，对应原项目 Line 295-301）
      String safeFileName = fileName;
      final filePath = '${bookDir.path}/$safeFileName';
      var counter = 1;

      while (await File(filePath).exists()) {
        // 如果文件已存在，添加序号
        final extension = path.extension(fileName);
        final nameWithoutExt = path.basenameWithoutExtension(fileName);
        safeFileName = '${nameWithoutExt}_($counter)$extension';
        counter++;
      }

      final finalFilePath = '${bookDir.path}/$safeFileName';

      // 4. 写入文件流（对应原项目 FileOutputStream.write）
      final file = File(finalFilePath);
      final sink = file.openWrite();
      await sink.addStream(fileStream);
      await sink.close();

      print('书籍文件已保存: $finalFilePath');
      return finalFilePath;
    } catch (e) {
      print('LocalBookUtils.saveBookFile - 保存文件失败: $e');
      rethrow;
    }
  }

  /// 导入书籍文件（对应原项目 Line 231-260: LocalBook.importFile）
  ///
  /// **参数**：
  /// - `filePath`: 文件路径
  ///
  /// **返回**：导入的 Book 实体
  ///
  /// **异常**：解析错误、格式不支持等
  static Future<Book> importFile(String filePath) async {
    try {
      // 1. 获取文件信息（对应原项目 Line 234-238）
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('文件不存在: $filePath');
      }

      final stat = await file.stat();
      if (stat.size == 0) {
        throw Exception('文件为空');
      }

      final fileName = path.basename(filePath);
      final updateTime = stat.modified.millisecondsSinceEpoch;

      // 2. 检查书籍是否已存在（对应原项目 Line 239）
      var book = await appDb.bookDao.getBook(filePath);

      if (book == null) {
        // 3. 新书籍：分析书名和作者（对应原项目 Line 241-250）
        final nameAuthor = await _analyzeNameAuthor(fileName);

        book = Book(
          type: BookType.text | BookType.local,
          bookUrl: filePath,
          name: nameAuthor.$1,
          author: nameAuthor.$2,
          originName: fileName,
          latestChapterTime: updateTime,
          order: await _getMinOrder() - 1,
          tocUrl: filePath,
          origin: BookType.localTag,
          durChapterIndex: 0,
          durChapterPos: 0,
          durChapterTime: DateTime.now().millisecondsSinceEpoch,
          canUpdate: false,
        );

        // 4. 更新书籍信息（封面、简介等）（对应原项目 Line 251）
        await upBookInfo(book);

        // 5. 保存到数据库（对应原项目 Line 252）
        await appDb.bookDao.insertBook(book: book);
      } else {
        // 6. 已有书籍：删除旧数据并更新（对应原项目 Line 253-260）
        await _deleteBook(book, false);

        // 7. 更新书籍信息（对应原项目 Line 255）
        await upBookInfo(book);

        // 8. 触发 isLocalModified（对应原项目 Line 257）
        book = book.copyWith(latestChapterTime: 0);

        // 9. 删除原有章节（对应原项目 Line 259）
        await appDb.bookChapterDao.deleteByBook(book.bookUrl);

        // 10. 重新插入书籍（对应原项目隐式操作）
        await appDb.bookDao.insertBook(book: book);
      }

      return book;
    } catch (e) {
      print('LocalBookUtils.importFile - 导入文件失败: $e');
      rethrow;
    }
  }

  /// 分析文件名提取书名和作者（对应原项目 Line 337-375: analyzeNameAuthor）
  static Future<(String, String)> _analyzeNameAuthor(String fileName) async {
    // 去除扩展名（对应原项目 Line 338）
    final tempFileName = fileName.split('.').first;

    var name = '';
    var author = '';

    // 1. 尝试使用用户自定义脚本解析（对应原项目 Line 341-359）
    final userScript = AppConfig.instance.bookImportFileName;
    if (userScript != null && userScript.isNotEmpty) {
      try {
        // 在用户脚本后添加捕获author、name的代码
        // 只要脚本中author、name有值就会被捕获
        final jsCode =
            '$userScript\nJSON.stringify({author: author, name: name})';

        // 创建 JS 引擎并执行脚本（对应原项目 RhinoScriptEngine.eval）
        final manager = await JsEngineManager.create();
        final engine = manager.createEngine('bookImport');

        // 注入 src 变量（文件名）
        engine.evaluate('var src = ${jsonEncode(tempFileName)};');

        // 执行脚本
        final result = engine.evaluate(jsCode);

        // 解析 JSON 结果（对应原项目 GSON.fromJsonObject）
        final jsonResult = jsonDecode(result.stringResult);

        if (jsonResult is Map<String, dynamic>) {
          name = jsonResult['name'] ?? '';
          author = jsonResult['author'] ?? '';

          // 如果 author 长度等于 tempFileName 长度，说明没有提取到有效作者
          if (author.length == tempFileName.length) {
            author = '';
          }
        }

        // 释放 JS 引擎
        await manager.dispose();
      } catch (e) {
        print('执行导入文件名规则出错: $e');
        // 脚本执行失败，继续尝试正则匹配
        name = '';
        author = '';
      }
    }

    // 2. 如果书名为空，使用正则表达式匹配（对应原项目 Line 360-373）
    if (name.isEmpty) {
      // 定义书名作者匹配模式（对应原项目 Line 70-75）
      final patterns = [
        RegExp(r'(.*?)《([^《》]+)》.*?作者：(.*)'), // 《书名》作者：作者
        RegExp(r'(.*?)《([^《》]+)》(.*)'), // 《书名》其他
        RegExp(r'(^)(.+) 作者：(.+)$'), // 书名 作者：作者
        RegExp(r'(^)(.+) by (.+)$'), // 书名 by 作者
      ];

      for (final pattern in patterns) {
        final match = pattern.firstMatch(tempFileName);
        if (match != null) {
          // 提取书名（group 2）
          name = match.group(2) ?? '';

          // 提取作者（group 1 + group 3）
          final group1 = match.group(1) ?? '';
          final group3 = match.group(3) ?? '';
          author = _formatBookAuthor(group1 + group3);

          return (name, author);
        }
      }

      // 如果没有匹配到模式，使用默认格式化（对应原项目 Line 370-372）
      name = _formatBookName(tempFileName);
      final remainingText = tempFileName.replaceFirst(name, '');
      author = _formatBookAuthor(remainingText);

      // 如果作者长度等于原文长度，说明没有提取到有效作者
      if (author.length == tempFileName.length) {
        author = '';
      }
    }

    return (name, author);
  }

  /// 格式化书名（对应原项目 BookHelp.formatBookName Line 477-481）
  static String _formatBookName(String name) {
    // 移除作者相关信息（对应原项目 AppPattern.nameRegex）
    // Regex("\\s+作\\s*者.*|\\s+\\S+\\s+著")
    final nameRegex = RegExp(r'\s+作\s*者.*|\s+\S+\s+著');
    return name.replaceAll(nameRegex, '').trim();
  }

  /// 格式化作者（对应原项目 BookHelp.formatBookAuthor Line 486-490）
  static String _formatBookAuthor(String author) {
    // 移除"作者："前缀和"著"后缀（对应原项目 AppPattern.authorRegex）
    // Regex("^\\s*作\\s*者[:：\\s]+|\\s+著")
    final authorRegex = RegExp(r'^\s*作\s*者[:：\s]+|\s+著');
    return author.replaceAll(authorRegex, '').trim();
  }

  /// 获取最小排序值（对应原项目 Line 249: appDb.bookDao.minOrder）
  static Future<int> _getMinOrder() async {
    final books = await appDb.bookDao.all;
    if (books.isEmpty) {
      return 0;
    }
    return books.map((b) => b.order).reduce((a, b) => a < b ? a : b) - 1;
  }

  /// 更新书籍信息（封面、简介、字数等）（对应原项目 Line 363-393: upBookInfo）
  static Future<void> upBookInfo(Book book) async {
    try {
      final extension = book.bookUrl.split('.').last.toLowerCase();

      switch (extension) {
        case 'epub':
          await EpubFile.parseUpBookInfo(book);
          break;
        case 'pdf':
          await PdfFile.parseUpBookInfo(book);
          break;
        case 'mobi':
        case 'azw':
        case 'azw3':
          final mobiFile = MobiFile(book);
          await mobiFile.upBookInfo(book);
          break;
        case 'umd':
          final umdFile = UmdFile(book);
          await umdFile.upBookInfo(book);
          break;
        default:
          // TXT 格式不需要额外解析
          break;
      }
    } catch (e) {
      print('LocalBookUtils._upBookInfo - 更新书籍信息失败: $e');
    }
  }

  /// 删除书籍（对应原项目 Line 208-218: deleteBook）
  static Future<void> _deleteBook(Book book, bool deleteFile) async {
    // 1. 从数据库删除（对应原项目 Line 210-211）
    await appDb.bookDao.deleteBook(book: book);

    // 2. 删除章节（对应原项目 Line 212）
    await appDb.bookChapterDao.deleteByBook(book.bookUrl);

    // 3. 删除缓存内容（对应原项目 Line 213-216: BookHelp.clearCache(book)）
    try {
      await BookHelp.clearCacheByBook(book);
    } catch (e) {
      print('LocalBookUtils._deleteBook - 清除缓存失败: $e');
    }

    // 4. 删除文件（如果指定）（对应原项目 Line 217）
    if (deleteFile) {
      try {
        final file = File(book.bookUrl);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        print('LocalBookUtils._deleteBook - 删除文件失败: $e');
      }
    }
  }

  /// 公开删除书籍方法（供外部调用）
  static Future<void> deleteBook(Book book, {bool deleteFile = false}) async {
    await _deleteBook(book, deleteFile);
  }
}

/// 本地书籍状态
class LocalBookState {
  /// 正在导入的文件列表
  final List<String> importingFiles;

  /// 导入成功的书籍
  final List<Book> importedBooks;

  /// 导入失败的文件
  final Map<String, String> failedFiles; // 文件路径 -> 错误信息

  /// 是否正在导入
  final bool isImporting;

  /// 总文件数
  final int totalFiles;

  /// 已完成数
  final int completedFiles;

  /// 错误信息
  final String? error;

  const LocalBookState({
    this.importingFiles = const [],
    this.importedBooks = const [],
    this.failedFiles = const {},
    this.isImporting = false,
    this.totalFiles = 0,
    this.completedFiles = 0,
    this.error,
  });

  LocalBookState copyWith({
    List<String>? importingFiles,
    List<Book>? importedBooks,
    Map<String, String>? failedFiles,
    bool? isImporting,
    int? totalFiles,
    int? completedFiles,
    String? error,
  }) {
    return LocalBookState(
      importingFiles: importingFiles ?? this.importingFiles,
      importedBooks: importedBooks ?? this.importedBooks,
      failedFiles: failedFiles ?? this.failedFiles,
      isImporting: isImporting ?? this.isImporting,
      totalFiles: totalFiles ?? this.totalFiles,
      completedFiles: completedFiles ?? this.completedFiles,
      error: error,
    );
  }

  /// 获取进度百分比
  double get progressPercent {
    if (totalFiles == 0) return 0.0;
    return completedFiles / totalFiles * 100;
  }
}

/// 本地书籍Notifier
class LocalBookNotifier extends StateNotifier<LocalBookState> {
  LocalBookNotifier() : super(const LocalBookState());

  /// 导入单个文件
  Future<Book?> importFile(String filePath) async {
    if (!await File(filePath).exists()) {
      state = state.copyWith(error: '文件不存在: $filePath');
      return null;
    }

    try {
      final extension = path.extension(filePath).toLowerCase();

      // 根据文件类型创建书籍
      Book book;
      switch (extension) {
        case '.txt':
          book = await _importTxtFile(filePath);
          break;
        case '.epub':
          book = await _importEpubFile(filePath);
          break;
        case '.pdf':
          book = await _importPdfFile(filePath);
          break;
        case '.mobi':
          book = await _importMobiFile(filePath);
          break;
        case '.umd':
          book = await _importUmdFile(filePath);
          break;
        default:
          throw Exception('不支持的文件格式: $extension');
      }

      return book;
    } catch (e) {
      state = state.copyWith(
        failedFiles: {...state.failedFiles, filePath: e.toString()},
      );
      return null;
    }
  }

  /// 批量导入文件
  Future<void> importFiles(List<String> filePaths) async {
    if (filePaths.isEmpty) return;

    state = state.copyWith(
      isImporting: true,
      totalFiles: filePaths.length,
      completedFiles: 0,
      importingFiles: filePaths,
      importedBooks: [],
      failedFiles: {},
      error: null,
    );

    final importedBooks = <Book>[];

    for (int i = 0; i < filePaths.length; i++) {
      final filePath = filePaths[i];

      try {
        final book = await importFile(filePath);
        if (book != null) {
          importedBooks.add(book);
        }

        state = state.copyWith(completedFiles: i + 1);
      } catch (e) {
        state = state.copyWith(
          failedFiles: {...state.failedFiles, filePath: e.toString()},
          completedFiles: i + 1,
        );
      }
    }

    state = state.copyWith(
      isImporting: false,
      importedBooks: importedBooks,
      importingFiles: [],
    );
  }

  /// 导入TXT文件
  Future<Book> _importTxtFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析
    final tempBook = Book(
      bookUrl: filePath,
      originName: fileName,
      charset: null,
      tocUrl: '',
    );

    // 使用TextFile解析章节
    final chapters = await TextFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      tocUrl: filePath,
      origin: BookType.localTag,
      originName: fileName,
      name: fileName,
      author: '未知作者',
      type: BookType.text | BookType.local,
      coverUrl: null,
      intro: null,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
      wordCount: tempBook.wordCount, // 从解析结果获取字数
    );
  }

  /// 导入EPUB文件
  Future<Book> _importEpubFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName, tocUrl: '');

    // 使用EpubFile解析元数据
    await EpubFile.parseUpBookInfo(tempBook);

    // 解析章节数
    final chapters = await EpubFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      tocUrl: filePath,
      origin: BookType.localTag,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty ? tempBook.author : '未知作者',
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl,
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入PDF文件
  Future<Book> _importPdfFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName, tocUrl: '');

    // 使用PdfFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    await PdfFile.parseUpBookInfo(tempBook);

    // 解析章节数（页数）
    final chapters = await PdfFile.parseChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      tocUrl: filePath,
      origin: BookType.localTag,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty ? tempBook.author : '未知作者',
      type: BookType.image | BookType.local, // PDF作为图片类型处理
      coverUrl: tempBook.coverUrl, // 使用 PdfFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入MOBI文件
  Future<Book> _importMobiFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName, tocUrl: '');

    // 使用MobiFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    final mobiFile = MobiFile(tempBook);
    await mobiFile.upBookInfo(tempBook);

    // 解析章节数
    final chapters = await mobiFile.getChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      tocUrl: filePath,
      origin: BookType.localTag,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty ? tempBook.author : '未知作者',
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl, // 使用 MobiFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 导入UMD文件
  Future<Book> _importUmdFile(String filePath) async {
    final fileName = path.basenameWithoutExtension(filePath);

    // 创建临时Book对象用于解析元数据
    final tempBook = Book(bookUrl: filePath, originName: fileName, tocUrl: '');

    // 使用UmdFile解析元数据和封面（对应原项目 LocalBook.upBookInfo）
    final umdFile = UmdFile(tempBook);
    await umdFile.upBookInfo(tempBook);

    // 解析章节数
    final chapters = await umdFile.getChapterList(tempBook);

    return Book(
      bookUrl: filePath,
      tocUrl: filePath,
      origin: BookType.localTag,
      originName: fileName,
      name: tempBook.name.isNotEmpty ? tempBook.name : fileName,
      author: tempBook.author.isNotEmpty ? tempBook.author : '未知作者',
      type: BookType.text | BookType.local,
      coverUrl: tempBook.coverUrl, // 使用 UmdFile 提取的封面
      intro: tempBook.intro,
      totalChapterNum: chapters.length,
      durChapterIndex: 0,
      durChapterPos: 0,
      durChapterTime: DateTime.now().millisecondsSinceEpoch,
      canUpdate: false,
    );
  }

  /// 从压缩包导入（完全对齐原项目）
  Future<List<Book>> importFromArchive(String archivePath) async {
    try {
      final archiveFile = File(archivePath);
      if (!archiveFile.existsSync()) {
        state = state.copyWith(error: '压缩包文件不存在');
        return [];
      }

      // 检查是否为支持的压缩格式
      final fileName = path.basename(archivePath).toLowerCase();
      if (!_isArchive(fileName)) {
        state = state.copyWith(error: '不支持的压缩格式');
        return [];
      }

      // 创建临时解压目录
      final tempDir = await _getTempExtractDir();

      // 更新状态：开始解压
      state = state.copyWith(importingFiles: [fileName], error: null);

      // 解压文件
      print('开始解压: $archivePath');
      final extractedFiles = await _extractArchive(archiveFile, tempDir.path);

      if (extractedFiles.isEmpty) {
        state = state.copyWith(importingFiles: [], error: '压缩包中没有找到电子书文件');
        return [];
      }

      print('解压完成，找到 ${extractedFiles.length} 个电子书文件');

      // 导入所有电子书文件
      final books = <Book>[];
      for (final filePath in extractedFiles) {
        try {
          final book = await importFile(filePath);
          if (book != null) {
            books.add(book);
          }
        } catch (e) {
          print('导入文件失败: $filePath, 错误: $e');
        }
      }

      // 更新状态：导入完成
      state = state.copyWith(
        importingFiles: [],
        importedBooks: [...state.importedBooks, ...books],
        error: null,
      );

      print('成功导入 ${books.length} 本书籍');
      return books;
    } catch (e) {
      state = state.copyWith(importingFiles: [], error: '从压缩包导入失败: $e');
      print('从压缩包导入失败: $e');
      return [];
    }
  }

  /// 检查是否为支持的压缩格式
  ///
  /// 当前支持：ZIP, TAR, TAR.GZ/TGZ
  /// 暂不支持：RAR, 7Z（pub.dev 上没有成熟的解码库）
  bool _isArchive(String fileName) {
    final supportedExtensions = [
      '.zip', // ✅ 完全支持
      '.tar', // ✅ 完全支持
      '.tar.gz', // ✅ 完全支持
      '.tgz', // ✅ 完全支持（TAR.GZ别名）
      // '.rar',   // ❌ pub.dev上没有成熟的RAR解码库
      // '.7z',    // ❌ pub.dev上没有成熟的7Z解码库
    ];

    return supportedExtensions.any((ext) => fileName.endsWith(ext));
  }

  /// 获取临时解压目录
  Future<Directory> _getTempExtractDir() async {
    // 使用系统临时目录
    final tempDir = Directory.systemTemp;
    final extractDir = Directory(
      '${tempDir.path}/legado_archive_${DateTime.now().millisecondsSinceEpoch}',
    );

    if (!await extractDir.exists()) {
      await extractDir.create(recursive: true);
    }

    return extractDir;
  }

  /// 解压压缩包
  Future<List<String>> _extractArchive(
    File archiveFile,
    String extractPath,
  ) async {
    final extractedFiles = <String>[];
    final fileName = path.basename(archiveFile.path).toLowerCase();

    try {
      // 读取压缩文件
      final bytes = await archiveFile.readAsBytes();

      // 根据格式选择解码器
      Archive? archive;

      if (fileName.endsWith('.zip')) {
        // ✅ ZIP格式 - 使用内置ZipDecoder
        archive = ZipDecoder().decodeBytes(bytes);
      } else if (fileName.endsWith('.tar.gz') || fileName.endsWith('.tgz')) {
        // ✅ TAR.GZ格式 - 先GZIP解压，再TAR解压
        final gzipBytes = GZipDecoder().decodeBytes(bytes);
        archive = TarDecoder().decodeBytes(gzipBytes);
      } else if (fileName.endsWith('.tar')) {
        // ✅ TAR格式 - 直接使用TarDecoder
        archive = TarDecoder().decodeBytes(bytes);
      } else {
        // ❌ RAR/7Z等格式暂不支持（pub.dev上没有成熟的解码库）
        print('暂不支持该压缩格式: $fileName');
        print('提示：请转换为ZIP或TAR.GZ格式');
        return [];
      }

      if (archive.isEmpty) {
        print('压缩包为空或格式错误');
        return [];
      }

      // 解压所有文件
      for (final file in archive.files) {
        if (file.isFile) {
          final filePath = '$extractPath/${file.name}';
          final fileDir = Directory(path.dirname(filePath));

          // 创建目录
          if (!await fileDir.exists()) {
            await fileDir.create(recursive: true);
          }

          // 写入文件
          final outFile = File(filePath);
          await outFile.writeAsBytes(file.content as List<int>);

          // 检查是否为电子书文件
          if (_isEbookFile(filePath)) {
            extractedFiles.add(filePath);
          }
        }
      }

      return extractedFiles;
    } catch (e) {
      print('解压失败: $e');
      rethrow;
    }
  }

  /// 检查是否为电子书文件
  bool _isEbookFile(String filePath) {
    final lowerPath = filePath.toLowerCase();
    return lowerPath.endsWith('.txt') ||
        lowerPath.endsWith('.epub') ||
        lowerPath.endsWith('.pdf') ||
        lowerPath.endsWith('.mobi') ||
        lowerPath.endsWith('.umd');
  }

  /// 清理临时解压目录（完全对齐原项目的清理机制）
  ///
  /// 清理策略：
  /// 1. 删除超过24小时的临时目录
  /// 2. 删除空目录
  /// 3. 保留最近使用的目录（避免影响正在进行的导入）
  Future<void> cleanupTempDirs() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      if (legadoDirs.isEmpty) {
        print('没有需要清理的临时目录');
        return;
      }

      print('找到 ${legadoDirs.length} 个临时目录，开始清理...');

      final now = DateTime.now();
      int cleanedCount = 0;

      for (final dir in legadoDirs) {
        try {
          // 获取目录的最后修改时间
          final stat = await dir.stat();
          final lastModified = stat.modified;
          final age = now.difference(lastModified);

          // 清理条件：
          // 1. 超过24小时
          // 2. 或者目录为空
          final isEmpty = await _isDirectoryEmpty(dir);
          final isOld = age.inHours >= 24;

          if (isOld || isEmpty) {
            await dir.delete(recursive: true);
            cleanedCount++;
            print(
              '已清理: ${path.basename(dir.path)} (年龄: ${age.inHours}小时, 空: $isEmpty)',
            );
          }
        } catch (e) {
          print('清理目录失败: ${path.basename(dir.path)}, 错误: $e');
        }
      }

      print('清理完成，共清理 $cleanedCount 个目录');
    } catch (e) {
      print('清理临时目录失败: $e');
    }
  }

  /// 检查目录是否为空
  Future<bool> _isDirectoryEmpty(Directory dir) async {
    try {
      final entities = await dir.list().toList();
      return entities.isEmpty;
    } catch (e) {
      return false;
    }
  }

  /// 立即清理所有临时目录（危险操作，谨慎使用）
  ///
  /// 注意：这会删除所有临时目录，包括正在使用的
  /// 建议在应用启动时或用户手动触发时使用
  Future<void> cleanupAllTempDirs() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      if (legadoDirs.isEmpty) {
        print('没有需要清理的临时目录');
        return;
      }

      print('警告：即将清理所有 ${legadoDirs.length} 个临时目录');

      int cleanedCount = 0;
      for (final dir in legadoDirs) {
        try {
          await dir.delete(recursive: true);
          cleanedCount++;
        } catch (e) {
          print('清理目录失败: ${path.basename(dir.path)}, 错误: $e');
        }
      }

      print('清理完成，共清理 $cleanedCount 个目录');
    } catch (e) {
      print('清理所有临时目录失败: $e');
    }
  }

  /// 获取临时目录统计信息
  Future<Map<String, dynamic>> getTempDirStats() async {
    try {
      final tempDir = Directory.systemTemp;

      // 查找所有 legado_archive_ 开头的目录
      final entities = await tempDir.list().toList();
      final legadoDirs = entities.where((e) {
        return e is Directory &&
            path.basename(e.path).startsWith('legado_archive_');
      }).cast<Directory>();

      int totalCount = legadoDirs.length;
      int totalSize = 0;
      int emptyCount = 0;
      int oldCount = 0;

      final now = DateTime.now();

      for (final dir in legadoDirs) {
        try {
          // 检查是否为空
          final isEmpty = await _isDirectoryEmpty(dir);
          if (isEmpty) {
            emptyCount++;
          }

          // 检查年龄
          final stat = await dir.stat();
          final age = now.difference(stat.modified);
          if (age.inHours >= 24) {
            oldCount++;
          }

          // 计算目录大小
          final size = await _getDirectorySize(dir);
          totalSize += size;
        } catch (e) {
          // 忽略错误
        }
      }

      return {
        'totalCount': totalCount,
        'emptyCount': emptyCount,
        'oldCount': oldCount,
        'totalSizeBytes': totalSize,
        'totalSizeMB': (totalSize / (1024 * 1024)).toStringAsFixed(2),
      };
    } catch (e) {
      print('获取统计信息失败: $e');
      return {
        'totalCount': 0,
        'emptyCount': 0,
        'oldCount': 0,
        'totalSizeBytes': 0,
        'totalSizeMB': '0.00',
      };
    }
  }

  /// 递归计算目录大小
  Future<int> _getDirectorySize(Directory dir) async {
    int totalSize = 0;

    try {
      await for (final entity in dir.list(recursive: true)) {
        if (entity is File) {
          try {
            final stat = await entity.stat();
            totalSize += stat.size;
          } catch (e) {
            // 忽略无法访问的文件
          }
        }
      }
    } catch (e) {
      // 忽略错误
    }

    return totalSize;
  }

  /// 清除状态
  void clear() {
    state = const LocalBookState();
  }
}

/// LocalBook Provider
final localBookProvider =
    StateNotifierProvider<LocalBookNotifier, LocalBookState>((ref) {
      return LocalBookNotifier();
    });
