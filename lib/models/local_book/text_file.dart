/// TXT文件解析器 - 对应原 Android 项目的 model/localBook/TextFile.kt
///
/// 负责解析TXT格式电子书，支持目录识别和章节内容提取
/// 使用流式读取（RandomAccessFile + bufferSize=512000）支持超大文件
/// 章节的 start/end 为字节偏移量，与原项目一致
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:charset/charset.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/helpers/book/book_help.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/utils/encoding_detect.dart';
import 'package:legava/utils/js_engine/js_engine_manager.dart';
import 'package:legava/utils/utf8_bom_utils.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n

import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../exceptions/empty_file_exception.dart'; // EmptyFileException
import '../../utils/java_regex.dart';
import '../../utils/md5_utils.dart';
import '../../utils/string_utils.dart';
import 'base_local_book_parse.dart';

/// TXT文件解析器
class TextFile implements BaseLocalBookParse {
  Book _book;

  // 单例模式
  static TextFile? _instance;

  /// TXT 目录净化脚本引擎：全进程复用一个。
  ///
  /// 之前逐章 createSync() 新建 QuickJS runtime（4MB 栈 + 无堆上限），
  /// 章节多的书会创建上千个 native runtime，iOS 上被 Jetsam 杀进程。
  /// 脚本每次都重新声明全部变量，复用引擎不会污染状态。
  static JsEngineManager? _tocTitleManager;

  // 换行符字节值（对应原项目 blank: Byte = 0x0a）
  static const int _blank = 0x0a;

  // 默认从文件中获取数据的长度（对应原项目 bufferSize = 512000）
  static const int _bufferSize = 512000;

  // getContent 使用的缓冲区大小（对应原项目 txtBufferSize = 8 * 1024 * 1024）
  static const int _txtBufferSize = 8 * 1024 * 1024;

  // 没有标题的时候，每个章节的最大长度（对应原项目 maxLengthWithNoToc = 10 * 1024）
  static const int _maxLengthWithNoToc = 10 * 1024;

  // 使用正则划分目录，每个章节的最大允许长度（对应原项目 maxLengthWithToc = 102400）
  static const int _maxLengthWithToc = 102400;

  // 填充空白正则（对应原项目 padRegex）
  static final RegExp _padRegex = RegExp(r'^[\n\s]+');

  /// `book.tocUrl` 里「规则」与「净化脚本」的分隔符
  ///
  /// 用一组几乎不可能出现在正则/脚本里的字符，避免切分歧义。
  /// 对应上游 `TextFile.spaceChars`。
  static const String _spaceChars = '🫅🈳🏻';

  /// 最近一次 `java.putVolume` 记录的卷名（对应上游 `lastVolumeTitle`）
  String _lastVolumeTitle = '';

  /// 选中更好的目录规则的判定阈值（对应上游 `overRuleCount = 2`）
  ///
  /// 后面的规则要比当前最优多切出 2 个以上章节才替换，避免被偶然匹配扰动。
  static const int _overRuleCount = 2;

  // 编码
  Encoding _charset = utf8;

  /// 创建时的 charset 名；切换编码后需重建解析器，否则 _charset 仍是旧值
  String _charsetName = '';

  // getContent 缓冲区
  Uint8List? _txtBuffer;
  int _bufferStart = -1;
  int _bufferEnd = -1;

  TextFile._(this._book);

  /// 获取或创建TextFile实例（单例，对应原项目 getTextFile）
  ///
  /// 上游判定条件：`textFile == null || bookUrl 不同 || book.isLocalModified()`。
  /// 本端此前缺第三项，同 bookUrl 的文件内容被覆盖更新后仍复用旧解析器，
  /// 目录规则会按旧文件重跑（上游 #1407）。
  static Future<TextFile> _getTextFile(Book book) async {
    if (_instance == null ||
        _instance!._book.bookUrl != book.bookUrl ||
        (_instance!._charsetName.isNotEmpty &&
            _instance!._charsetName != (book.charset ?? '')) ||
        await book.isLocalModified()) {
      _instance = TextFile._(book);
      return _instance!;
    }
    _instance!._book = book;
    return _instance!;
  }

  /// 获取章节列表（静态方法，对应原项目 TextFile.getChapterList）
  static Future<List<BookChapter>> parseChapterList(Book book) async {
    return (await _getTextFile(book))._getChapterList();
  }

  /// 获取章节内容（静态方法，对应原项目 TextFile.getContent）
  static Future<String?> parseContent(Book book, BookChapter chapter) async {
    return (await _getTextFile(book))._getContent(chapter);
  }

  /// 清除缓存（对应原项目 TextFile.clear）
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
  ///
  /// 流式读取文件，逐块解析章节标题
  Future<List<BookChapter>> _getChapterList() async {
    final file = File(_book.bookUrl);
    if (!await file.exists()) {
      throw Exception('文件不存在: ${_book.bookUrl}');
    }

    final modified = await _book.isLocalModified();

    // 有 BOM 时无条件纠正持久化的 charset：数据库里可能存着升级前
    // chardetng 误检的结果，而 mtime 不变导致旧逻辑永不重测，乱码被锁死。
    // BOM 是文件自身的铁证，优先级必须高于缓存值。
    String? bomCharset;
    final bomRaf = await file.open();
    try {
      final bomBuf = Uint8List(4);
      final bomLen = await bomRaf.readInto(bomBuf);
      if (bomLen > 0) {
        bomCharset = EncodingDetect.detectBom(
          Uint8List.sublistView(bomBuf, 0, bomLen),
        );
      }
    } finally {
      await bomRaf.close();
    }
    // 仅当数据库里已有「非空的错误编码」时才算纠正：charset 为空是
    // 正常的首次打开，走原有检测分支即可，不应触发清缓存/强制重检。
    final storedCharset = _book.charset;
    final charsetCorrected =
        bomCharset != null &&
        storedCharset != null &&
        storedCharset.isNotEmpty &&
        bomCharset.toLowerCase() != storedCharset.toLowerCase();
    if (charsetCorrected) {
      _book.charset = bomCharset;
      // 旧正文缓存是按错误编码解码出来的，必须清掉，否则 getContent
      // 命中缓存直接返回乱码，永远看不到修正效果。
      await BookHelp.clearCacheByBook(_book);
    }

    // 如果 charset、tocUrl 为空或文件被修改，重新检测
    if (_book.charset == null ||
        _book.charset!.isEmpty ||
        _book.tocUrl.isEmpty ||
        modified ||
        charsetCorrected) {
      final raf = await file.open();
      try {
        final buffer = Uint8List(_bufferSize);
        final length = await raf.readInto(buffer);
        if (length == -1 || length == 0) {
          // 对应原项目 TextFile.kt L95:
          //   throw EmptyFileException("Unexpected Empty Txt File")
          // 用专用异常而非通用 Exception，调用方可据此区分"空文件"
          throw const EmptyFileException('Unexpected Empty Txt File');
        }
        if (_book.charset == null ||
            _book.charset!.isEmpty ||
            modified ||
            charsetCorrected) {
          final charsetName = bomCharset ?? await EncodingDetect.getEncode(
            Uint8List.sublistView(buffer, 0, length),
          );
          _book.charset = charsetName;
        }
        _charset = _book.fileCharset();
        _charsetName = _book.charset ?? '';
        if (_book.tocUrl.isEmpty || modified || charsetCorrected) {
          final blockContent = _decodeBytes(
            Uint8List.sublistView(buffer, 0, length),
            _charset,
          );
          final tocRule = await _getTocRule(blockContent);
          // 与上游一致：`book.tocUrl` 存「规则 + 分隔符 + 净化脚本」，
          // 这样再次打开这本书时不必重新跑一遍规则匹配，也能取回脚本。
          // 老数据只有规则本身，split 后第二段为空，行为与改造前一致。
          _book.tocUrl = tocRule == null
              ? ''
              : '${tocRule.rule}$_spaceChars${tocRule.replacement}';
        }
      } finally {
        await raf.close();
      }
    }

    _charset = _book.fileCharset();
    _charsetName = _book.charset ?? '';

    // 按规则解析目录：第 0 段是正则，第 1 段是标题净化脚本（可缺省）
    final ruleParts = _book.tocUrl.split(_spaceChars);
    final result = await _analyze(ruleParts);
    final toc = result.$1;
    final wordCount = result.$2;

    _book.wordCount = StringUtils.wordCountFormat(wordCount);

    // 设置章节索引和书籍URL（对应原项目 Line 97-101）
    for (int i = 0; i < toc.length; i++) {
      toc[i].index = i;
      toc[i].bookUrl = _book.bookUrl;
      toc[i].url = MD5Utils.md5Encode16('${_book.originName}$i${toc[i].title}');
    }

    return toc;
  }

  /// 内部方法：获取章节内容（对应原项目 TextFile.getContent）
  ///
  /// 使用字节偏移量精确读取内容，支持跨缓冲区章节
  Future<String?> _getContent(BookChapter chapter) async {
    try {
      // 单例可能在 charset 修正后重建，此时 _charset 还是默认 utf8；
      // 读内容前同步一次，避免直接进 parseContent 时用错编码。
      if (_charsetName != (_book.charset ?? '')) {
        _charset = _book.fileCharset();
        _charsetName = _book.charset ?? '';
      }
      final file = File(_book.bookUrl);
      if (!await file.exists()) {
        return null;
      }

      final start = chapter.start ?? 0;
      final end = (chapter.end ?? 0) > 0 ? chapter.end! : 0;

      // 如果没有章节位置信息，读取整个文件
      if (start == 0 && end == 0) {
        return await _findContentByTitle(file, chapter.title);
      }

      final raf = await file.open();
      try {
        final fileSize = await raf.length();

        // 使用缓冲区策略（对应原项目 getContent 的 txtBuffer 逻辑）
        if (_txtBuffer == null || start > _bufferEnd || end < _bufferStart) {
          _bufferStart = _txtBufferSize * (start ~/ _txtBufferSize);
          final readSize = _txtBufferSize < (fileSize - _bufferStart)
              ? _txtBufferSize
              : (fileSize - _bufferStart);
          _txtBuffer = Uint8List(readSize);
          await raf.setPosition(_bufferStart);
          await raf.readInto(_txtBuffer!);
          _bufferEnd = _bufferStart + _txtBuffer!.length;
        }

        final count = end - start;
        final buffer = Uint8List(count);

        // 章节内容在缓冲区交界处（对应原项目跨缓冲区判断）
        if ((start < _bufferEnd && end > _bufferEnd) ||
            (start < _bufferStart && end > _bufferStart)) {
          await raf.setPosition(start);
          await raf.readInto(buffer);
        } else {
          // 章节内容在缓冲区内
          final srcStart = start - _bufferStart;
          buffer.setRange(0, count, _txtBuffer!, srcStart);
        }

        final content = _decodeBytes(buffer, _charset);
        return content
            .split(chapter.title)
            .last
            .replaceAll(_padRegex, '\u3000\u3000');
      } finally {
        await raf.close();
      }
    } catch (e) {
      return null;
    }
  }

  /// 按规则解析目录（对应原项目 analyze(pattern: Pattern?)）
  ///
  /// 按目录规则的净化脚本处理标题（对应上游 `TextFile.replacement`）
  ///
  /// [jsStr] 为空时直接返回原文——存量目录规则都没有脚本，走这条路径时
  /// 行为与改造前完全一致，不会影响已有书籍的目录。
  ///
  /// 脚本里可用的变量与上游一致：
  /// - `result`：匹配到的标题原文
  /// - `index`：章节序号（从 1 开始）
  /// - `prevTitle` / `prevLength`：上一章标题 / 上一章之前的正文字数
  /// - `lastVolumeTitle`：最近一次 `java.putVolume` 记录的卷名
  /// - `java.putVolume(title)`：把当前标题标记为卷名
  /// - `book`：`{ name, author }`
  ///
  /// 返回空串表示「这一条不是章节标题」，调用方应跳过该匹配。
  String _replaceTocTitle(
    String content,
    String jsStr,
    List<BookChapter> toc, {
    String? prevTitle,
    int prevLength = -1,
  }) {
    if (jsStr.trim().isEmpty) return content;
    // 复用单个引擎，不再逐章新建 runtime（见 _tocTitleManager 注释）。
    final manager = _tocTitleManager ??= JsEngineManager.createSync();
    try {
      final engine = manager.createEngine('txt-toc-title');
      final script = StringBuffer()
        ..writeln('var result = ${jsonEncode(content)};')
        ..writeln('var index = ${toc.length + 1};')
        ..writeln('var prevTitle = ${jsonEncode(prevTitle)};')
        ..writeln('var prevLength = $prevLength;')
        ..writeln('var lastVolumeTitle = ${jsonEncode(_lastVolumeTitle)};')
        ..writeln(
          'var book = { name: ${jsonEncode(_book.name)}, '
          'author: ${jsonEncode(_book.author)} };',
        )
        ..writeln(
          'var java = { putVolume: function(title) { '
          'lastVolumeTitle = String(title); } };',
        )
        ..writeln(jsStr);
      final result = engine.evaluate(script.toString());
      if (result.isError) {
        AppLog().put('TXT目录规则净化脚本出错，按原文处理\n${result.stringResult}');
        return content;
      }
      // 先取标题再回读卷名：求值结果是绑定在引擎上的，再 evaluate 一次会把它覆盖掉
      final title = result.stringResult;
      // 脚本可能调用 java.putVolume，回读一次拿到卷名
      final volume = engine.evaluate('String(lastVolumeTitle)');
      final volumeTitle = volume.isError ? '' : volume.stringResult;
      if (volumeTitle.isNotEmpty) _lastVolumeTitle = volumeTitle;
      return title;
    } catch (e) {
      AppLog().put('TXT目录规则净化脚本出错，按原文处理\n$e');
      return content;
    }
  }

  /// 使用流式读取，逐块解析章节标题
  /// 返回 (章节列表, 总字数)
  ///
  /// [ruleParts]：第 0 段是目录正则，第 1 段是标题净化脚本（可缺省）。
  /// 对应上游 `analyze(book.tocUrl.split(spaceChars, limit = 2))`。
  Future<(List<BookChapter>, int)> _analyze(List<String> ruleParts) async {
    final ruleStr = ruleParts.isNotEmpty ? ruleParts[0] : '';
    final jsStr = ruleParts.length > 1 ? ruleParts[1] : '';
    final pattern = ruleStr.isEmpty
        ? null
        : JavaRegex.tryCompile(ruleStr, multiLine: true);
    if (pattern == null || pattern.pattern.isEmpty) {
      return _analyzeNoRule();
    }
    _lastVolumeTitle = '';

    final toc = <BookChapter>[];
    var bookWordCount = 0;

    final file = File(_book.bookUrl);
    final raf = await file.open();
    try {
      var blockContent = '';
      // 加载章节
      var curOffset = 0;
      // 读取的长度
      var length = 0;
      var lastChapterWordCount = 0;
      final buffer = Uint8List(_bufferSize);
      // UTF-8 BOM 由下面按 3 字节跳过；UTF-16/32 的 codec 会自行 strip BOM，
      // 不能再按 3 字节跳过（奇数偏移会让整个 UTF-16 字节流错位）。
      final charsetName = _charset.name.toLowerCase();
      final isWideCharset = charsetName.contains('utf-16') ||
          charsetName.contains('utf-32') ||
          charsetName.contains('utf16') ||
          charsetName.contains('utf32');
      var bufferStart = isWideCharset ? 0 : 3;

      // 读取前3字节检测 UTF-8 BOM
      final bomRead = await raf.readInto(buffer, 0, 3);
      if (!isWideCharset &&
          bomRead >= 3 &&
          Utf8BomUtils.hasUTF8BOM(Uint8List.sublistView(buffer, 0, 3))) {
        bufferStart = 0;
        curOffset = 3;
      } else if (isWideCharset && bomRead > 0) {
        // 上面读了 3 字节做探测，wide charset 要从头重读让 codec 自己 strip BOM
        await raf.setPosition(0);
      }

      // 获取文件中的数据到buffer，直到没有数据为止
      while (true) {
        final readResult = await raf.readInto(
          buffer,
          bufferStart,
          _bufferSize - bufferStart,
        );
        length = readResult;
        if (length <= 0) break;

        var end = bufferStart + length;
        if (end == _bufferSize) {
          // 缓冲区满时，从末尾向前查找换行符作为截断点
          for (int i = bufferStart + length - 1; i >= 0; i--) {
            if (buffer[i] == _blank) {
              end = i;
              break;
            }
          }
        }

        // 将数据转换成String，不能超过length
        blockContent = _decodeBytes(
          Uint8List.sublistView(buffer, 0, end),
          _charset,
        );

        // 将剩余数据移到缓冲区开头（对应原项目 buffer.copyInto）
        final remaining = bufferStart + length - end;
        for (int i = 0; i < remaining; i++) {
          buffer[i] = buffer[end + i];
        }
        bufferStart = remaining;
        length = end;

        // 当前Block下已使用的String的指针
        var seekPos = 0;

        // 进行正则匹配
        final matcher = pattern.allMatches(blockContent).toList();
        var matchIndex = 0;

        // 如果存在相应章节
        while (matchIndex < matcher.length) {
          final match = matcher[matchIndex];
          final chapterStart = match.start;
          // 获取章节内容
          final chapterContent = blockContent.substring(seekPos, chapterStart);
          // 计算章节内容的字节长度（对应原项目 chapterContent.toByteArray(charset).size）
          final chapterLength = _stringToByteLength(chapterContent, _charset);
          final lastStart = toc.isNotEmpty ? (toc.last.start ?? 0) : curOffset;

          if (_book.getSplitLongChapter() &&
              curOffset + chapterLength - lastStart > _maxLengthWithToc) {
            // 章节字数太多进行拆分（对应原项目 Line 196-213）
            final lastCh = toc.lastOrNull;
            if (lastCh != null) {
              lastCh.end = lastCh.start;
              lastCh.tag = null;
            }
            final lastTitle = toc.lastOrNull?.title ?? '';
            final lastTitleLength = _stringToByteLength(lastTitle, _charset);
            final splitResult = await _analyzeNoRule(
              fileStart: lastStart + lastTitleLength,
              fileEnd: curOffset + chapterLength,
            );
            final chapters = splitResult.$1;
            final wordCount = splitResult.$2;
            if (lastTitle.isNotEmpty) {
              for (int i = 0; i < chapters.length; i++) {
                chapters[i].title = '$lastTitle(${i + 1})';
              }
            }
            toc.addAll(chapters);
            bookWordCount += wordCount;

            // 创建当前章节（标题先过净化脚本；返回空表示不是标题，跳过该匹配）
            final splitTitle = _replaceTocTitle(
              match.group(0) ?? '',
              jsStr,
              toc,
              prevTitle: lastTitle,
              prevLength: chapterContent.length,
            );
            if (splitTitle.isEmpty) {
              matchIndex++;
              continue;
            }
            final curChapter = BookChapter();
            curChapter.title = splitTitle;
            curChapter.start = curOffset + chapterLength;
            curChapter.end = curChapter.start;
            toc.add(curChapter);
            lastChapterWordCount = 0;
          } else if (seekPos == 0 && chapterStart != 0) {
            // seekPos == 0 && chapterStart != 0 表示当前block处前面有一段内容
            // 第一种情况一定是序章，第二种情况是上一个章节的内容
            if (toc.isEmpty) {
              // 如果当前没有章节，那么就是序章（对应原项目 Line 226-247）
              if (chapterContent.trim().isNotEmpty) {
                // 序章标题同样过脚本；脚本把它处理成空串时不要序章
                final prefaceTitle = _replaceTocTitle(
                  AppI18n.t('preface'),
                  jsStr,
                  toc,
                );
                if (prefaceTitle.isNotEmpty) {
                  final qyChapter = BookChapter();
                  qyChapter.title = prefaceTitle;
                  qyChapter.start = curOffset;
                  qyChapter.end = curOffset + chapterLength;
                  qyChapter.wordCount = StringUtils.wordCountFormat(
                    chapterContent.length,
                  );
                  toc.add(qyChapter);
                }
                _book.intro = chapterContent.length <= 500
                    ? chapterContent
                    : chapterContent.substring(0, 500);
              }
              // 创建当前章节
              final prefaceChapterTitle = _replaceTocTitle(
                match.group(0) ?? '',
                jsStr,
                toc,
              );
              if (prefaceChapterTitle.isEmpty) {
                matchIndex++;
                continue;
              }
              final curChapter = BookChapter();
              curChapter.title = prefaceChapterTitle;
              curChapter.start = curOffset + chapterLength;
              curChapter.end = curChapter.start;
              toc.add(curChapter);
            } else {
              // 否则就block分割之后，上一个章节的剩余内容（对应原项目 Line 248-264）
              final lastChapter = toc.last;
              final blockTitle = _replaceTocTitle(
                match.group(0) ?? '',
                jsStr,
                toc,
                prevTitle: lastChapter.title,
                prevLength: chapterContent.length,
              );
              if (blockTitle.isEmpty) {
                matchIndex++;
                continue;
              }
              // isVolume标记：章节内容中标题之后的内容为空
              lastChapter.isVolume = _substringAfter(
                chapterContent,
                lastChapter.title,
              ).trim().isEmpty;
              // 将当前段落添加到上一章
              lastChapter.end = (lastChapter.end ?? 0) + chapterLength;
              lastChapterWordCount += chapterContent.length;
              lastChapter.wordCount = StringUtils.wordCountFormat(
                lastChapterWordCount,
              );
              // 创建当前章节
              final curChapter = BookChapter();
              curChapter.title = blockTitle;
              curChapter.start = lastChapter.end;
              curChapter.end = curChapter.start;
              toc.add(curChapter);
            }
            bookWordCount += chapterContent.length;
            lastChapterWordCount = 0;
          } else {
            if (toc.isNotEmpty) {
              // 获取上一章节（对应原项目 Line 268-282）
              final lastChapter = toc.last;
              final midTitle = _replaceTocTitle(
                match.group(0) ?? '',
                jsStr,
                toc,
                prevTitle: lastChapter.title,
                prevLength: chapterContent.length,
              );
              if (midTitle.isEmpty) {
                matchIndex++;
                continue;
              }
              // isVolume标记：章节内容中标题之后的内容为空
              lastChapter.isVolume = _substringAfter(
                chapterContent,
                lastChapter.title,
              ).trim().isEmpty;
              lastChapter.end = (lastChapter.start ?? 0) + chapterLength;
              lastChapter.wordCount = StringUtils.wordCountFormat(
                chapterContent.length,
              );
              // 创建当前章节
              final curChapter = BookChapter();
              curChapter.title = midTitle;
              curChapter.start = lastChapter.end;
              curChapter.end = curChapter.start;
              toc.add(curChapter);
            } else {
              // 如果章节不存在则创建章节（对应原项目 Line 283-291）
              final headTitle = _replaceTocTitle(
                match.group(0) ?? '',
                jsStr,
                toc,
              );
              if (headTitle.isEmpty) {
                matchIndex++;
                continue;
              }
              final curChapter = BookChapter();
              curChapter.title = headTitle;
              curChapter.start = curOffset;
              curChapter.end = curOffset;
              curChapter.wordCount = StringUtils.wordCountFormat(
                chapterContent.length,
              );
              toc.add(curChapter);
            }
            bookWordCount += chapterContent.length;
            lastChapterWordCount = 0;
          }

          // 设置指针偏移
          seekPos += chapterContent.length;
          matchIndex++;
        }

        final wordCount = blockContent.length - seekPos;
        bookWordCount += wordCount;
        lastChapterWordCount += wordCount;
        // block的偏移点
        curOffset += length;
        // 设置上一章的结尾
        final lastCh = toc.lastOrNull;
        if (lastCh != null) {
          lastCh.end = curOffset;
          lastCh.wordCount = StringUtils.wordCountFormat(lastChapterWordCount);
        }
      }

      // 处理最后一个章节的长章节拆分（对应原项目 Line 309-325）
      // 原项目中 analyze(start, end) 会重新打开 InputStream
      // 这里先关闭当前 raf，再调用 _analyzeNoRule 重新打开文件
      final lastChapter = toc.lastOrNull;
      if (lastChapter != null &&
          _book.getSplitLongChapter() &&
          (lastChapter.end ?? 0) - (lastChapter.start ?? 0) >
              _maxLengthWithToc) {
        final end = lastChapter.end!;
        lastChapter.end = lastChapter.start;
        lastChapter.tag = null;
        final lastTitle = lastChapter.title;
        final lastTitleLength = _stringToByteLength(lastTitle, _charset);
        // 关闭当前 raf 后重新打开文件进行拆分
        await raf.close();
        final splitResult = await _analyzeNoRule(
          fileStart: lastChapter.start! + lastTitleLength,
          fileEnd: end,
        );
        final chapters = splitResult.$1;
        for (int i = 0; i < chapters.length; i++) {
          chapters[i].title = '$lastTitle(${i + 1})';
        }
        toc.addAll(chapters);
        // raf 已关闭，直接返回
        return (toc, bookWordCount);
      }
    } finally {
      await raf.close();
    }

    return (toc, bookWordCount);
  }

  /// 无规则拆分目录（对应原项目 analyze(fileStart, fileEnd)）
  ///
  /// 使用流式读取，查找换行符作为分割点
  /// 返回 (章节列表, 总字数)
  Future<(List<BookChapter>, int)> _analyzeNoRule({
    int fileStart = 0,
    int fileEnd = 0x7FFFFFFFFFFFFFFF, // Long.MAX_VALUE 近似
  }) async {
    final toc = <BookChapter>[];
    var bookWordCount = 0;

    final file = File(_book.bookUrl);
    final raf = await file.open();
    try {
      // 章节标题模板在循环外解析一次。
      // 原先在循环里逐章调用 AppI18n.tFormat，对一本数千章的书意味着
      // 数千次 Map 查找；改为循环内直接套用同一模板。
      final chapterTitleTemplate = AppI18n.t('chapter_with_pos');
      String buildChapterTitle(int block, int pos) =>
          AppI18n.format(chapterTitleTemplate, [block, pos]);

      // block的个数
      var blockPos = 0;
      // 加载章节
      var curOffset = 0;
      var chapterPos = 0;
      // 读取的长度
      var length = 0;
      var lastChapterWordCount = 0;
      final buffer = Uint8List(_bufferSize);
      var bufferStart = 3;

      if (fileStart == 0) {
        // 从文件开头读取，检测BOM
        final bomRead = await raf.readInto(buffer, 0, 3);
        if (bomRead >= 3 &&
            Utf8BomUtils.hasUTF8BOM(Uint8List.sublistView(buffer, 0, 3))) {
          bufferStart = 0;
          curOffset = 3;
        }
      } else {
        // 从指定位置开始读取
        await raf.setPosition(fileStart);
        curOffset = fileStart;
        bufferStart = 0;
      }

      // 获取文件中的数据到buffer，直到没有数据为止
      while (fileEnd - curOffset - bufferStart > 0) {
        final readLen =
            (_bufferSize - bufferStart) < (fileEnd - curOffset - bufferStart)
            ? (_bufferSize - bufferStart)
            : (fileEnd - curOffset - bufferStart);
        final readResult = await raf.readInto(buffer, bufferStart, readLen);
        length = readResult;
        if (length <= 0) break;

        blockPos++;
        // 章节在buffer的偏移量
        var chapterOffset = 0;
        // 当前剩余可分配的长度
        length += bufferStart;
        var strLength = length;
        // 分章的位置
        chapterPos = 0;

        while (strLength > 0) {
          chapterPos++;
          // 是否长度超过一章
          if (strLength > _maxLengthWithNoToc) {
            // 在buffer中一章的终止点
            var end = length;
            // 寻找换行符作为终止点（对应原项目 for (i in chapterOffset + maxLengthWithNoToc until length)）
            for (int i = chapterOffset + _maxLengthWithNoToc; i < length; i++) {
              if (buffer[i] == _blank) {
                end = i;
                break;
              }
            }
            final content = _decodeBytes(
              Uint8List.sublistView(buffer, chapterOffset, end),
              _charset,
            );
            bookWordCount += content.length;
            lastChapterWordCount = content.length;
            final chapter = BookChapter();
            chapter.title = buildChapterTitle(blockPos, chapterPos);
            chapter.start = toc.isNotEmpty
                ? (toc.last.end ?? curOffset)
                : curOffset;
            chapter.end = chapter.start! + (end - chapterOffset);
            chapter.wordCount = StringUtils.wordCountFormat(content.length);
            toc.add(chapter);
            // 减去已经被分配的长度
            strLength -= (end - chapterOffset);
            // 设置偏移的位置
            chapterOffset = end;
          } else {
            // 剩余内容不足一章，移到缓冲区开头
            for (int i = 0; i < strLength; i++) {
              buffer[i] = buffer[length - strLength + i];
            }
            length -= strLength;
            bufferStart = strLength;
            strLength = 0;
          }
        }
        // block的偏移点
        curOffset += length;
      }

      // 设置结尾章节（对应原项目 Line 413-428）
      final content = _decodeBytes(
        Uint8List.sublistView(buffer, 0, bufferStart),
        _charset,
      );
      bookWordCount += content.length;
      if (bufferStart > 100 || toc.isEmpty) {
        final chapter = BookChapter();
        chapter.title = buildChapterTitle(blockPos, chapterPos);
        chapter.start = toc.isNotEmpty
            ? (toc.last.end ?? curOffset)
            : curOffset;
        chapter.end = chapter.start! + bufferStart;
        chapter.wordCount = StringUtils.wordCountFormat(content.length);
        toc.add(chapter);
      } else {
        final wordCount = lastChapterWordCount + content.length;
        final lastCh = toc.lastOrNull;
        if (lastCh != null) {
          lastCh.end = (lastCh.end ?? 0) + bufferStart;
          lastCh.wordCount = StringUtils.wordCountFormat(wordCount);
        }
      }
    } finally {
      await raf.close();
    }

    return (toc, bookWordCount);
  }

  /// 获取合适的目录规则（对应原项目 `TextFile.getTocRule`）
  ///
  /// 评分规则与上游一致：逐条规则扫描前 512KB，只有「间隔超过 1000 字」的匹配
  /// 才算章节；不足 100 字的一般是被误判成章节的卷名，累计到 `numE`。
  /// 章节数要满足 `csNum >= numE * 3` 才算有效，且比当前最优多 2 个以上才替换，
  /// 命中 70 个以上直接提前结束（说明这条规则基本可用）。
  ///
  /// 带净化脚本的规则会先跑一遍脚本——脚本返回空串的匹配不算章节，
  /// 否则「章节标题 + 正文里出现的同样格式」会被一起算进去，规则选择会偏。
  Future<TxtTocRule?> _getTocRule(String content) async {
    final rules = await _getTocRules();
    var maxNum = -1;
    TxtTocRule? result;

    for (final tocRule in rules) {
      // 原项目: tocRule.rule.toPattern(Pattern.MULTILINE)
      final pattern = JavaRegex.tryCompile(tocRule.rule, multiLine: true);
      if (pattern == null) {
        // 对应原项目 catch (e: PatternSyntaxException) { continue }
        continue;
      }

      final matches = pattern.allMatches(content).toList();
      var start = 0;
      var csNum = 0;
      var numE = 0;
      String? lastTitle;
      for (final match in matches) {
        final contentLength = match.start - start;
        if (start == 0 || contentLength > 1000) {
          final title = _replaceTocTitle(
            match.group(0) ?? '',
            tocRule.replacement,
            const <BookChapter>[],
            prevTitle: lastTitle,
            prevLength: contentLength,
          );
          if (title.isNotEmpty) {
            lastTitle = title;
            csNum++;
          }
          start = match.end;
        } else if (contentLength < 100) {
          numE++;
        }
      }
      if (csNum >= numE * 3 && csNum > maxNum + _overRuleCount) {
        maxNum = csNum;
        result = tocRule;
        // 能切出 70 章说明这条规则基本可用，不必再看后面的
        if (maxNum > 70) break;
      }
    }

    return result;
  }

  /// 获取启用的目录规则（对应原项目 TextFile.getTocRules Line 467-477）
  Future<List<TxtTocRule>> _getTocRules() async {
    var rules = await appDb.txtTocRuleDao.enabled;
    final count = await appDb.txtTocRuleDao.count;
    if (count == 0) {
      final defaultRules = await DefaultData.txtTocRules;
      await appDb.txtTocRuleDao.insertTxtTocRule(ruleList: defaultRules);
      rules = defaultRules.where((it) => it.enable).toList();
    }
    return rules;
  }

  /// 解码字节数据为字符串
  static String _decodeBytes(Uint8List bytes, Encoding charset) {
    try {
      // 按编码名分派：`AppCharset` 对 UTF-16/32 LE 返回的是自定义 codec，
      // 用 `charset == utf16` 身份比较会漏掉它，错走 utf8 分支导致整本乱码。
      final name = charset.name.toLowerCase();
      if (charset == gbk) {
        return gbk.decode(bytes);
      } else if (name.contains('utf-16') || name.contains('utf16')) {
        return charset.decode(bytes);
      } else if (name.contains('utf-32') || name.contains('utf32')) {
        return charset.decode(bytes);
      } else {
        return utf8.decode(bytes, allowMalformed: true);
      }
    } catch (e) {
      // 解码失败时尝试 utf8
      try {
        return utf8.decode(bytes, allowMalformed: true);
      } catch (e2) {
        return '';
      }
    }
  }

  /// 计算字符串在指定编码下的字节长度（对应原项目 content.toByteArray(charset).size）
  int _stringToByteLength(String content, Encoding charset) {
    try {
      final name = charset.name.toLowerCase();
      if (charset == gbk) {
        return gbk.encode(content).length;
      } else if (name.contains('utf-16') || name.contains('utf16')) {
        // charset 包默认按大端且不写 BOM；长度与小端一致，按名字分派
        // 避免编码名不同（UTF-16LE / utf-16）时误走 utf8 分支
        return (utf16.encoder as Utf16Encoder)
            .encodeUtf16Be(content, false)
            .length;
      } else if (name.contains('utf-32') || name.contains('utf32')) {
        return (utf32.encoder as Utf32Encoder)
            .encodeUtf32Be(content, false)
            .length;
      } else {
        return utf8.encode(content).length;
      }
    } catch (e) {
      return utf8.encode(content).length;
    }
  }

  /// 对应原项目 Kotlin 的 substringAfter
  /// 返回在 [delimiter] 之后的部分，如果未找到则返回原字符串
  static String _substringAfter(String str, String delimiter) {
    final index = str.indexOf(delimiter);
    if (index == -1) return str;
    return str.substring(index + delimiter.length);
  }

  /// 根据标题查找内容（回退方案，当章节没有位置信息时使用）
  Future<String?> _findContentByTitle(File file, String title) async {
    try {
      final bytes = await file.readAsBytes();
      final content = _decodeBytes(bytes, _charset);

      final lines = content.split('\n');
      bool found = false;
      final contentLines = <String>[];

      for (final line in lines) {
        if (line.contains(title)) {
          found = true;
          continue;
        }
        if (found) {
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
