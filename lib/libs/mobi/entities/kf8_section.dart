import 'skeleton.dart';
import 'fragment.dart';

/// KF8章节
///
/// 对应原项目: lib/mobi/entities/KF8Section.kt
///
/// 存储Kindle Format 8的章节信息，包含骨架和片段
class KF8Section {
  /// 索引
  final int index;

  /// 骨架
  final Skeleton skeleton;

  /// 片段列表
  final List<Fragment> frags;

  /// 片段结束位置
  final int fragEnd;

  /// 长度
  final int length;

  /// 总长度
  final int totalLength;

  /// 链接（href）
  final String href;

  /// 下一个章节（可变，用于构建链表）
  KF8Section? next;

  KF8Section({
    required this.index,
    required this.skeleton,
    required this.frags,
    required this.fragEnd,
    required this.length,
    required this.totalLength,
    required this.href,
    this.next,
  });

  /// 是否为线性内容（有片段则为线性）
  bool get linear => frags.isNotEmpty;

  @override
  String toString() {
    return 'KF8Section(index: $index, frags: ${frags.length}, linear: $linear)';
  }
}
