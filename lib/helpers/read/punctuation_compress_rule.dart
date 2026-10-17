/// 标点挤压规则（对应原项目 PunctuationCompressRule）
///
/// 全角标点占满一个字宽、字形只占其中一半，连排时会留下明显的空档。挤压把
/// 字框内多余的空白裁掉，裁多少由字形在字框内的位置决定。
///
/// 这里**只做字符判定与浮点运算**，字形空白由调用方测量后传入 —— 上游如此
/// 设计是为了让挤压结果能被单元测试直接校验，移植时保留这一点：不把 Android
/// 的 `getTextBounds` 混进来，否则这段就没法测了。
///
/// 模式见 [PunctuationCompressMode]。
class PunctuationCompressRule {
  const PunctuationCompressRule._();

  /// 非标点
  static const int classNone = 0;

  /// 前置标点，禁止出现在行尾
  static const int classOpen = 1;

  /// 后置标点，禁止出现在行首
  static const int classClose = 2;

  /// 从右侧裁剪，字形偏左
  static const int trimRight = 0;

  /// 从左侧裁剪，字形偏右
  static const int trimLeft = 1;

  /// 两侧同时裁剪，字形居中
  static const int trimBoth = 2;

  static const String openChars = '“‘（〔［｛〈《「『【〖〝﹁﹃';

  static const String closeChars = '”’）〕］｝〉》」』】〗〞﹂﹄。，、；：！？．';

  /// 挤压表，前一段是前置标点，后一段是后置标点
  static const String chars = openChars + closeChars;

  static int get size => chars.length;

  static String charAt(int index) => chars[index];

  /// 标点在挤压表中的下标，非标点返回 -1
  static int indexOf(String char) => chars.indexOf(char);

  /// 簇的标点下标，空簇、多码点簇或非标点返回 -1
  static int indexOfCluster(String cluster) =>
      indexOfClusterIn(cluster, 0, cluster.length);

  /// 多码点簇可能改变字宽或墨迹位置，不能复用裸基字符的测量缓存
  static int indexOfClusterIn(String text, int start, int end) {
    return end - start == 1 ? indexOf(text[start]) : -1;
  }

  static int classOf(int index) {
    if (index < 0) return classNone;
    if (index < openChars.length) return classOpen;
    return classClose;
  }

  static int charClass(String char) => classOf(indexOf(char));

  /// 相邻标点中当前这个是否挤压
  ///
  /// 后置接前置时两个都挤压，同类相接时挤压前一个，**合计让出一个字宽**。
  static bool compressAdjacent(int charClass, int prevClass, int nextClass) {
    switch (charClass) {
      case classClose:
        return nextClass != classNone;
      case classOpen:
        return prevClass == classClose || nextClass == classOpen;
      default:
        return false;
    }
  }

  /// 裁剪方向
  ///
  /// 一侧空白明显多于另一侧时只裁空的那侧，两侧相当时均分 —— 字形在列内的
  /// 相对位置由此保持。
  static int trimSide(double leftSpace, double rightSpace) {
    if (rightSpace >= leftSpace * 2) return trimRight;
    if (leftSpace >= rightSpace * 2) return trimLeft;
    return trimBoth;
  }

  /// 可裁掉的宽度
  ///
  /// 目标是压到半角，但不超过字形该侧的空白 —— 字形本身不会被压到相邻的字上。
  ///
  /// [width] 字符测量出的排布宽度；[em] 一个字宽。
  static double trimWidth(
    double width,
    double em,
    double leftSpace,
    double rightSpace,
  ) {
    // 已是半角或本就窄的标点，再压就会挨上相邻的字
    if (width < em * 0.9) return 0;
    final space = switch (trimSide(leftSpace, rightSpace)) {
      trimRight => rightSpace,
      trimLeft => leftSpace,
      _ => 2 * (leftSpace < rightSpace ? leftSpace : rightSpace),
    };
    final half = width / 2;
    final want = half < space ? half : (space > 0 ? space : 0.0);
    // 安全上限：Flutter 没有 Android Paint.getTextBounds 的对应 API，墨迹边界
    // 只能估计（BoxWidthStyle.tight 实测仍返回 advance）。估计偏乐观时会把列
    // 压得比真实墨迹还窄，标点就伸出去压到相邻的字上（实测【兵】重叠、
    // 】（+）紧贴）。因此限制最多压 [maxTrimRatio]，宁可挤压效果弱一些，
    // 也不能让字重叠。
    final maxTrim = width * maxTrimRatio;
    return want < maxTrim ? want : maxTrim;
  }

  /// 单个标点最多压掉的比例（相对排布宽度）
  ///
  /// 0.5 即"压到半角"。能否压到这么多取决于 [trimWidth] 里的空白量：
  /// 用实测墨迹（InkBoundsMeasurer）时空白是真实值，裁掉的确实在墨迹之外，
  /// 所以能安全压到半宽；未测量完成时会回退到"墨迹占七成"的保守假设，
  /// 两侧空白只有 15%，实际压不到这个上限。
  static const double maxTrimRatio = 0.5;

  /// 裁剪后字形的绘制偏移
  ///
  /// 列的起点不变，字形按裁剪方向内移 —— 裁掉的始终是空白。
  static double drawOffset(int side, double trim) {
    if (trim <= 0) return 0;
    if (side == trimLeft) return -trim;
    if (side == trimBoth) return -trim / 2;
    return 0;
  }
}

/// 标点挤压模式（对应原项目 PunctuationCompressMode）
enum PunctuationCompressMode {
  /// 不挤压，标点各占一个字宽
  none('none'),

  /// 行尾标点挤压
  lineEnd('lineEnd'),

  /// 相邻标点挤压
  adjacent('adjacent'),

  /// 相邻标点与行尾标点挤压
  adjacentLineEnd('adjacentLineEnd'),

  /// 所有全角标点挤压
  all('all');

  const PunctuationCompressMode(this.key);

  final String key;

  /// 相邻的两个标点合计让出一个字宽
  bool get compressAdjacent =>
      this == PunctuationCompressMode.adjacent ||
      this == PunctuationCompressMode.adjacentLineEnd;

  /// 断行后行尾的后置标点再挤压
  bool get compressLineEnd =>
      this == PunctuationCompressMode.lineEnd ||
      this == PunctuationCompressMode.adjacentLineEnd;

  /// 不看位置，所有全角标点都挤压
  bool get compressAll => this == PunctuationCompressMode.all;

  bool get enabled => this != PunctuationCompressMode.none;

  static PunctuationCompressMode fromKey(String? key) {
    for (final mode in values) {
      if (mode.key == key) return mode;
    }
    return PunctuationCompressMode.none;
  }
}
