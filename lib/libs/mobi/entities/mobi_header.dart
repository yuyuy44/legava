/// MOBI文件头
///
/// 对应原项目: lib/mobi/entities/MobiHeader.kt
///
/// 存储MOBI文件的头部信息
class MobiHeader {
  /// 标识符（通常为"BOOK"或"MOBI"）
  final String identifier;

  /// 头部长度
  final int length;

  /// 类型
  final int type;

  /// 编码
  final int encoding;

  /// UID
  final int uid;

  /// 版本
  final int version;

  /// 标题偏移量
  final int titleOffset;

  /// 标题长度
  final int titleLength;

  /// 语言区域
  final int localeRegion;

  /// 语言代码
  final int localeLanguage;

  /// 资源起始位置
  final int resourceStart;

  /// Huff/cdic表位置
  final int huffcdic;

  /// Huff/cdic表数量
  final int numHuffcdic;

  /// EXTH标志
  final int exthFlag;

  /// 尾部标志
  final int trailingFlags;

  /// INDX索引位置
  final int indx;

  /// 标题
  final String title;

  /// 语言
  final String language;

  const MobiHeader({
    required this.identifier,
    required this.length,
    required this.type,
    required this.encoding,
    required this.uid,
    required this.version,
    required this.titleOffset,
    required this.titleLength,
    required this.localeRegion,
    required this.localeLanguage,
    required this.resourceStart,
    required this.huffcdic,
    required this.numHuffcdic,
    required this.exthFlag,
    required this.trailingFlags,
    required this.indx,
    required this.title,
    required this.language,
  });

  @override
  String toString() {
    return 'MobiHeader(identifier: $identifier, type: $type, encoding: $encoding, version: $version, title: $title)';
  }
}
