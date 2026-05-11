/// KF8文件头
///
/// 对应原项目: lib/mobi/entities/KF8Header.kt
///
/// 存储Kindle Format 8的头部信息
class KF8Header {
  /// FDST表位置
  final int fdst;

  /// FDST表项数量
  final int numFdst;

  /// FRAG索引位置
  final int frag;

  /// SKEL索引位置
  final int skel;

  /// GUIDE索引位置
  final int guide;

  const KF8Header({
    required this.fdst,
    required this.numFdst,
    required this.frag,
    required this.skel,
    required this.guide,
  });

  @override
  String toString() {
    return 'KF8Header(fdst: $fdst, numFdst: $numFdst)';
  }
}
