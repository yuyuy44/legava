/// INDX索引头
///
/// 对应原项目: lib/mobi/entities/IndxHeader.kt
///
/// 存储索引的头部信息
class IndxHeader {
  /// 魔术字（标识符）
  final String magic;

  /// 头部长度
  final int length;

  /// 类型
  final int type;

  /// IDXT位置
  final int idxt;

  /// 记录数量
  final int numRecords;

  /// 编码
  final int encoding;

  /// 语言
  final int language;

  /// 总数
  final int total;

  /// ORDT位置
  final int ordt;

  /// LIGT位置
  final int ligt;

  /// LIGT数量
  final int numLigt;

  /// CNCX数量
  final int numCncx;

  const IndxHeader({
    required this.magic,
    required this.length,
    required this.type,
    required this.idxt,
    required this.numRecords,
    required this.encoding,
    required this.language,
    required this.total,
    required this.ordt,
    required this.ligt,
    required this.numLigt,
    required this.numCncx,
  });

  @override
  String toString() {
    return 'IndxHeader(magic: $magic, type: $type, numRecords: $numRecords)';
  }
}
