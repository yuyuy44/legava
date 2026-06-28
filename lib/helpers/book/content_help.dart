/// 内容帮助类 - 对应原项目 io.legado.app.help.book.ContentHelp
///
/// 负责章节内容的重新分段和排版优化
///
/// 完整实现原项目的 reSegment 算法（630行 Kotlin 代码）
library;

import 'dart:math';

/// 内容帮助类（单例）
class ContentHelp {
  static final ContentHelp _instance = ContentHelp._internal();
  factory ContentHelp() => _instance;
  ContentHelp._internal();

  /// 共享的随机数生成器（对应原项目 Math.random() 的全局共享实例）
  static final Random _random = Random();

  // ==================== 常量定义（严格对齐原项目第 608-625 行）====================

  /// 句子结尾的标点。因为引号可能存在误判，不包含引号。（原项目第 609-610 行）
  static const String markSentencesEnd = '？。！?!~';
  static const String markSentencesEndP = '.？。！?!~';

  /// 句中标点，由于某些网站常把"，"写为"."，故英文句点按照句中标点判断（原项目第 613 行）
  static const String markSentencesMid = '.，、,—…';
  static const String markSentencesSay = '问说喊唱叫骂道着答';

  /// xxx说：""的冒号（原项目第 617 行）
  static const String markQuotationBefore = '，：,:';

  /// 引号（原项目第 620-621 行）
  /// 注意：Dart 中使用双引号字符串，需要转义
  static const String markQuotation = '"\u201c\u201d'; // " ""
  static const String markQuotationRight = '"\u201d'; // " "

  /// 段落对话正则（原项目第 622 行）
  /// 匹配以引号开头和结尾的段落
  static final RegExp paragraphDialog = RegExp(
    r'^["\u201c\u201d][^"\u201c\u201d]+["\u201c\u201d]$',
  );

  /// 限制字典的长度（原项目第 625 行）
  static const int wordMaxLength = 16;

  /// Unicode \p{P} 标点类别字符集（对应原项目 \p{P}）
  ///
  /// 原项目使用 Java 的 \p{P}（Unicode 标点类别）提取字典，
  /// Dart 不支持 \p{P}，手动定义与 Unicode \p{P} 类别对齐的标点字符集。
  /// 包含：
  /// - ASCII 标点（对应 \p{Punct}）
  /// - 中文标点：逗号、句号、分号、冒号、问号、感叹号
  /// - 中文引号（左右双引号、左右单引号）
  /// - 中文括号（圆括号、方括号、花括号、角括号、黑括号、白色括号等）
  /// - 中文破折号、省略号、间隔号等
  /// - 其他 Unicode 标点（连接符、短横线等）
  static const String markPunctuation =
      // ASCII 标点（\p{Punct}）
      '!"#\$%&\'()*+,-./:;<=>?@[\\]^_`{|}~'
      // 中文逗号、句号、顿号、分号、冒号
      '，。、；：'
      // 中文问号、感叹号
      '？！'
      // 中文引号（左右双引号、左右单引号）
      '\u201c\u201d\u2018\u2019'
      // 中文括号（圆括号、方括号、花括号、六角括号）
      '（）［］｛｝〔〕〖〗'
      // 中文角括号、黑括号、白色括号
      '〈〉《》「」『』【】'
      // 中文破折号、省略号、间隔号、连接号
      '—–―…·・〜～〃'
      // 其他 Unicode 标点（连接符、特殊符号等）
      '‿⁀⁔';

  // ==================== 性能优化：缓存常用正则表达式 ====================

  /// 缓存：HTML 实体 &quot;
  static final RegExp _regexHtmlQuot = RegExp(r'&quot;');

  /// 缓存：冒号后跟引号
  static final RegExp _regexColonQuote = RegExp(
    "[:：]['\"\\u2018\\u201c\\u201d]+",
  );

  /// 缓存：连续引号
  static final RegExp _regexContinuousQuotes = RegExp(
    '["\\u201d\\u201c]+\\s*["\\u201d\\u201c][\\s"\\u201d\\u201c]*',
  );

  /// 缓存：换行符和空白
  static final RegExp _regexNewlineSpace = RegExp(r'\n(\s*)');

  /// 缓存：单个 Unicode 3000 空格
  static final RegExp _regexSingleUnicodeSpace = RegExp(r'[\u3000\s]');

  /// 缓存：连续 Unicode 3000 空格与空白（reSegment 段落内去空格用）
  static final RegExp _regexUnicodeSpaces = RegExp(r'[\u3000\s]+');

  /// 缓存：预分段 - 连续引号
  static final RegExp _regexPresegQuotes = RegExp(
    '["\\u201d\\u201c]+\\s*["\\u201d\\u201c]+',
  );

  /// 缓存：预分段 - 引号+句末标点+引号
  static final RegExp _regexPresegQuoteEnd = RegExp(
    '["\\u201d\\u201c]+([？。！?!~])["\\u201d\\u201c]+',
  );

  /// 缓存：预分段 - 引号+句末标点+非引号
  static final RegExp _regexPresegQuoteEndChar = RegExp(
    '["\\u201d\\u201c]+([？。！?!~])([^"\\u201d\\u201c])',
  );

  /// 缓存：预分段 - 说话动词+句号
  static final RegExp _regexSpeakPeriod = RegExp('([问说喊唱叫骂道着答])[\\.。]');

  /// 缓存：后处理 - 头部空格
  static final RegExp _regexLeadingSpace = RegExp(r'^\s+');

  /// 缓存：首尾空白（_trimWhitespace 用）
  static final RegExp _regexTrimWhitespace = RegExp(r'^\s+|\s+$');

  /// 缓存：后处理 - 连续引号和空白
  static final RegExp _regexPostQuotes = RegExp(
    '\\s*["\\u201d\\u201c]+\\s*["\\u201d\\u201c][\\s"\\u201d\\u201c]*',
  );

  /// 缓存：后处理 - 冒号+引号+空白
  static final RegExp _regexPostColon = RegExp(r'[:：][”“"\s]+');

  /// 缓存：后处理 - 换行+引号+内容+标点+引号+内容
  static final RegExp _regexPostNewlineQuote = RegExp(
    '\\n["\\u201c\\u201d]([^\\n"\\u201c\\u201d]+)([,:，：]["\\u201d\\u201c])([^\\n"\\u201c\\u201d]+)',
  );

  /// 缓存：后处理 - 换行+空白
  static final RegExp _regexPostNewline = RegExp(r'\n(\s*)');

  /// 缓存：字典提取 - 引号包围的非标点内容
  /// 对应原项目 \p{P}（Unicode 标点类别），Dart 不支持 \p{P}，
  /// 使用手动定义的 markPunctuation 字符集替代
  ///
  /// 使用 RegExp.escape 转义正则特殊字符，并额外转义 '-'（RegExp.escape 不转义 '-'）
  static final RegExp _regexDictPattern = RegExp(
    '(?<=["\'\u201c\u201d])([^\\n${RegExp.escape(markPunctuation).replaceAll('-', '\\-')}]{1,$wordMaxLength})(?=["\'\u201c\u201d])',
  );

  // ==================== 公共方法（原项目第 17-73 行）====================

  /// 段落重排算法入口。把整篇内容输入，连接错误的分段，再把每个段落调用其他方法重新切分
  ///
  /// [content] 正文
  /// [chapterName] 标题
  ///
  /// 返回重新分段后的内容
  static String reSegment(String content, String chapterName) {
    var content1 = content;
    final dict = _makeDict(content1);

    // 预处理：替换 HTML 实体、统一引号格式（使用缓存的正则表达式）
    var p = content1
        .replaceAll(_regexHtmlQuot, '\u201c')
        .replaceAll(_regexColonQuote, ':\u201c')
        .replaceAll(_regexContinuousQuotes, '\u201d\n\u201c')
        .split(_regexNewlineSpace);

    // 初始化 StringBuffer 的长度，在原 content 的长度基础上做冗余
    var buffer = StringBuffer();
    // 章节的文本格式为章节标题-空行-首段，所以处理段落时需要略过第一行文本。
    buffer.write('  ');
    if (_trimWhitespace(chapterName) != _trimWhitespace(p[0])) {
      // 去除段落内空格。unicode 3000 象形字间隔（中日韩符号和标点），不包含在\s内
      buffer.write(p[0].replaceAll(_regexUnicodeSpaces, ''));
    }

    // 如果原文存在分段错误，需要把段落重新黏合
    for (var i = 1; i < p.length; i++) {
      final lastChar = buffer.toString().isEmpty
          ? ''
          : buffer.toString()[buffer.toString().length - 1];
      final secondLastChar = buffer.toString().length < 2
          ? ''
          : buffer.toString()[buffer.toString().length - 2];

      if (_match(markSentencesEnd, lastChar) ||
          (_match(markQuotationRight, lastChar) &&
              _match(markSentencesEnd, secondLastChar))) {
        buffer.write('\n');
      }
      // 段落开头以外的地方不应该有空格
      // 去除段落内空格。unicode 3000 象形字间隔（中日韩符号和标点），不包含在\s内
      buffer.write(p[i].replaceAll(_regexSingleUnicodeSpace, ''));
    }

    // 预分段预处理（使用缓存的正则表达式）
    // ”“处理为”\n“。
    // ”。“处理为”。\n“。不考虑"？" "！"的情况。
    // ”。xxx处理为 ”。\n xxx
    final p2 = buffer
        .toString()
        .replaceAll(_regexPresegQuotes, '\u201d\n\u201c')
        .replaceAllMapped(_regexPresegQuoteEnd, (m) => '\u201d${m[1]}\n\u201c')
        .replaceAllMapped(_regexPresegQuoteEndChar, (m) => '\u201d${m[1]}\n${m[2]}')
        .replaceAllMapped(_regexSpeakPeriod, (m) => '${m[1]}。\n')
        .split('\n');

    buffer = StringBuffer();
    for (final s in p2) {
      buffer.write('\n');
      buffer.write(_findNewLines(s, dict));
    }

    buffer = _reduceLength(buffer);

    content1 = buffer
        .toString()
        // 处理章节头部空格和换行（使用缓存的正则表达式）
        .replaceFirst(_regexLeadingSpace, '')
        .replaceAll(_regexPostQuotes, '\u201d\n\u201c')
        .replaceAll(_regexPostColon, ':\u201c')
        .replaceAllMapped(_regexPostNewlineQuote, (m) => '\n${m[1]}:\u201c${m[3]}')
        .replaceAll(_regexPostNewline, '\n');

    return content1;
  }

  // ==================== 私有方法 ====================

  /// 强制切分，减少段落内的句子（原项目第 84-112 行）
  /// 如果连续2对引号的段落没有提示语，进入对话模式。最后一对引号后强制切分段落
  /// 如果引号内的内容长于5句，可能引号状态有误，随机分段
  /// 如果引号外的内容长于3句，随机分段
  static StringBuffer _reduceLength(StringBuffer str) {
    final p = str.toString().split('\n');
    final l = p.length;
    final b = List<bool>.filled(l, false);

    for (var i = 0; i < l; i++) {
      b[i] = paragraphDialog.hasMatch(p[i]);
    }

    var dialogue = 0;
    for (var i = 0; i < l; i++) {
      if (b[i]) {
        if (dialogue < 0) {
          dialogue = 1;
        } else if (dialogue < 2) {
          dialogue++;
        }
      } else {
        if (dialogue > 1) {
          p[i] = _splitQuote(p[i]);
          dialogue--;
        } else if (dialogue > 0 && i < l - 2) {
          if (b[i + 1]) {
            p[i] = _splitQuote(p[i]);
          }
        }
      }
    }

    final string = StringBuffer();
    for (var i = 0; i < l; i++) {
      string.write('\n');
      string.write(p[i]);
    }

    return string;
  }

  /// 强制切分进入对话模式后，未构成 "xxx" 形式的段落（原项目第 115-132 行）
  static String _splitQuote(String str) {
    final length = str.length;
    if (length < 3) return str;

    if (_match(markQuotation, str[0])) {
      final i = _seekIndex(str, markQuotation, 1, length - 2, true) + 1;
      if (i > 1) {
        if (!_match(markQuotationBefore, str[i - 1])) {
          return '${str.substring(0, i)}\n${str.substring(i)}';
        }
      }
    } else if (_match(markQuotation, str[length - 1])) {
      final i =
          length - 1 - _seekIndex(str, markQuotation, 1, length - 2, false);
      if (i > 1) {
        if (!_match(markQuotationBefore, str[i - 1])) {
          return '${str.substring(0, i)}\n${str.substring(i)}';
        }
      }
    }

    return str;
  }

  /// 计算随机插入换行符的位置（原项目第 142-168 行）
  /// [str] 字符串
  /// [offset] 传回的结果需要叠加的偏移量
  /// [min] 最低几个句子，随机插入换行
  /// [gain] 倍率。每个句子插入换行的数学期望 = 1 / gain , gain越大越不容易插入换行
  /// [trigger] 触发阈值
  static List<int> _forceSplit(
    String str,
    int offset,
    int min,
    int gain,
    int trigger,
  ) {
    final result = <int>[];
    final arrayEnd = _seekIndexes(
      str,
      markSentencesEndP,
      0,
      str.length - 2,
      true,
    );
    final arrayMid = _seekIndexes(
      str,
      markSentencesMid,
      0,
      str.length - 2,
      true,
    );

    if (arrayEnd.length < trigger && arrayMid.length < trigger * 3) {
      return result;
    }

    var j = 0;
    var i = min;
    while (i < arrayEnd.length) {
      var k = 0;
      while (j < arrayMid.length) {
        if (arrayMid[j] < arrayEnd[i]) k++;
        j++;
      }
      if (_random.nextDouble() * gain < 0.8 + k / 2.5) {
        result.add(arrayEnd[i] + offset);
        i = max(i + min, i);
      }
      i++;
    }

    return result;
  }

  /// 对内容重新划分段落。输入参数str已经使用换行符预分割（原项目第 171-472 行）
  static String _findNewLines(String str, List<String> dict) {
    // 将字符串转换为字符列表，支持可变操作
    final chars = str.split('');

    // 标记string中每个引号的位置。特别的，用引号进行列举时视为只有一对引号。
    // 如："锅"、"碗"视为"锅、碗"，从而避免误断句。
    final arrayQuote = <int>[];

    // 标记插入换行符的位置，int为插入位置（str的char下标）
    var insN = <int>[];

    // mod[i]标记str的每一段处于引号内还是引号外。
    // 范围： str.substring( array_quote[i], array_quote[i+1] )的状态。
    // 长度：array_quote.length
    // 0未知，正数引号内，负数引号外。
    // 如果相邻的两个标记都为+1，那么需要增加1个引号。
    // 引号内不进行断句
    final mod = List<int>.filled(chars.length, 0);
    var waitClose = false;

    for (var i = 0; i < chars.length; i++) {
      final c = chars[i];
      if (_match(markQuotation, c)) {
        final size = arrayQuote.length;

        // 把"xxx"、"yy"合并为"xxx_yy"进行处理
        if (size > 0) {
          final quotePre = arrayQuote[size - 1];
          if (i - quotePre == 2) {
            var remove = false;
            if (waitClose) {
              if (_match(',，、/', chars[i - 1])) {
                // 考虑出现"和"这种特殊情况
                remove = true;
              }
            } else if (_match(',，、/和与或', chars[i - 1])) {
              remove = true;
            }
            if (remove) {
              // 对应原项目: 合并引号，不删除分隔符，仅规范化引号字符方向
              // 例如："锅"、"碗" → 规范化引号方向，移除中间引号标记，保留分隔符
              chars[i] = '\u201C'; // 规范化为左双引号 (对应原项目 string.setCharAt(i, '"'))
              chars[i - 2] = '\u201D'; // 规范化为右双引号 (对应原项目 string.setCharAt(i - 2, '"'))
              arrayQuote.removeAt(size - 1);
              mod[size - 1] = 1;
              mod[size] = -1;
              continue;
            }
          }
        }

        arrayQuote.add(i);

        // 为xxx："xxx"做标记
        if (i > 1) {
          // 当前发言的正引号的前一个字符
          final charB1 = chars[i - 1];
          // 上次发言的正引号的前一个字符
          var charB2 = '';

          if (_match(markQuotationBefore, charB1)) {
            // 如果不是第一处引号，寻找上一处断句，进行分段
            if (arrayQuote.length > 1) {
              final lastQuote = arrayQuote[arrayQuote.length - 2];
              var p = 0;

              if (charB1 == ',' || charB1 == '，') {
                if (arrayQuote.length > 2) {
                  p = arrayQuote[arrayQuote.length - 3];
                  if (p > 0) {
                    charB2 = str[p - 1];
                  }
                }
              }

              if (_match(
                markSentencesEndP,
                charB2.isNotEmpty ? charB2[0] : '',
              )) {
                insN.add(p - 1);
              } else if (!_match('的', charB2.isNotEmpty ? charB2[0] : '')) {
                final lastEnd = _seekLast(str, markSentencesEnd, i, lastQuote);
                if (lastEnd > 0) {
                  insN.add(lastEnd);
                } else {
                  insN.add(lastQuote);
                }
              }
            }

            waitClose = true;
            mod[size] = 1;
            if (size > 0) {
              mod[size - 1] = -1;
              if (size > 1) {
                mod[size - 2] = 1;
              }
            }
          } else if (waitClose) {
            waitClose = false;
            insN.add(i);
          }
        }
      }
    }

    final size = arrayQuote.length;

    // 标记循环状态，此位置前的引号是否已经配对
    var opend = false;
    if (size > 0) {
      // 第1次遍历array_quote，令其元素的值不为0
      for (var i = 0; i < size; i++) {
        if (mod[i] > 0) {
          opend = true;
        } else if (mod[i] < 0) {
          // 连续2个反引号表明存在冲突，强制把前一个设为正引号
          if (!opend) {
            if (i > 0) mod[i] = 3;
          }
          opend = false;
        } else {
          opend = !opend;
          if (opend) {
            mod[i] = 2;
          } else {
            mod[i] = -2;
          }
        }
      }

      // 修正，断尾必须封闭引号
      if (opend) {
        if (arrayQuote[size - 1] - chars.length > -3) {
          if (size > 1) mod[size - 2] = 4;
          // 0<=i<size,故无需判断size>=1
          mod[size - 1] = -4;
        } else if (!_match(markSentencesSay, chars[chars.length - 2])) {
          chars.add('\u201d');
        }
      }

      // 第2次循环，mod[i]由负变正时，前1字符如果是句末，需要插入换行
      var loop2Mod1 = -1; // 上一个引号跟随内容的状态
      var i = 0;
      var j = arrayQuote[0] - 1; // 当前引号前一字符的序号

      if (j < 0) {
        i = 1;
        loop2Mod1 = 0;
      }

      while (i < size) {
        j = arrayQuote[i] - 1;
        final loop2Mod2 = mod[i];
        if (loop2Mod1 < 0 && loop2Mod2 > 0) {
          if (_match(markSentencesEnd, chars[j])) {
            insN.add(j);
          }
        }
        loop2Mod1 = loop2Mod2;
        i++;
      }
    }

    // 第3次循环，匹配并插入换行。
    // "xxxx" xxxx。\n xxx"xxxx"
    // 未实现

    // 使用字典验证ins_n , 避免插入不必要的换行。
    // 由于目前没有插入、的列表，无法解决 "xx"、"xx""xx" 被插入换行的问题
    var currentStr = chars.join('');
    final insN1 = <int>[];
    for (final i in insN) {
      if (_match('"\'\u201d\u201c', currentStr[i])) {
        final start = _seekLast(
          str,
          '\'"\u201d\u201c',
          i - 1,
          i - wordMaxLength,
        );
        if (start > 0) {
          final word = str.substring(start + 1, i);
          if (dict.contains(word)) {
            // 引号内如果是字典词条，后方不插入换行符（前方不需要优化）
            continue;
          } else {
            if (_match('的地得', str[start])) {
              // xx的"xx"，后方不插入换行符（前方不需要优化）
              continue;
            }
          }
        }
      }
      insN1.add(i);
    }
    insN = insN1;

    // 随机在句末插入换行符
    insN = insN.toSet().toList();
    insN.sort();

    var subs = '';
    var j = 0;
    var progress = 0;
    var nextLine = -1;
    if (insN.isNotEmpty) nextLine = insN[j];
    var gain = 3;
    var min = 0;
    var trigger = 2;

    for (var i = 0; i < arrayQuote.length; i++) {
      final qutoe = arrayQuote[i];
      if (qutoe > 0) {
        gain = 4;
        min = 2;
        trigger = 4;
      } else {
        gain = 3;
        min = 0;
        trigger = 2;
      }

      // 把引号前的换行符与内容相间插入
      while (j < insN.length) {
        // 如果下一个换行符在当前引号前，那么需要此次处理
        if (nextLine >= qutoe) break;
        nextLine = insN[j];
        if (progress < nextLine) {
          subs = currentStr.substring(progress, nextLine);
          insN.addAll(_forceSplit(subs, progress, min, gain, trigger));
          progress = nextLine + 1;
        }
        j++;
      }
      if (progress < qutoe) {
        subs = currentStr.substring(progress, qutoe + 1);
        insN.addAll(_forceSplit(subs, progress, min, gain, trigger));
        progress = qutoe + 1;
      }
    }

    while (j < insN.length) {
      nextLine = insN[j];
      if (progress < nextLine) {
        subs = currentStr.substring(progress, nextLine);
        insN.addAll(_forceSplit(subs, progress, min, gain, trigger));
        progress = nextLine + 1;
      }
      j++;
    }

    if (progress < currentStr.length) {
      subs = currentStr.substring(progress, currentStr.length);
      insN.addAll(_forceSplit(subs, progress, min, gain, trigger));
    }

    // 根据段落状态修正引号方向、计算需要插入引号的位置
    // ins_quote跟随array_quote   ins_quote[i]!=0,则array_quote[i]的引号前需要前插入'"'
    // 对应原项目 ContentHelp.kt Line 405-422: string.setCharAt(p, '“'/'”')
    final insQuote = List<bool>.filled(size, false);
    opend = false;

    for (var i = 0; i < size; i++) {
      final p = arrayQuote[i];
      if (mod[i] > 0) {
        // 修正为左引号 “（U+201C）
        chars[p] = '\u201c';
        if (opend) insQuote[i] = true;
        opend = true;
      } else if (mod[i] < 0) {
        // 修正为右引号 ”（U+201D）
        chars[p] = '\u201d';
        opend = false;
      } else {
        opend = !opend;
        if (opend) {
          // 修正为左引号 “（U+201C）
          chars[p] = '\u201c';
        } else {
          // 修正为右引号 ”（U+201D）
          chars[p] = '\u201d';
        }
      }
    }

    // 引号方向修正后，重新计算 currentStr 以反映修正后的字符
    currentStr = chars.join('');

    insN = insN.toSet().toList();
    insN.sort();

    // 完成字符串拼接（从string复制、插入引号和换行
    // ins_quote 在引号前插入一个引号
    // ins_n 插入换行。数组的值表示插入换行符的位置
    final buffer = StringBuffer();
    j = 0;
    progress = 0;
    nextLine = -1;
    if (insN.isNotEmpty) nextLine = insN[j];

    for (var i = 0; i < arrayQuote.length; i++) {
      final quote = arrayQuote[i];

      // 把引号前的换行符与内容相间插入
      while (j < insN.length) {
        if (nextLine >= quote) break;
        nextLine = insN[j];
        buffer.write(currentStr.substring(progress, nextLine + 1));
        buffer.write('\n');
        progress = nextLine + 1;
        j++;
      }

      if (progress < quote) {
        buffer.write(currentStr.substring(progress, quote + 1));
        progress = quote + 1;
      }

      if (insQuote[i] && buffer.length > 2) {
        if (buffer.toString()[buffer.length - 1] == '\n') {
          buffer.write('\u201c');
        } else {
          buffer.write('\u201d\n');
        }
      }
    }

    while (j < insN.length) {
      nextLine = insN[j];
      if (progress <= nextLine) {
        buffer.write(currentStr.substring(progress, nextLine + 1));
        buffer.write('\n');
        progress = nextLine + 1;
      }
      j++;
    }

    if (progress < currentStr.length) {
      buffer.write(currentStr.substring(progress, currentStr.length));
    }

    return buffer.toString();
  }

  /// 从字符串提取引号包围,且不止出现一次的内容为字典（原项目第 480-500 行）
  static List<String> _makeDict(String str) {
    // 引号中间不包含任何标点
    // 原项目使用 \p{P}（Unicode 标点类别），Dart 不支持 \p{P}，
    // 使用手动定义的 markPunctuation 字符集替代（见 _regexDictPattern）
    final matcher = _regexDictPattern.allMatches(str);
    final cache = <String>[];
    final dict = <String>[];

    for (final match in matcher) {
      final word = match.group(0)!;
      if (cache.contains(word)) {
        if (!dict.contains(word)) dict.add(word);
      } else {
        cache.add(word);
      }
    }

    return dict;
  }

  /// 计算匹配到字典的每个字符的位置（原项目第 512-538 行）
  static List<int> _seekIndexes(
    String str,
    String key,
    int from,
    int to,
    bool inOrder,
  ) {
    final list = <int>[];
    if (str.length - from < 1) return list;

    var i = 0;
    if (from > 0) i = from;
    var t = str.length;
    if (to > 0) t = t < to ? t : to;

    while (i < t) {
      final c = inOrder ? str[i] : str[str.length - i - 1];
      if (key.contains(c)) {
        if (list.isNotEmpty && i - list.last == 1) {
          list[list.length - 1] = i;
        } else {
          list.add(i);
        }
      }
      i++;
    }

    return list;
  }

  /// 计算字符串最后出现与字典中字符匹配的位置（原项目第 549-564 行）
  static int _seekLast(String str, String key, int from, int to) {
    if (str.length - from < 1) return -1;

    var i = str.length - 1;
    if (from < i && i > 0) i = from;
    var t = 0;
    if (to > 0) t = to;

    while (i > t) {
      final c = str[i];
      if (key.contains(c)) {
        return i;
      }
      i--;
    }

    return -1;
  }

  /// 计算字符串与字典中字符的最短距离（原项目第 576-591 行）
  static int _seekIndex(
    String str,
    String key,
    int from,
    int to,
    bool inOrder,
  ) {
    if (str.length - from < 1) return -1;

    var i = 0;
    if (from > 0) i = from;
    var t = str.length;
    if (to > 0) t = t < to ? t : to;

    while (i < t) {
      final c = inOrder ? str[i] : str[str.length - i - 1];
      if (key.contains(c)) {
        return i;
      }
      i++;
    }

    return -1;
  }

  /// 匹配字符是否在规则字符串中（原项目第 627-629 行）
  static bool _match(String rule, String chr) {
    if (chr.isEmpty) return false;
    return rule.contains(chr[0]);
  }

  /// 去除空白字符（辅助方法）
  static String _trimWhitespace(String str) {
    return str.replaceAll(_regexTrimWhitespace, '');
  }
}
