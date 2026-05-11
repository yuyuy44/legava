/// KF6章节
///
/// 对应原项目: lib/mobi/entities/KF6Section.kt
///
/// 存储Kindle Format 6的章节信息，支持链表结构
class KF6Section {
  /// 索引
  final int index;

  /// 起始位置
  final int start;

  /// 结束位置
  final int end;

  /// 长度
  final int length;

  /// 链接（href）
  final String href;

  /// 下一个章节（可变，用于构建链表）
  KF6Section? next;

  KF6Section({
    required this.index,
    required this.start,
    required this.end,
    required this.length,
    required this.href,
    this.next,
  });

  @override
  String toString() {
    return 'KF6Section(index: $index, start: $start, end: $end, length: $length)';
  }
}
