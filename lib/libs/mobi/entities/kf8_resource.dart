/// KF8资源
///
/// 对应原项目: lib/mobi/entities/KF8Resource.kt
///
/// 存储KF8格式的资源信息
class KF8Resource {
  /// 资源类型
  final String resourceType;

  /// 资源ID
  final int id;

  /// 类型
  final String type;

  const KF8Resource({
    required this.resourceType,
    required this.id,
    required this.type,
  });

  @override
  String toString() {
    return 'KF8Resource(id: $id, type: $type, resourceType: $resourceType)';
  }
}
