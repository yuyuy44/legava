/// 文本位置实体 - 对应原 Android 项目的 TextPos.kt
class TextPos {
  int relativePagePos;
  int lineIndex;
  int columnIndex;

  TextPos({
    this.relativePagePos = 0,
    this.lineIndex = -1,
    this.columnIndex = -1,
  });

  /// 更新位置数据（对应原项目 Line 16-24）
  void updateData({
    required int relativePos,
    required int lineIndex,
    required int charIndex,
  }) {
    relativePagePos = relativePos;
    this.lineIndex = lineIndex;
    columnIndex = charIndex;
  }

  /// 从另一个 TextPos 更新（对应原项目 Line 26-30）
  void updateFrom(TextPos pos) {
    relativePagePos = pos.relativePagePos;
    lineIndex = pos.lineIndex;
    columnIndex = pos.columnIndex;
  }

  /// 比较位置（对应原项目 Line 32-42）
  /// 返回值：
  /// -3: this.relativePagePos < pos.relativePagePos
  ///  3: this.relativePagePos > pos.relativePagePos
  /// -2: this.lineIndex < pos.lineIndex
  ///  2: this.lineIndex > pos.lineIndex
  /// -1: this.columnIndex < pos.columnIndex
  ///  1: this.columnIndex > pos.columnIndex
  ///  0: 相等
  int compare(TextPos pos) {
    if (relativePagePos < pos.relativePagePos) return -3;
    if (relativePagePos > pos.relativePagePos) return 3;
    if (lineIndex < pos.lineIndex) return -2;
    if (lineIndex > pos.lineIndex) return 2;
    if (columnIndex < pos.columnIndex) return -1;
    if (columnIndex > pos.columnIndex) return 1;
    return 0;
  }

  /// 比较位置（直接传入参数，对应原项目 Line 44-54）
  int compareWithParams(int relativePos, int lineIndex, int charIndex) {
    if (relativePagePos < relativePos) return -3;
    if (relativePagePos > relativePos) return 3;
    if (this.lineIndex < lineIndex) return -2;
    if (this.lineIndex > lineIndex) return 2;
    if (columnIndex < charIndex) return -1;
    if (columnIndex > charIndex) return 1;
    return 0;
  }

  /// 重置位置（对应原项目 Line 56-60）
  void reset() {
    relativePagePos = 0;
    lineIndex = -1;
    columnIndex = -1;
  }

  /// 是否已选择（对应原项目 Line 62-64）
  bool isSelected() {
    return lineIndex >= 0 && columnIndex >= 0;
  }
}
