/// 书签标志的位置计算（对应原项目 BookmarkIndicatorGeometry）
///
/// 抽成纯函数是为了可测：位置算错表现为"图标压到页码上"或"跑到屏幕外"，
/// 这类问题在真机上要凑齐各种边距组合才能发现。
library;

class BookmarkIndicatorGeometry {
  const BookmarkIndicatorGeometry._();

  /// 距右边的间距
  ///
  /// 对应原项目：`rootPaddingRight + headerPaddingRight - indicatorPaddingRight`
  static double marginRight(
    double rootPaddingRight,
    double headerPaddingRight,
    double indicatorPaddingRight,
  ) =>
      rootPaddingRight + headerPaddingRight - indicatorPaddingRight;

  /// 距顶部的位置
  ///
  /// 与 header 基线对齐，但不小于 [minTop]（否则会被状态栏/内边距切掉）。
  /// 对应原项目：`(baseline - height + paddingBottom).coerceAtLeast(minTop)`
  static double top(
    double baseline,
    double height,
    double paddingBottom,
    double minTop,
  ) {
    final value = baseline - height + paddingBottom;
    return value < minTop ? minTop : value;
  }
}
