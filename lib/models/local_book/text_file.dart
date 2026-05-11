/// TXT文件解析器 - 对应原 Android 项目的 model/localBook/TextFile.kt
///
/// 负责解析TXT格式电子书，支持目录识别和章节内容提取
library;

import 'dart:io';
import 'dart:convert';
import 'dart:typed_data'; // Uint8List
import 'package:charset/charset.dart'; // 字符编码支持（GBK等）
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

  // 默认缓冲区大小
  static const int txtBufferSize = 8 * 1024 * 1024;
  static const int bufferSize = 512000;
  static const int maxLengthWithNoToc = 10 * 1024;
  static const int maxLengthWithToc = 102400;

  // 空白字节
  static const int blankByte = 0x0a;

  // 编码
  Encoding _charset = utf8;

  // 文本缓冲区
  Uint8List? _txtBuffer;
  int _bufferStart = -1;
  int _bufferEnd = -1;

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

  /// 内部方法：获取章节列表
  List<BookChapter> _getChapterList() {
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

      // 分析目录
      final tocRule = _book.tocUrl.isNotEmpty
          ? _book.tocUrl
          : _getTocRule(content);
      if (tocRule.isNotEmpty) {
        _book.tocUrl = tocRule;
      }

      // 解析章节
      final chapters = _analyzeChapters(content, tocRule);

      // 设置章节索引和书籍URL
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

  /// 内部方法：获取章节内容（使用缓冲读取优化，完全对齐原项目）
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

      // 检查缓冲区是否有效（与原项目逻辑一致）
      // 如果缓冲区为空，或者章节不在缓冲区内，需要重新加载缓冲区
      if (_txtBuffer == null || start > _bufferEnd || end < _bufferStart) {
        await _loadBuffer(file, start);
      }

      // 计算需要读取的字节数
      final count = end - start;

      // 判断章节是否在缓冲区交界处（与原项目逻辑一致）
      // 条件：start < bufferEnd && end > bufferEnd || start < bufferStart && end > bufferStart
      if ((start < _bufferEnd && end > _bufferEnd) ||
          (start < _bufferStart && end > _bufferStart)) {
        // 章节内容在缓冲区交界处，直接读取文件
        return await _readFromPosition(file, start, count);
      } else {
        // 章节内容在缓冲区内，从缓冲区复制
        final buffer = Uint8List(count);
        buffer.setRange(0, count, _txtBuffer!, start - _bufferStart);

        // 解码并返回
        String content;
        if (_charset == gbk) {
          content = gbk.decode(buffer);
        } else if (_charset == utf16) {
          content = utf16.decode(buffer);
        } else if (_charset == utf32) {
          content = utf32.decode(buffer);
        } else {
          content = utf8.decode(buffer, allowMalformed: true);
        }

        // 去除章节标题和填充空白（与原项目一致）
        return content
            .split(chapter.title)
            .last
            .replaceAll(RegExp(r'^[\n\s]+'), '  ');
      }
    } catch (e) {
      print('获取章节内容失败: $e');
      return null;
    }
  }

  /// 加载缓冲区（完全对齐原项目的缓冲机制）
  Future<void> _loadBuffer(File file, int position) async {
    // 计算缓冲区起始位置（按 txtBufferSize 对齐）
    _bufferStart = txtBufferSize * (position ~/ txtBufferSize);

    // 读取文件
    final allBytes = await file.readAsBytes();

    // 计算缓冲区大小（不超过剩余文件大小）
    final availableSize = allBytes.length - _bufferStart;
    final bufferSize = txtBufferSize < availableSize
        ? txtBufferSize
        : availableSize;

    // 创建缓冲区并复制数据
    _txtBuffer = Uint8List(bufferSize);
    _txtBuffer!.setRange(0, bufferSize, allBytes, _bufferStart);
    _bufferEnd = _bufferStart + bufferSize;
  }

  /// 从指定位置直接读取文件（用于缓冲区交界处的情况）
  Future<String> _readFromPosition(File file, int start, int count) async {
    final allBytes = await file.readAsBytes();
    final end = start + count;

    if (start >= allBytes.length) {
      return '';
    }

    final actualEnd = end.clamp(start, allBytes.length);
    final buffer = allBytes.sublist(start, actualEnd);

    // 解码
    if (_charset == gbk) {
      return gbk.decode(buffer);
    } else if (_charset == utf16) {
      return utf16.decode(buffer);
    } else if (_charset == utf32) {
      return utf32.decode(buffer);
    } else {
      return utf8.decode(buffer, allowMalformed: true);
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

  /// 获取目录规则（正则表达式）
  String _getTocRule(String content) {
    // 常见的TXT目录正则
    final patterns = [
      r'^\s*第[零一二三四五六七八九十百千万0-9]+[章回节卷集部篇]\s+.+$',
      r'^\s*\d+[\.\、]\s*.+$',
      r'^\s*【[^】]+】\s*.+$',
    ];

    for (final pattern in patterns) {
      final regex = RegExp(pattern, multiLine: true);
      if (regex.hasMatch(content)) {
        return pattern;
      }
    }

    return '';
  }

  /// 解析章节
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

        chapters.add(chapter);
      }
    } catch (e) {
      print('解析章节失败: $e');
      // 解析失败，按固定长度分割
      return _splitByLength(content);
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
