library;

import 'package:flutter/painting.dart';

import 'package:legava/helpers/read/hanging_punctuation.dart';

enum BreakMode {
  normal,
  breakOneChar,
  breakMoreChar,
  cps1,
  cps2,
  cps3,
}

class BreakResult {
  int lineStart;
  double lineWidth;
  int breakCharCount;
  double offset;

  BreakResult({
    required this.lineStart,
    required this.lineWidth,
    required this.breakCharCount,
    required this.offset,
  });
}

class ZhLayout {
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

  static bool isPostPanc(String char) {
    return postPanc.contains(char);
  }

  static bool isPrePanc(String char) {
    return prePanc.contains(char);
  }

  static bool isInCompressible(double width, double cnCharWidth) {
    return width < cnCharWidth;
  }

  static double getPostPancOffset(
      String char, double cnCharWidth, TextStyle textStyle) {
    final gap = cnCharWidth / 12.75;
    final textPainter = TextPainter(
      text: TextSpan(text: char, style: textStyle),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    final left = textPainter.computeLineMetrics().isNotEmpty
        ? 0.0
        : 0.0;
    return (left - gap).clamp(0.0, double.infinity);
  }

  static double getPrePancOffset(
      String char, double cnCharWidth, TextStyle textStyle) {
    final gap = cnCharWidth / 12.75;
    final textPainter = TextPainter(
      text: TextSpan(text: char, style: textStyle),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    final right = textPainter.width;
    final d = (cnCharWidth - right - gap).clamp(0.0, double.infinity);
    return cnCharWidth / 2 - d;
  }

  static double calculateGap(double cnCharWidth) {
    return cnCharWidth / 12.75;
  }

  static List<BreakResult> layout(
    String text,
    List<String> words,
    List<double> widths,
    double lineWidth,
    int indentSize,
    double cnCharWidth,
    /// 段首标点悬挂宽度：悬挂标点排在缩进内、不占行宽，
    /// 因此首行可以**多排**这么多（对应上游 HangingLineWidth.lineCapacity）
    [double hangingWidth = 0.0]
  ) {
    const defaultCapacity = 10;
    var lineStarts = List<int>.filled(defaultCapacity, 0);
    var lineWidths = List<double>.filled(defaultCapacity, 0.0);
    var line = 0;
    var lineW = 0.0;
    var cwPre = 0.0;
    var length = 0;

    void addLineArray(int newLine) {
      if (lineStarts.length <= newLine + 1) {
        final newCapacity = newLine + defaultCapacity;
        final newLineStarts = List<int>.filled(newCapacity, 0);
        final newLineWidths = List<double>.filled(newCapacity, 0.0);
        for (var i = 0; i < lineStarts.length; i++) {
          newLineStarts[i] = lineStarts[i];
          newLineWidths[i] = lineWidths[i];
        }
        lineStarts = newLineStarts;
        lineWidths = newLineWidths;
      }
    }

    for (int index = 0; index < words.length; index++) {
      final s = words[index];
      final cw = widths[index];
      var breakMod = BreakMode.normal;
      var breakLine = false;
      lineW += cw;
      var offset = 0.0;
      var breakCharCnt = 0;

      // 首行因悬挂标点不占行宽而放宽，其余行仍是版心宽度
      final capacity = HangingPunctuation.lineCapacity(
        width: lineWidth,
        firstLineExtra: hangingWidth,
        line: line,
      );

      if (lineW > capacity) {
        breakMod = (index >= 1 && isPrePanc(words[index - 1]))
            ? (index >= 2 && isPrePanc(words[index - 2])
                ? BreakMode.cps2
                : BreakMode.breakOneChar)
            : (isPostPanc(s)
                ? (index >= 1 && isPostPanc(words[index - 1])
                    ? BreakMode.cps1
                    : (index >= 2 && isPrePanc(words[index - 2])
                        ? BreakMode.cps3
                        : BreakMode.breakOneChar))
                : BreakMode.normal);

        var reCheck = false;
        var breakIndex = 0;
        if (breakMod == BreakMode.cps1 &&
            (isInCompressible(widths[index], cnCharWidth) ||
                isInCompressible(widths[index - 1], cnCharWidth))) {
          reCheck = true;
        }
        if (breakMod == BreakMode.cps2 &&
            (isInCompressible(widths[index - 1], cnCharWidth) ||
                isInCompressible(widths[index - 2], cnCharWidth))) {
          reCheck = true;
        }
        if (breakMod == BreakMode.cps3 &&
            (isInCompressible(widths[index], cnCharWidth) ||
                isInCompressible(widths[index - 2], cnCharWidth))) {
          reCheck = true;
        }
        if (breakMod.index > BreakMode.breakMoreChar.index &&
            index < words.length - 1 &&
            isPostPanc(words[index + 1])) {
          reCheck = true;
        }

        var breakLength = 0;
        if (reCheck && index > 2) {
          final startPos = line == 0 ? indentSize : lineStarts[line];
          breakMod = BreakMode.normal;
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
              breakMod = BreakMode.breakMoreChar;
              break;
            }
          }
        }

        switch (breakMod) {
          case BreakMode.normal:
            offset = cw;
            lineStarts[line + 1] = length;
            breakCharCnt = 1;
          case BreakMode.breakOneChar:
            offset = cw + cwPre;
            lineStarts[line + 1] = length - words[index - 1].length;
            breakCharCnt = 2;
          case BreakMode.breakMoreChar:
            offset = cw + cwPre;
            lineStarts[line + 1] = length - breakLength;
            breakCharCnt = breakIndex + 1;
          case BreakMode.cps1:
            offset = 0.0;
            lineStarts[line + 1] = length + s.length;
            breakCharCnt = 0;
          case BreakMode.cps2:
            offset = 0.0;
            lineStarts[line + 1] = length + s.length;
            breakCharCnt = 0;
          case BreakMode.cps3:
            offset = 0.0;
            lineStarts[line + 1] = length + s.length;
            breakCharCnt = 0;
        }
        breakLine = true;
      }

      if (breakLine) {
        lineWidths[line] = lineW - offset;
        lineW = offset;
        addLineArray(++line);
      }

      if (index == words.length - 1) {
        if (!breakLine) {
          offset = 0.0;
          lineStarts[line + 1] = length + s.length;
          lineWidths[line] = lineW - offset;
          lineW = offset;
          addLineArray(++line);
        } else if (breakCharCnt > 0) {
          lineStarts[line + 1] = lineStarts[line] + breakCharCnt;
          lineWidths[line] = lineW;
          addLineArray(++line);
        }
      }

      length += s.length;
      cwPre = cw;
    }

    final results = <BreakResult>[];
    for (var i = 0; i < line; i++) {
      results.add(BreakResult(
        lineStart: lineStarts[i],
        lineWidth: lineWidths[i],
        breakCharCount: 0,
        offset: 0.0,
      ));
    }

    return results;
  }
}
