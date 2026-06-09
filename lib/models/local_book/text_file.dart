/// TXT文件解析器 - 对应原 Android 项目的 model/localBook/TextFile.kt
///
/// 负责解析TXT格式电子书，支持目录识别和章节内容提取
library;

import 'dart:io';
import 'dart:convert';
import 'dart:typed_data'; // Uint8List
import 'package:charset/charset.dart'; // 字符编码支持（GBK等）
import 'package:legado_flutter/data/app_database.dart'; // appDb
import 'package:legado_flutter/data/entities/txt_toc_rule.dart'; // TxtTocRule
import 'package:legado_flutter/helpers/default_data.dart'; // DefaultData
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import 'base_local_book_parse.dart';
import '../../utils/md5_utils.dart';
import '../../utils/string_utils.dart';

/// TXT文件解析器
class TextFile implements BaseLocalBookParse {
  Book _book; // 改为非final

  // 单例模式
  static TextFile? _instance;

  // 默认分章长度
  static const int maxLengthWithNoToc = 10 * 1024;
  static const int maxLengthWithToc = 102400;

  // 编码
  Encoding _charset = utf8;

  TextFile._(this._book);

  /// 获取或创建TextFile实例（单例）
  static TextFile _getTextFile(Book book) {
    if (_instance == null || _instance!._book.bookUrl != book.bookUrl) {
      _instance = TextFile._(book);
      return _instance!;
    }
    _instance!._book = book;
    return _instance!;
  }

  /// 获取章节列表（静态方法）
  static Future<List<BookChapter>> parseChapterList(Book book) async {
    return _getTextFile(book)._getChapterList();
  }

  /// 获取章节内容（静态方法）
  static Future<String?> parseContent(Book book, BookChapter chapter) async {
    return await _getTextFile(book)._getContent(chapter);
  }

  /// 清除缓存
  static void clear() {
    _instance = null;
  }

  @override
  Future<void> upBookInfo(Book book) async {
    // TXT文件不需要额外更新书籍信息
    // 书籍信息已在getChapterList中设置
  }

  @override
  Future<List<BookChapter>> getChapterList(Book book) async {
    return parseChapterList(book);
  }

  @override
  Future<String?> getContent(Book book, BookChapter chapter) async {
    return parseContent(book, chapter);
  }

  @override
  Future<List<int>?> getImage(Book book, String href) async {
    // TXT文件不支持图片
    return null;
  }

  /// 内部方法：获取章节列表（对应原项目 TextFile.getChapterList）
  Future<List<BookChapter>> _getChapterList() async {
    try {
      final file = File(_book.bookUrl);
      if (!file.existsSync()) {
        throw Exception('文件不存在: ${_book.bookUrl}');
      }

      // 检测编码
      if (_book.charset == null || _book.charset!.isEmpty) {
        final bytes = file.readAsBytesSync();
        _charset = _detectEncoding(bytes);
        _book.charset = _charset.name;
      } else {
        _charset = _getEncodingByName(_book.charset!);
      }

      // 读取文件内容（使用字节解码以支持GBK等编码）
      final bytes = file.readAsBytesSync();
      String content;
      if (_charset == gbk) {
        content = gbk.decode(bytes);
      } else {
        content = utf8.decode(bytes, allowMalformed: true);
      }

      // 分析目录（对应原项目 Line 89-92）
      if (_book.tocUrl.isEmpty) {
        final tocPattern = await _getTocRule(content);
        _book.tocUrl = tocPattern;
      }

      // 解析章节
      final chapters = _analyzeChapters(content, _book.tocUrl);

      // 设置章节索引和书籍URL（对应原项目 Line 97-101）
      for (int i = 0; i < chapters.length; i++) {
        chapters[i].index = i;
        chapters[i].bookUrl = _book.bookUrl;
        chapters[i].url = MD5Utils.md5Encode(
          '${_book.originName}$i${chapters[i].title}',
        ).substring(0, 16);
      }

      // 计算总字数
      _book.wordCount = StringUtils.wordCountFormatFromString(
        content.length.toString(),
      );

      return chapters;
    } catch (e) {
      throw Exception('解析TXT文件失败: $e');
    }
  }

  /// 内部方法：获取章节内容
  ///
  /// 注意：chapter.start 和 chapter.end 是字符索引（由 _analyzeChapters 设置），
  /// 不是字节偏移量。因此需要先解码整个文件内容，再用字符索引截取。
  Future<String?> _getContent(BookChapter chapter) async {
    try {
      final file = File(_book.bookUrl);
      if (!file.existsSync()) {
        return null;
      }

      final start = chapter.start ?? 0;
      final end = (chapter.end ?? 0) > 0 ? chapter.end! : 0;

      // 如果没有章节位置信息，读取整个文件
      if (start == 0 && end == 0) {
        return await _findContentByTitle(file, chapter.title);
      }

      // start/end 是字符索引，需要从解码后的字符串中截取
      final bytes = await file.readAsBytes();
      String content;
      if (_charset == gbk) {
        content = gbk.decode(bytes);
      } else if (_charset == utf16) {
        content = utf16.decode(bytes);
      } else if (_charset == utf32) {
        content = utf32.decode(bytes);
      } else {
        content = utf8.decode(bytes, allowMalformed: true);
      }

      // 用字符索引截取章节内容
      final safeStart = start.clamp(0, content.length);
      final safeEnd = end.clamp(safeStart, content.length);
      final chapterContent = content.substring(safeStart, safeEnd);

      // 去除章节标题和填充空白（对应原项目 .replace(padRegex, "　　")）
      return chapterContent
          .split(chapter.title)
          .last
          .replaceAll(RegExp(r'^[\n\s]+'), '\u3000\u3000');
    } catch (e) {
      print('获取章节内容失败: $e');
      return null;
    }
  }

  /// 检测文件编码（使用charset库的自动检测，类似原项目的ICU4J）
  Encoding _detectEncoding(Uint8List bytes) {
    // 检查BOM（字节顺序标记）
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      return utf8; // UTF-8 BOM: EF BB BF
    }

    // 检查UTF-16 BOM
    if (bytes.length >= 2) {
      if (bytes[0] == 0xFE && bytes[1] == 0xFF) {
        return utf16; // UTF-16 BE (Big Endian) BOM: FE FF
      } else if (bytes[0] == 0xFF && bytes[1] == 0xFE) {
        return utf16; // UTF-16 LE (Little Endian) BOM: FF FE
      }
    }

    // 使用charset库的自动编码检测（类似原项目的ICU4J CharsetDetector）
    try {
      final detected = Charset.detect(bytes);
      if (detected != null) {
        print('检测到编码: ${detected.name}');

        // 根据检测结果返回对应的Encoding
        final name = detected.name.toLowerCase();
        if (name.contains('utf-8') || name.contains('utf8')) {
          return utf8;
        } else if (name.contains('gbk') ||
            name.contains('gb2312') ||
            name.contains('cp936')) {
          return gbk;
        } else if (name.contains('utf-16')) {
          // UTF-16 编码（charset库会自动处理BOM）
          return utf16;
        } else if (name.contains('utf-32')) {
          // UTF-32 编码
          return utf32;
        }
        // 其他编码暂时返回utf8
        return utf8;
      }
    } catch (e) {
      print('编码检测失败: $e');
    }

    // 如果自动检测失败，尝试手动解码测试
    try {
      utf8.decode(bytes, allowMalformed: false);
      return utf8;
    } catch (e) {
      // UTF-8失败，尝试GBK
      try {
        final decoded = gbk.decode(bytes);
        if (decoded.isNotEmpty) {
          return gbk;
        }
      } catch (e) {
        // GBK也失败，尝试UTF-16
        try {
          final decoded = utf16.decode(bytes);
          if (decoded.isNotEmpty) {
            return utf16;
          }
        } catch (e) {
          // 所有尝试都失败，返回utf8作为备选
        }
      }
      return utf8;
    }
  }

  /// 根据名称获取编码
  Encoding _getEncodingByName(String name) {
    switch (name.toLowerCase()) {
      case 'utf-8':
      case 'utf8':
        return utf8;
      case 'gbk':
      case 'gb2312':
      case 'cp936':
        return gbk; // 使用charset库的gbk编码
      case 'utf-16':
      case 'utf16':
      case 'utf-16be':
      case 'utf-16le':
        return utf16; // UTF-16（Dart会自动处理BOM）
      case 'utf-32':
      case 'utf32':
      case 'utf-32be':
      case 'utf-32le':
        return utf32; // UTF-32（Dart会自动处理BOM）
      default:
        return utf8;
    }
  }

  /// 获取合适的目录规则（对应原项目 TextFile.getTocRule Line 436-462）
  ///
  /// 从数据库获取所有启用的 TxtTocRule，遍历所有规则找最佳匹配
  /// （匹配章节数最多的规则）
  Future<String> _getTocRule(String content) async {
    final rules = await _getTocRules();
    // 反转列表（对应原项目 .reversed()）
    final reversedRules = rules.reversed.toList();
    var maxNum = 1;
    String? tocPattern;

    for (final tocRule in reversedRules) {
      try {
        final regex = RegExp(tocRule.rule, multiLine: true);
        final matches = regex.allMatches(content);
        var start = 0;
        var num = 0;
        for (final match in matches) {
          if (start == 0 || match.start - start > 1000) {
            num++;
            start = match.end;
          }
        }
        if (num >= maxNum) {
          maxNum = num;
          tocPattern = tocRule.rule;
        }
      } catch (e) {
        print('TXT目录规则正则语法错误:${tocRule.name}\n$e');
        continue;
      }
    }

    return tocPattern ?? '';
  }

  /// 获取启用的目录规则（对应原项目 TextFile.getTocRules Line 467-477）
  Future<List<TxtTocRule>> _getTocRules() async {
    var rules = await appDb.txtTocRuleDao.enabled;
    final count = await appDb.txtTocRuleDao.count;
    if (count == 0) {
      // 数据库为空，加载默认规则（对应原项目 DefaultData.txtTocRules）
      final defaultRules = await DefaultData.txtTocRules;
      for (final item in defaultRules) {
        await appDb.txtTocRuleDao.insertTxtTocRule(rule: item);
      }
      rules = defaultRules.where((it) => it.enable).toList();
    }
    return rules;
  }

  /// 解析章节（对应原项目 TextFile.analyze Line 146-330）
  List<BookChapter> _analyzeChapters(String content, String tocRule) {
    final chapters = <BookChapter>[];

    if (tocRule.isEmpty) {
      // 没有目录规则，按固定长度分割
      return _splitByLength(content);
    }

    try {
      final regex = RegExp(tocRule, multiLine: true);
      final matches = regex.allMatches(content).toList();

      if (matches.isEmpty) {
        // 没有匹配到章节，按固定长度分割
        return _splitByLength(content);
      }

      for (int i = 0; i < matches.length; i++) {
        final match = matches[i];
        final title = match.group(0)?.trim() ?? '章节${i + 1}';
        final start = match.start;
        final end = (i + 1 < matches.length)
            ? matches[i + 1].start
            : content.length;

        final chapter = BookChapter(title: title, start: start, end: end);

        // 长章节拆分（对应原项目 Line 196-213）
        if (_book.getSplitLongChapter() &&
            chapters.isNotEmpty &&
            (start - (chapters.last.end ?? 0)) > maxLengthWithToc) {
          // 上一章节太长，进行拆分
          final lastChapter = chapters.last;
          final lastTitle = lastChapter.title;
          final lastStart = lastChapter.start ?? 0;
          final lastEnd = start;
          // 拆分上一章节
          final splitChapters = _splitLongChapter(
            content,
            lastStart,
            lastEnd,
            lastTitle,
          );
          if (splitChapters.isNotEmpty) {
            // 移除原来的长章节
            chapters.removeLast();
            chapters.addAll(splitChapters);
          }
        }

        chapters.add(chapter);
      }

      // 处理最后一个章节的长章节拆分（对应原项目 Line 309-325）
      if (chapters.isNotEmpty && _book.getSplitLongChapter()) {
        final lastChapter = chapters.last;
        final lastStart = lastChapter.start ?? 0;
        final lastEnd = lastChapter.end ?? 0;
        if (lastEnd - lastStart > maxLengthWithToc) {
          final lastTitle = lastChapter.title;
          final splitChapters = _splitLongChapter(
            content,
            lastStart,
            lastEnd,
            lastTitle,
          );
          if (splitChapters.isNotEmpty) {
            chapters.removeLast();
            chapters.addAll(splitChapters);
          }
        }
      }
    } catch (e) {
      print('解析章节失败: $e');
      // 解析失败，按固定长度分割
      return _splitByLength(content);
    }

    return chapters;
  }

  /// 拆分超长章节（对应原项目 TextFile.analyze 中的长章节拆分逻辑 Line 196-213）
  ///
  /// 当章节字符数超过阈值（maxLengthWithToc = 102400）时自动拆分，
  /// 拆分后的子章节命名为"章节名(1)"、"章节名(2)"等
  List<BookChapter> _splitLongChapter(
    String content,
    int start,
    int end,
    String title,
  ) {
    final chapters = <BookChapter>[];
    var curOffset = start;
    var partIndex = 1;

    while (curOffset < end) {
      var chapterEnd = curOffset + maxLengthWithToc;
      if (chapterEnd >= end) {
        chapterEnd = end;
      } else {
        // 寻找换行符作为终止点（对应原项目寻找 blank 字符）
        for (int i = chapterEnd; i < end && i < chapterEnd + 1024; i++) {
          if (content[i] == '\n') {
            chapterEnd = i + 1;
            break;
          }
        }
      }

      final partTitle = '$title($partIndex)';
      final chapter = BookChapter(
        title: partTitle,
        start: curOffset,
        end: chapterEnd,
      );
      chapters.add(chapter);
      curOffset = chapterEnd;
      partIndex++;
    }

    return chapters;
  }

  /// 按固定长度分割章节
  List<BookChapter> _splitByLength(String content) {
    final chapters = <BookChapter>[];
    final chunkSize = maxLengthWithNoToc;

    for (int i = 0; i < content.length; i += chunkSize) {
      final end = (i + chunkSize < content.length)
          ? i + chunkSize
          : content.length;
      final title = '第${chapters.length + 1}章';

      final chapter = BookChapter(title: title, start: i, end: end);

      chapters.add(chapter);
    }

    return chapters;
  }

  /// 根据标题查找内容
  Future<String?> _findContentByTitle(File file, String title) async {
    try {
      // 读取字节并根据编码解码
      final bytes = await file.readAsBytes();
      String content;
      if (_charset == gbk) {
        content = gbk.decode(bytes);
      } else {
        content = utf8.decode(bytes, allowMalformed: true);
      }

      final lines = content.split('\n');

      bool found = false;
      final contentLines = <String>[];

      for (final line in lines) {
        if (line.contains(title)) {
          found = true;
          continue;
        }

        if (found) {
          // 检查是否是下一章的开始
          if (_isChapterStart(line)) {
            break;
          }
          contentLines.add(line);
        }
      }

      return found ? contentLines.join('\n') : null;
    } catch (e) {
      return null;
    }
  }

  /// 判断是否为章节开始
  bool _isChapterStart(String line) {
    final patterns = [
      r'^\s*第[零一二三四五六七八九十百千万0-9]+[章回节卷集部篇]',
      r'^\s*\d+[\.\、]',
      r'^\s*【[^】]+】',
    ];

    for (final pattern in patterns) {
      if (RegExp(pattern).hasMatch(line)) {
        return true;
      }
    }

    return false;
  }
}
