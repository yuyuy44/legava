/// 编辑实体 - 对应原项目的 EditEntity.kt (31行)
///
/// 功能：
/// - 存储编辑项的键值对
/// - 支持不同的视图类型
library;

/// 视图类型常量（对齐原项目 Line 25-29）
class ViewType {
  /// 普通类型
  static const int normal = 0;

  /// 复选框类型
  static const int checkBox = 1;
}

/// 编辑实体（对齐原项目 Line 5-31）
class EditEntity {
  /// 键
  String key;

  /// 值
  String? value;

  /// 提示文本
  String hint;

  /// 视图类型（对齐原项目 Line 25-29）
  int viewType;

  /// 最大行数（对应原项目 AppConfig.sourceEditMaxLine）
  int maxLines;

  EditEntity({
    required this.key,
    this.value,
    required this.hint,
    this.viewType = ViewType.normal,
    this.maxLines = 5,
  });
}
