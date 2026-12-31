import 'package:legava/constants/app_pattern.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 段落朗读队列项 —— 对应原项目 `ParagraphSpeechItem`
///
/// 一个显示项可能被切成多个 chunk，每个 chunk 是一次 TTS `speak()`。
/// [textStart] 是该 chunk 在 `item.text` 内的 UTF-16 起点，配合
/// `item.canonicalPositionAt(textStart)` 可还原章内 canonical 坐标。
class ParagraphSpeechItem {
  final ParagraphItem item;
  final int textStart;
  final String text;

  const ParagraphSpeechItem(this.item, this.textStart, this.text);

  /// 该 chunk 起点对应的章内坐标
  int get chapterPosition => item.canonicalPositionAt(textStart);

  @override
  bool operator ==(Object other) =>
      other is ParagraphSpeechItem &&
      other.item.id == item.id &&
      other.item.chapterPosition == item.chapterPosition &&
      other.item.isImage == item.isImage &&
      other.textStart == textStart &&
      other.text == text;

  @override
  int get hashCode =>
      Object.hash(item.id, item.chapterPosition, item.isImage, textStart, text);
}

/// 系统朗读断句模式（对应上游 `ReadAloudSpeechUnits.kt` / `PreferKey.systemSpeechPunctuation`）
enum SystemSpeechPunctuation {
  auto,
  sentence,
  comma,
  paragraph;

  static SystemSpeechPunctuation fromString(String? value) =>
      SystemSpeechPunctuation.values.asNameMap()[value] ?? auto;
}

/// 段落朗读队列构建 —— 对应原项目 `service/ParagraphSpeechQueue.kt`
///
/// 上游的设计要点（逐条对齐）：
/// - 输入是**完整显示项**而非分页文本，读屏不受分页边界影响；
/// - 图片、空白、纯标点/符号项整体跳过，但仍是显示项（可定位、可显示）；
/// - 长段按 [maxInputLength] 切块，优先在句末标点处断开；
/// - 不拆 emoji 代理对；
/// - 纯静音 chunk 丢弃，避免留下「读不出来的尾巴」。
class ParagraphSpeechQueue {
  ParagraphSpeechQueue._();

  /// chunk 级静音判定，比 [AppPattern.notReadAloudRegex] 少一个 `\p{S}`
  ///
  /// 上游刻意用两套口径：整项过滤含「符号」，chunk 过滤不含，
  /// 这样 emoji 等符号能读，但纯标点切片不会单独进队列。
  static final RegExp _silentChunk = RegExp(
    r'^(\s|\p{C}|\p{P}|\p{Z})+$',
    unicode: true,
  );

  /// 句末优先切块的边界字符（对应上游 auto 模式 `"。！？.!?；;\n"`）
  ///
  /// 全部是 BMP 单 code unit，用 codeUnit 集合比较即可。
  static final Set<int> _sentenceEndCodeUnits = '。！？.!?；;\n'.codeUnits.toSet();

  /// 标点断句模式（sentence / comma）的句末标点（对应上游 `configuredPunctuationEnd`）
  static final Set<int> _punctuationSentenceEnd = '。！？．.!?…'.codeUnits.toSet();

  /// comma 模式额外包含的逗号
  static final Set<int> _punctuationComma = '，,'.codeUnits.toSet();

  /// 连续标点与闭引号/括号，断句后一并归入当前 chunk（不被拆到下一句）
  static final Set<int> _trailingPunctuation = '”’）)]}》〉」』】；;：:、，,。！？．.!?…"\''
      .codeUnits
      .toSet();

  /// 英文缩写，避免句点误断（对应上游 ReadAloudSpeechUnits.kt:56-69）
  static const Set<String> _abbreviations = {
    'mr',
    'mrs',
    'ms',
    'dr',
    'prof',
    'sr',
    'jr',
    'st',
  };

  /// HTTP TTS 下一章预取的可读显示项上限
  static const int nextChapterTtsPrefetchItemLimit = 10;

  static void _checkMaxInputLength(int maxInputLength) {
    if (maxInputLength < 2) {
      throw ArgumentError.value(
        maxInputLength,
        'maxInputLength',
        'must be at least 2 (上游 require(maxInputLength >= 2))',
      );
    }
  }

  /// 上一段/下一段：跳过同段的其它 chunk，回到目标显示项的第一个 chunk
  ///
  /// 越界返回 null，调用方据此转为跨章。
  static int? adjacentItemStart(
    List<ParagraphSpeechItem> items,
    int currentIndex,
    bool next,
  ) {
    if (currentIndex < 0 || currentIndex >= items.length) return null;
    final currentId = items[currentIndex].item.id;
    String? adjacentId;
    if (next) {
      for (var i = currentIndex + 1; i < items.length; i++) {
        if (items[i].item.id != currentId) {
          adjacentId = items[i].item.id;
          break;
        }
      }
    } else {
      for (var i = currentIndex - 1; i >= 0; i--) {
        if (items[i].item.id != currentId) {
          adjacentId = items[i].item.id;
          break;
        }
      }
    }
    if (adjacentId == null) return null;
    for (var i = 0; i < items.length; i++) {
      if (items[i].item.id == adjacentId) return i;
    }
    return null;
  }

  /// 下一章预取：按**完整可读显示项**计数，而不是 chunk 数
  static List<ParagraphSpeechItem> buildPrefetch(
    List<ParagraphItem> items,
    int maxInputLength, {
    int itemLimit = nextChapterTtsPrefetchItemLimit,
    SystemSpeechPunctuation mode = SystemSpeechPunctuation.auto,
  }) {
    _checkMaxInputLength(maxInputLength);
    if (itemLimit < 0) {
      throw ArgumentError.value(itemLimit, 'itemLimit', 'must be >= 0');
    }
    final result = <ParagraphSpeechItem>[];
    var taken = 0;
    for (final item in items) {
      if (taken >= itemLimit) break;
      final chunks = build(<ParagraphItem>[item], maxInputLength, mode: mode);
      if (chunks.isEmpty) continue;
      result.addAll(chunks);
      taken++;
    }
    return result;
  }

  /// 把显示项列表切成朗读队列
  static List<ParagraphSpeechItem> build(
    List<ParagraphItem> items,
    int maxInputLength, {
    SystemSpeechPunctuation mode = SystemSpeechPunctuation.auto,
  }) {
    _checkMaxInputLength(maxInputLength);
    final queue = <ParagraphSpeechItem>[];
    for (final item in items) {
      final text = item.text;
      if (item.isImage ||
          text.trim().isEmpty ||
          _matchesWhole(AppPattern.notReadAloudRegex, text)) {
        continue;
      }
      var start = 0;
      while (start < text.length) {
        final windowEnd = (start + maxInputLength) > text.length
            ? text.length
            : start + maxInputLength;
        late int end;
        if (mode == SystemSpeechPunctuation.paragraph &&
            windowEnd == text.length) {
          // 自然段模式：不按标点切，整段一次送入引擎
          end = text.length;
        } else if (mode == SystemSpeechPunctuation.sentence ||
            mode == SystemSpeechPunctuation.comma) {
          // 标点模式：从段首向前找第一个真实断句点，吸收连续标点与闭引号括号
          final boundaries = mode == SystemSpeechPunctuation.comma
              ? {..._punctuationSentenceEnd, ..._punctuationComma}
              : _punctuationSentenceEnd;
          var boundary = -1;
          var limit = windowEnd;
          if (limit < text.length &&
              _isHighSurrogate(text.codeUnitAt(limit - 1))) {
            limit--;
          }
          for (var i = start; i < limit; i++) {
            final unit = text.codeUnitAt(i);
            if (boundaries.contains(unit) &&
                _isRealSentenceBoundary(text, i, unit)) {
              boundary = i;
              break;
            }
          }
          if (boundary >= 0) {
            end = boundary + 1;
            while (end < text.length &&
                _trailingPunctuation.contains(text.codeUnitAt(end))) {
              end++;
            }
          } else {
            end = limit;
          }
        } else {
          end = windowEnd;
          if (end < text.length) {
            // 不拆 emoji 代理对：切点前一个 code unit 是高代理项就回退一位
            if (_isHighSurrogate(text.codeUnitAt(end - 1))) end--;
            var sentenceEnd = -1;
            for (var i = end - 1; i >= start; i--) {
              if (_sentenceEndCodeUnits.contains(text.codeUnitAt(i))) {
                sentenceEnd = i;
                break;
              }
            }
            if (sentenceEnd >= 0) end = sentenceEnd + 1;
          }
        }
        final chunk = text.substring(start, end);
        if (!_matchesWhole(_silentChunk, chunk)) {
          queue.add(ParagraphSpeechItem(item, start, chunk));
        }
        start = end;
      }
    }
    return queue;
  }

  /// 判断标点是否为真实断句点（跳过数字小数点与英文缩写）
  static bool _isRealSentenceBoundary(String text, int index, int unit) {
    if (unit == 46 || unit == 0xFF0E) {
      // '.' 或 '．'
      if (index > 0 && index + 1 < text.length) {
        final prev = text.codeUnitAt(index - 1);
        final next = text.codeUnitAt(index + 1);
        if (prev >= 48 && prev <= 57 && next >= 48 && next <= 57) {
          return false; // 3.14
        }
      }
      var wordStart = index - 1;
      while (wordStart >= 0 && _isAsciiLetter(text.codeUnitAt(wordStart))) {
        wordStart--;
      }
      final word = text.substring(wordStart + 1, index).toLowerCase();
      if (_abbreviations.contains(word)) return false;
    }
    return true;
  }

  static bool _isAsciiLetter(int unit) =>
      (unit >= 65 && unit <= 90) || (unit >= 97 && unit <= 122);

  /// Kotlin `String.matches(Regex)` 是整串匹配；Dart `hasMatch` 只需找到子串，
  /// 因此额外校验命中区间覆盖整个字符串。
  static bool _matchesWhole(RegExp regex, String text) {
    final match = regex.firstMatch(text);
    return match != null && match.start == 0 && match.end == text.length;
  }

  static bool _isHighSurrogate(int codeUnit) =>
      codeUnit >= 0xD800 && codeUnit <= 0xDBFF;
}
