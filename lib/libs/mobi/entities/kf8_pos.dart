/// KF8位置
///
/// 对应原项目: lib/mobi/entities/KF8Pos.kt
///
/// 存储KF8格式的位置信息
class KF8Pos {
  /// 文件ID
  final int fid;

  /// 偏移量
  final int offset;

  const KF8Pos({required this.fid, required this.offset});

  @override
  String toString() {
    return 'KF8Pos(fid: $fid, offset: $offset)';
  }
}
