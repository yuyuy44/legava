import 'dart:math';

/// 段首标点悬挂的规则与宽度计算
///
/// 对应上游 `HangingPunctuationRule`（TextChapterLayout 末尾的 object）、
/// `LineColumnLayout.hangingWidth` 与 `HangingLineWidth`：
/// - 悬挂标点排在缩进内、不占行宽，因此断行时首行可以**多排**一个 hangingWidth；
/// - 正文首字与其他段落对齐（不悬挂时段首标点会把正文首字顶右一个字）。
///
/// 与上游一致，这里只做纯计算、不依赖列对象和绘制，便于单元测试直接校验。
class HangingPunctuation {
  const HangingPunctuation._();

  /// 可悬挂的段首字符：开口引号类
  ///
  /// 对应上游 `HangingPunctuationRule.hangingChars`。
  /// 注意只挂开口引号——「《（《」这类虽然也是前置标点，但上游未纳入。
  static const String hangingChars = '“‘「『﹁﹃"\'';

  /// 是否可悬挂字符（对应上游 isHangingChar）
  static bool isHangingChar(String char) {
    if (char.isEmpty) return false;
    return hangingChars.contains(char);
  }

  /// 本段是否需要悬挂（对应上游 shouldHang）
  ///
  /// - 无缩进不挂（没地方挂）
  /// - 段落不以缩进开头、或缩进后不是可悬挂字符，不挂
  /// - 右向（RTL）段落不挂：排版逐字从左往右累加坐标，
  ///   右向段落的段首在右侧，悬挂会落在错误的一边
  static bool shouldHang(String text, String indent) {
    if (indent.isEmpty) return false;
    if (text.length <= indent.length) return false;
    if (!text.startsWith(indent)) return false;
    if (!isHangingChar(text[indent.length])) return false;
    return !isRightToLeft(text, indent.length + 1);
  }

  /// 悬挂宽度，不悬挂时返回 0（对应上游 LineColumnLayout.hangingWidth）
  ///
  /// - [widths] 段落各字符宽度
  /// - [indentLength] 缩进字符数
  /// - [indentCharWidth] 两端对齐时单个缩进字符的排布宽度
  ///
  /// 判定：段首标点窄到能塞进缩进里才悬挂（否则挂进去会顶到行首外）；
  /// 缩进宽度取自然测量与两端对齐排布值的较小者，保证悬挂不超出版心。
  /// 字符是否为可悬挂标点由 [shouldHang] 把关，这里只管宽度够不够。
  static double hangingWidth({
    required List<double> widths,
    required int indentLength,
    required double indentCharWidth,
  }) {
    if (widths.length <= indentLength || indentLength < 0) return 0.0;
    var indentWidth = 0.0;
    for (var i = 0; i < indentLength; i++) {
      indentWidth += widths[i];
    }
    // 两端对齐时缩进按 indentCharWidth 排布，取两者较小值保证悬挂不超出版心
    indentWidth = min(indentWidth, indentCharWidth * indentLength);
    final charWidth = widths[indentLength];
    return charWidth > 0.0 && charWidth <= indentWidth + 0.5 ? charWidth : 0.0;
  }

  /// 逐字断行时本行的可用宽度（对应上游 HangingLineWidth.lineCapacity）
  ///
  /// 仅首行多排一个悬挂宽度。
  static double lineCapacity({
    required double width,
    required double firstLineExtra,
    required int line,
  }) {
    return line == 0 ? width + firstLineExtra : width;
  }

  /// 段落首个强方向字符是否为右向，中性字符（数字/标点/空白）继续往后找
  /// （对应上游 HangingPunctuationRule.isRightToLeft）
  ///
  /// Java 用 `Character.getDirectionality`，Dart 无对应 API，这里按 Unicode
  /// 方向性区块判定：命中右向区块（希伯来/阿拉伯）为 true，命中左向区块
  /// （拉丁/希腊/西里尔/汉字/假名/谚文）为 false，其余中性继续。
  static bool isRightToLeft(String text, int start) {
    var index = start < 0 ? 0 : start;
    while (index < text.length) {
      final codePoint = _codePointAt(text, index);
      if (_isLeftToRightStrong(codePoint)) return false;
      if (_isRightToLeftStrong(codePoint)) return true;
      index += _charCount(codePoint);
    }
    return false;
  }

  /// 取 [index] 处的 Unicode 码点（代理对合并成一个码点）
  ///
  /// Kotlin 的 `String.codePointAt` 在 Dart 里没有对应方法，按 UTF-16 码元
  /// 手工合成。
  static int _codePointAt(String text, int index) {
    final high = text.codeUnitAt(index);
    if (high >= 0xD800 && high <= 0xDBFF && index + 1 < text.length) {
      final low = text.codeUnitAt(index + 1);
      if (low >= 0xDC00 && low <= 0xDFFF) {
        return 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00);
      }
    }
    return high;
  }

  /// 右向强字符：希伯来文、阿拉伯文及其呈现/表达形式
  static bool _isRightToLeftStrong(int codePoint) {
    return (codePoint >= 0x0590 && codePoint <= 0x08FF) ||
        (codePoint >= 0xFB1D && codePoint <= 0xFDFF) ||
        (codePoint >= 0xFE70 && codePoint <= 0xFEFF);
  }

  /// 左向强字符：拉丁扩展、希腊、西里尔、汉字（含扩展 A）、假名、谚文
  static bool _isLeftToRightStrong(int codePoint) {
    return (codePoint >= 0x0041 && codePoint <= 0x024F) ||
        (codePoint >= 0x0370 && codePoint <= 0x03FF) ||
        (codePoint >= 0x0400 && codePoint <= 0x04FF) ||
        (codePoint >= 0x3040 && codePoint <= 0x30FF) ||
        (codePoint >= 0x3400 && codePoint <= 0x4DBF) ||
        (codePoint >= 0x4E00 && codePoint <= 0x9FFF) ||
        (codePoint >= 0xAC00 && codePoint <= 0xD7AF);
  }

  /// 码点占用的 UTF-16 码元数（代理对为 2）
  static int _charCount(int codePoint) => codePoint > 0xFFFF ? 2 : 1;
}
