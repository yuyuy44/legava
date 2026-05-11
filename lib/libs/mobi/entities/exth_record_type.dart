/// EXTH记录类型
///
/// 对应原项目: lib/mobi/entities/ExthRecordType.kt
///
/// 定义EXTH扩展头的记录类型
class ExthRecordType {
  /// 记录名称
  final String name;

  /// 数据类型（默认为"string"）
  final String type;

  /// 是否允许多个值（默认为false）
  final bool many;

  const ExthRecordType({
    required this.name,
    this.type = 'string',
    this.many = false,
  });

  @override
  String toString() {
    return 'ExthRecordType(name: $name, type: $type, many: $many)';
  }
}
