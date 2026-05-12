/// 中文布局器 - 对应原 Android 项目的 ZhLayout.kt
///
/// 针对中文的断行排版处理（对标点处理不符合国人习惯，需要特殊处理）
library;

import 'package:flutter/painting.dart'; // TextPainter, TextSpan, TextDirection

/// 断行模式枚举（对应原项目 Line 43）
enum BreakMode {
  normal, // 模式 0: 正常断行
  breakOneChar, // 模式 1: 当前行下移一个字
  breakMoreChar, // 模式 2: 当前行下移多个字
  cps1, // 模式 3: 两个后置标点压缩
  cps2, // 模式 4: 前置标点压缩+前置标点压缩+字
  cps3, // 模式 5: 前置标点压缩+字+后置标点压缩
}

/// 断行结果（对应原项目 Line 44-52）
class BreakResult {
  int lineStart; // 下一行的起始位置
  double lineWidth; // 当前行的宽度
  int breakCharCount; // 断行字符数
  double offset; // 偏移量

  BreakResult({
    required this.lineStart,
    required this.lineWidth,
    required this.breakCharCount,
    required this.offset,
  });
}

class ZhLayout {
  /// 后置标点集合（禁止出现在行尾）
  static const Set<String> postPanc = {
    '\uFF0C',
    '\u3002',
    '\uFF1A',
    '\uFF1F',
    '\uFF01',
    '\u3001',
    '\u201D',
    '\u2019',
    '\uFF09',
    '\u300B',
    '\u3011',
    ')',
    '>',
    ']',
    ',',
    '.',
    '?',
    '!',
    ':',
    '\u300D',
    '\uFF1B',
    ';',
  };

  /// 前置标点集合（禁止出现在行首）
  static const Set<String> prePanc = {
    '\u201C',
    '\uFF08',
    '\u300A',
    '\u3010',
    '\u2018',
    '(',
    '<',
    '[',
    '{',
    '\u300C',
  };

  /// 检查是否为后置标点（禁止出现在行尾）
  static bool isPostPanc(String char) {
    return postPanc.contains(char);
  }

  /// 检查是否为前置标点（禁止出现在行首）
  static bool isPrePanc(String char) {
    return prePanc.contains(char);
  }

  /// 检查字符宽度是否可压缩（小于中文字符宽度）
  static bool isInCompressible(double width, double cnCharWidth) {
    return width < cnCharWidth;
  }

  /// 获取后置标点的偏移量（对应原项目 Line 209-213）
  static double getPostPancOffset(String char, double gap) {
    // 使用 TextPainter 模拟 Paint.getTextBounds
    final textPainter = TextPainter(
      text: TextSpan(text: char),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // 模拟 Android 的 Rect.left - gap
    // Flutter 中 TextPainter 的 left 通常为 0，所以简化为 -gap
    final left = 0.0; // TextPainter 通常从 0 开始
    return (left - gap).clamp(0.0, double.infinity);
  }

  /// 获取前置标点的偏移量（对应原项目 Line 215-220）
  static double getPrePancOffset(String char, double cnCharWidth, double gap) {
    // 使用 TextPainter 模拟 Paint.getTextBounds
    final textPainter = TextPainter(
      text: TextSpan(text: char),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    // 模拟 Android 的 cnCharWidth - Rect.right - gap
    // Flutter 中 TextPainter 的 right 约等于 width
    final right = textPainter.width;
    final d = (cnCharWidth - right - gap).clamp(0.0, double.infinity);
    return cnCharWidth / 2 - d;
  }

  /// 计算间隙值（对应原项目 Line 208）
  static double calculateGap(double cnCharWidth) {
    return cnCharWidth / 12.75;
  }

  /// 执行中文排版断行（核心算法，对应原项目 Line 54-187）
  ///
  /// [text] 文本内容
  /// [words] 分割后的字符列表
  /// [widths] 每个字符的宽度列表
  /// [lineWidth] 行宽限制
  /// [indentSize] 首行缩进大小
  ///
  /// 返回：每行的起始位置和宽度列表
  static List<BreakResult> layout(
    String text,
    List<String> words,
    List<double> widths,
    double lineWidth,
    int indentSize,
  ) {
    final results = <BreakResult>[];
    var currentLine = 0;
    var currentLineWidth = 0.0;
    var cwPre = 0.0;
    var length = 0;

    // 初始化第一行
    if (results.length <= currentLine + 1) {
      results.add(
        BreakResult(
          lineStart: 0,
          lineWidth: 0.0,
          breakCharCount: 0,
          offset: 0.0,
        ),
      );
    }

    for (int index = 0; index < words.length; index++) {
      final char = words[index];
      final cw = widths[index];
      var breakMode = BreakMode.normal;
      var breakLine = false;
      currentLineWidth += cw;
      var offset = 0.0;
      var breakCharCnt = 0;

      if (currentLineWidth > lineWidth) {
        /*禁止在行尾的标点处理*/
        breakMode = (index >= 1 && isPrePanc(words[index - 1]))
            ? (index >= 2 && isPrePanc(words[index - 2])
                  ? BreakMode
                        .cps2 // 如果后面还有一个禁首标点则异常
                  : BreakMode.breakOneChar) // 无异常场景
            /*禁止在行首的标点处理*/
            : (isPostPanc(char)
                  ? (index >= 1 && isPostPanc(words[index - 1])
                        ? BreakMode
                              .cps1 // 如果后面还有一个禁首标点则异常
                        : (index >= 2 && isPrePanc(words[index - 2])
                              ? BreakMode
                                    .cps3 // 如果前面还有一个禁首标点则异常
                              : BreakMode.breakOneChar)) // 无异常场景
                  : BreakMode.normal); // 无异常场景

        /*判断上述逻辑解决不了的特殊情况*/
        var reCheck = false;
        if (breakMode == BreakMode.cps1 &&
            (isInCompressible(widths[index], lineWidth) ||
                isInCompressible(widths[index - 1], lineWidth))) {
          reCheck = true;
        }
        if (breakMode == BreakMode.cps2 &&
            (isInCompressible(widths[index - 1], lineWidth) ||
                isInCompressible(widths[index - 2], lineWidth))) {
          reCheck = true;
        }
        if (breakMode == BreakMode.cps3 &&
            (isInCompressible(widths[index], lineWidth) ||
                isInCompressible(widths[index - 2], lineWidth))) {
          reCheck = true;
        }
        if (breakMode.index > BreakMode.breakMoreChar.index &&
            index < words.length - 1 &&
            isPostPanc(words[index + 1])) {
          reCheck = true;
        }

        /*特殊标点使用难保证显示效果，所以不考虑间隔，直接查找到能满足条件的分割字*/
        var breakLength = 0;
        var breakIndex = 0;
        if (reCheck && index > 2) {
          final startPos = currentLine == 0
              ? indentSize
              : results[currentLine].lineStart;
          breakMode = BreakMode.normal;
          for (int i = index; i >= 1 + startPos; i--) {
            if (i == index) {
              breakIndex = 0;
              cwPre = 0.0;
            } else {
              breakIndex++;
              breakLength += words[i].length;
              cwPre += widths[i];
            }
            if (!isPostPanc(words[i]) && !isPrePanc(words[i - 1])) {
              breakMode = BreakMode.breakMoreChar;
              break;
            }
          }
        }

        switch (breakMode) {
          case BreakMode.normal: // 模式 0: 正常断行
            offset = cw;
            results.add(
              BreakResult(
                lineStart: length,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = 1;
            break;

          case BreakMode.breakOneChar: // 模式 1: 当前行下移一个字
            offset = cw + cwPre;
            results.add(
              BreakResult(
                lineStart: length - words[index - 1].length,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = 2;
            break;

          case BreakMode.breakMoreChar: // 模式 2: 当前行下移多个字
            offset = cw + cwPre;
            results.add(
              BreakResult(
                lineStart: length - breakLength,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = breakIndex + 1;
            break;

          case BreakMode.cps1: // 模式 3: 两个后置标点压缩
            offset = 0.0;
            results.add(
              BreakResult(
                lineStart: length + char.length,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = 0;
            break;

          case BreakMode.cps2: // 模式 4: 前置标点压缩+前置标点压缩+字
            offset = 0.0;
            results.add(
              BreakResult(
                lineStart: length + char.length,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = 0;
            break;

          case BreakMode.cps3: // 模式 5: 前置标点压缩+字+后置标点压缩
            offset = 0.0;
            results.add(
              BreakResult(
                lineStart: length + char.length,
                lineWidth: 0.0,
                breakCharCount: 0,
                offset: 0.0,
              ),
            );
            breakCharCnt = 0;
            break;
        }
        breakLine = true;
      }

      /*当前行写满情况下的断行*/
      if (breakLine) {
        results[currentLine] = BreakResult(
          lineStart: results[currentLine].lineStart,
          lineWidth: currentLineWidth - offset,
          breakCharCount: results[currentLine].breakCharCount,
          offset: results[currentLine].offset,
        );
        currentLineWidth = offset;
        currentLine++;
        // 确保数组容量
        if (results.length <= currentLine + 1) {
          results.add(
            BreakResult(
              lineStart: 0,
              lineWidth: 0.0,
              breakCharCount: 0,
              offset: 0.0,
            ),
          );
        }
      }

      /*已到最后一个字符*/
      if (index == words.length - 1) {
        if (!breakLine) {
          offset = 0.0;
          results.add(
            BreakResult(
              lineStart: length + char.length,
              lineWidth: 0.0,
              breakCharCount: 0,
              offset: 0.0,
            ),
          );
          results[currentLine] = BreakResult(
            lineStart: results[currentLine].lineStart,
            lineWidth: currentLineWidth - offset,
            breakCharCount: results[currentLine].breakCharCount,
            offset: results[currentLine].offset,
          );
          currentLineWidth = offset;
          currentLine++;
        }
        /*写满断行、段落末尾、且需要下移字符，这种特殊情况下要额外多一行*/
        else if (breakCharCnt > 0) {
          results.add(
            BreakResult(
              lineStart: results[currentLine].lineStart + breakCharCnt,
              lineWidth: currentLineWidth,
              breakCharCount: 0,
              offset: 0.0,
            ),
          );
          currentLine++;
        }
      }

      length += char.length;
      cwPre = cw;
    }

    // 移除最后一个空结果
    if (results.isNotEmpty &&
        results.last.lineWidth == 0.0 &&
        results.last.lineStart == 0) {
      results.removeLast();
    }

    return results;
  }
}
