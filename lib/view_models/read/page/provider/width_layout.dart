import 'package:legava/helpers/read/hanging_punctuation.dart';
import 'package:legava/view_models/read/page/provider/zh_layout.dart';

/// 按自定义字宽逐字断行（面向通用文本）
///
/// 存在的理由：Flutter 的 TextPainter 不接受自定义字宽数组
/// （上游 StaticLayout 接受 textWidths），所以标点挤压改写后的字宽
/// 传不进引擎断行。非中文排版路径在**需要自定义字宽**（标点挤压或段首悬挂）
/// 时改用这里的实现——这样这两个功能就不再依赖「使用自定义中文分行」开关。
///
/// 与 [ZhLayout] 的分工：ZhLayout 面向中文、带标点避头尾规则；这里面向通用
/// 文本，额外做拉丁单词边界保护，避免英文单词被从中间断开。
class WidthLayout {
  const WidthLayout._();

  /// [words] 逐字（按码点切分）
  /// [widths] 与之对应的字宽（标点挤压后就地改写过）
  /// [hangingWidth] 段首标点悬挂宽度，仅首行可多排这么多
  static List<BreakResult> layout(
    List<String> words,
    List<double> widths,
    double lineWidth, {
    double hangingWidth = 0.0,
  }) {
    final results = <BreakResult>[];
    if (words.isEmpty) return results;

    // 每个字在原文中的起始下标（UTF-16 码元），与 ZhLayout 的 lineStart 同义
    final offsets = List<int>.filled(words.length + 1, 0);
    for (var i = 0; i < words.length; i++) {
      offsets[i + 1] = offsets[i] + words[i].length;
    }

    var lineStart = 0;
    var lineW = 0.0;
    var line = 0;

    void emitLine(int endIndex) {
      // 行尾空格不计入行宽：尾随空格不参与两端对齐（与常见排版一致）
      var end = endIndex;
      while (end > lineStart && words[end - 1] == ' ') {
        end--;
      }
      var w = 0.0;
      for (var i = lineStart; i < end; i++) {
        w += widths[i];
      }
      results.add(
        BreakResult(
          lineStart: offsets[lineStart],
          lineWidth: w,
          breakCharCount: 0,
          offset: 0.0,
        ),
      );
      lineStart = endIndex;
      line++;
    }

    for (var i = 0; i < words.length; i++) {
      final capacity = HangingPunctuation.lineCapacity(
        width: lineWidth,
        firstLineExtra: hangingWidth,
        line: line,
      );
      final cw = widths[i];
      // 空格不触发换行：否则会被单独甩到下一行开头（行首空格）。
      // 行尾空格允许悬挂出界，其宽度也不计入行宽（见 emitLine）。
      if (words[i] != ' ' && lineW + cw > capacity && i > lineStart) {
        var breakAt = _safeBreakPoint(words, lineStart, i);
        // 整行都没有安全断点（例如一个超长单词），只能强制断
        if (breakAt <= lineStart) breakAt = i;
        emitLine(breakAt);
        lineW = 0.0;
        for (var j = lineStart; j <= i; j++) {
          lineW += widths[j];
        }
      } else {
        lineW += cw;
      }
    }
    if (lineStart < words.length) {
      emitLine(words.length);
    }
    return results;
  }

  /// 从 [i] 往回找最近的安全断点，避免把拉丁单词从中间劈开
  ///
  /// 返回 [lineStart] 表示这段里没有安全断点，此时调用方强制断在 [i]。
  static int _safeBreakPoint(List<String> words, int lineStart, int i) {
    for (var j = i; j > lineStart; j--) {
      if (_canBreakBefore(words, j)) return j;
    }
    return lineStart;
  }

  /// 后置标点：不能出现在行首（对应上游 ZhLayout.postPanc）
  static const Set<String> _postPanc = {
    '，', '。', '：', '？', '！', '、', '”', '’', '）', '」', '》', '】',
    '}', '>', ']', '%', '…', '·', '～', '!', '?', ':', ';', ',', '.',
  };

  /// 前置标点：不能出现在行尾（对应上游 ZhLayout.prePanc）
  static const Set<String> _prePanc = {
    '“', '‘', '（', '「', '『', '《', '【', '{', '<', '[', '￥',
  };

  /// 在 [j] 处断行是否安全（即 words[j] 可以作为下一行的开头）
  static bool _canBreakBefore(List<String> words, int j) {
    if (j <= 0 || j >= words.length) return false;
    final prev = words[j - 1];
    final curr = words[j];
    // 中文避头尾：后置标点不能作行首，前置标点不能作行尾。
    // 缺了这条，挤压让行内宽度变化后就会出现"标点跑到行首"。
    if (_postPanc.contains(curr) || _prePanc.contains(prev)) return false;
    // 空格、连字符之后可断
    if (prev == ' ' || prev == '-') return true;
    // CJK 与全角标点：任意位置可断
    if (_isCjkOrFullwidth(prev) || _isCjkOrFullwidth(curr)) return true;
    // 其余（拉丁字母/数字之间）视为单词内部，不断
    return false;
  }

  /// CJK 汉字、假名、谚文与 CJK/全角标点
  static bool _isCjkOrFullwidth(String s) {
    if (s.isEmpty) return false;
    final c = s.codeUnitAt(0);
    return (c >= 0x1100 && c <= 0x11FF) ||
        (c >= 0x2E80 && c <= 0x9FFF) ||
        (c >= 0xAC00 && c <= 0xD7AF) ||
        (c >= 0xF900 && c <= 0xFAFF) ||
        (c >= 0xFE30 && c <= 0xFE4F) ||
        (c >= 0xFF00 && c <= 0xFF60) ||
        (c >= 0xFFE0 && c <= 0xFFE6);
  }
}
