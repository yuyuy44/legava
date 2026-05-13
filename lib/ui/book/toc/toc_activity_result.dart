/// 目录页活动结果 - 对应原 Android 项目的 TocActivityResult.kt
///
/// 在 Flutter 中，通过 Navigator.pop 返回此对象
class TocActivityResult {
  final int index; // 章节索引
  final int chapterPos; // 章节内位置
  final bool chapterChanged; // 章节是否改变

  const TocActivityResult({
    required this.index,
    required this.chapterPos,
    required this.chapterChanged,
  });

  /// 从 Map 创建（用于 Navigator 返回数据）
  factory TocActivityResult.fromMap(Map<String, dynamic> map) {
    return TocActivityResult(
      index: map['index'] ?? 0,
      chapterPos: map['chapterPos'] ?? 0,
      chapterChanged: map['chapterChanged'] ?? false,
    );
  }

  /// 转换为 Map（用于 Navigator 返回数据）
  Map<String, dynamic> toMap() {
    return {
      'index': index,
      'chapterPos': chapterPos,
      'chapterChanged': chapterChanged,
    };
  }

  @override
  String toString() {
    return 'TocActivityResult(index: $index, chapterPos: $chapterPos, chapterChanged: $chapterChanged)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TocActivityResult &&
        other.index == index &&
        other.chapterPos == chapterPos &&
        other.chapterChanged == chapterChanged;
  }

  @override
  int get hashCode => Object.hash(index, chapterPos, chapterChanged);
}
