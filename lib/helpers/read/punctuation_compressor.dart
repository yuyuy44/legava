import 'package:legava/helpers/read/punctuation_compress_rule.dart';

/// 单个标点的字形度量（对应上游 measure() 里 getTextBounds + measureText）
///
/// - [width]：排布宽度（advance）
/// - [left] / [right]：**墨迹的左右边界**（不是两侧空白！）
///
/// 两侧空白由本类换算：`leftSpace = left`、`rightSpace = width - right`。
/// 挤压裁掉的始终是这部分空白，不会压到字形本身。
typedef InkSpaces = ({double width, double left, double right});

/// 字形空白测量器
///
/// 上游用 Android 的 `Paint.getTextBounds` 取逐字墨迹矩形。Flutter 没有对应
/// API（TextPainter 只给行盒/选区盒），因此把测量抽象出来由调用方提供 ——
/// 这样挤压逻辑仍可被单元测试直接校验，测量实现可以替换或后续改进。
typedef InkSpaceMeasurer = InkSpaces Function(String char);

/// 按当前字体执行标点挤压（对应原项目 PunctuationCompressor）
///
/// 挤压后的字宽会**直接改写**传入的 widths，因此调用方拿到的字宽同时可用于
/// 断行（能多排下让出的宽度）与列排布。
///
/// 一个实例对应一种字体（测量结果按标点缓存），段落之间用
/// [beginParagraph] 重置挤压记录。
class PunctuationCompressor {
  PunctuationCompressor(this._measure, {required this._em});

  final InkSpaceMeasurer _measure;

  /// 一个字宽（上游用 measureWidth("我")）
  final double _em;

  static const double minTrim = 0.5;

  final List<bool> _measured = List<bool>.filled(
    PunctuationCompressRule.size,
    false,
  );
  final List<double> _trims = List<double>.filled(
    PunctuationCompressRule.size,
    0,
  );
  final List<int> _sides = List<int>.filled(
    PunctuationCompressRule.size,
    PunctuationCompressRule.trimBoth,
  );

  /// 段落内被挤压的字位置，与字宽数组同下标
  ///
  /// 挤压与否由这里记录，**不能靠比较列宽反推**：上游注释指出 Android 15 会给
  /// 段落首尾字加半个字距的补偿，反推会把没压的判成压了。
  List<bool> _compressedAt = const <bool>[];

  /// 不参与挤压的位置（例如样式覆盖了度量的字）
  List<bool>? _excludedPositions;

  /// 段落排版开始：重置挤压记录并执行与行位置无关的挤压（相邻/全部）
  ///
  /// [widths] 会被就地改写；[excludedPositions] 标记跳过的位置。
  void beginParagraph(
    String text,
    List<double> widths,
    PunctuationCompressMode mode, {
    List<bool>? excludedPositions,
  }) {
    _excludedPositions = excludedPositions;
    if (_compressedAt.length < text.length) {
      _compressedAt = List<bool>.filled(text.length, false);
    } else {
      for (var i = 0; i < text.length; i++) {
        _compressedAt[i] = false;
      }
    }
    if (mode.compressAdjacent || mode.compressAll) {
      _compressParagraph(text, widths, mode);
    }
  }

  void _compressParagraph(
    String text,
    List<double> widths,
    PunctuationCompressMode mode,
  ) {
    var prevClass = PunctuationCompressRule.classNone;
    var current = _nextBase(widths, 0);
    while (current >= 0) {
      final next = _nextBase(widths, current + 1);
      final currentEnd = next < 0 ? text.length : next;
      final index =
          PunctuationCompressRule.indexOfClusterIn(text, current, currentEnd);
      final charClass = PunctuationCompressRule.classOf(index);
      if (charClass != PunctuationCompressRule.classNone) {
        int nextClass;
        if (next < 0) {
          nextClass = PunctuationCompressRule.classNone;
        } else {
          final afterNext = _nextBase(widths, next + 1);
          final nextEnd = afterNext < 0 ? text.length : afterNext;
          nextClass = PunctuationCompressRule.classOf(
            PunctuationCompressRule.indexOfClusterIn(text, next, nextEnd),
          );
        }
        final hit = mode.compressAll ||
            PunctuationCompressRule.compressAdjacent(
              charClass,
              prevClass,
              nextClass,
            );
        if (hit) {
          _compressAt(index, widths, current);
        }
      }
      prevClass = charClass;
      current = next;
    }
  }

  /// 行尾标点挤压：断行后只压该行最后一个后置标点
  ///
  /// 行尾之外的标点不动，**段落末行不压**，避免自然排版的右边界无故缩进。
  /// 返回是否有标点被挤压。
  bool compressLineEnd(
    List<String> words,
    List<double> widths,
    int lineStart,
  ) {
    var position = lineStart;
    for (final word in words) {
      position += word.length;
    }
    for (var i = words.length - 1; i >= 0; i--) {
      final word = words[i];
      position -= word.length;
      // 行尾的空格不参与，继续往前找最后一个可见字
      if (word.trim().isEmpty) continue;
      final index = PunctuationCompressRule.indexOfCluster(word);
      if (PunctuationCompressRule.classOf(index) !=
          PunctuationCompressRule.classClose) {
        return false;
      }
      if (_excluded(position)) return false;
      _measureAt(index);
      if (_trims[index] <= minTrim) return false;
      // 段落内已挤压过的不再压
      if (_compressedAt[position]) return false;
      widths[i] = widths[i] - _trims[index];
      _compressedAt[position] = true;
      return true;
    }
    return false;
  }

  /// 该行各列的字形绘制偏移，整行都没有挤压时返回 null
  ///
  /// 偏移按记录的裁剪量算，不受段落首尾字距补偿影响。
  List<double>? lineDrawOffsets(List<String> words, int lineStart) {
    List<double>? offsets;
    var position = lineStart;
    for (var i = 0; i < words.length; i++) {
      final word = words[i];
      if (_compressedAt[position]) {
        final index = PunctuationCompressRule.indexOfCluster(word);
        if (index >= 0) {
          offsets ??= List<double>.filled(words.length, 0);
          offsets[i] = PunctuationCompressRule.drawOffset(
            _sides[index],
            _trims[index],
          );
        }
      }
      position += word.length;
    }
    return offsets;
  }

  void _compressAt(int index, List<double> widths, int position) {
    if (_excluded(position)) return;
    _measureAt(index);
    if (_trims[index] <= minTrim) return;
    // 同一个字只压一次
    if (_compressedAt[position]) return;
    widths[position] = widths[position] - _trims[index];
    _compressedAt[position] = true;
  }

  bool _excluded(int position) {
    final excluded = _excludedPositions;
    if (excluded == null) return false;
    if (position < 0 || position >= excluded.length) return false;
    return excluded[position];
  }

  /// 下一个有宽度的字，零宽字符并入前一个字（与分列一致）
  int _nextBase(List<double> widths, int from) {
    for (var i = from; i < widths.length; i++) {
      if (widths[i] > 0) return i;
    }
    return -1;
  }

  void _measureAt(int index) {
    if (_measured[index]) return;
    _measured[index] = true;
    final char = PunctuationCompressRule.charAt(index);
    final ink = _measure(char);
    final leftSpace = ink.left < 0 ? 0.0 : ink.left;
    final rightSpace = ink.width - ink.right < 0 ? 0.0 : ink.width - ink.right;
    _sides[index] = PunctuationCompressRule.trimSide(leftSpace, rightSpace);
    _trims[index] = PunctuationCompressRule.trimWidth(
      ink.width,
      _em,
      leftSpace,
      rightSpace,
    );
  }
}
