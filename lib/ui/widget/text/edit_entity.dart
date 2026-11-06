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

  /// 是否延迟加载正文
  ///
  /// `jsLib` 可达数 MB，一次性灌入编辑器（含语法高亮）在低端机上仍有
  /// 明显卡顿；列表里只显示摘要、点开才进编辑器，也更省内存。
  ///
  /// 注：这里原先写的是「CodeForge 是 Rust FFI」。code_forge 11.0.0 起
  /// 已移除 Rust 后端改为 pure Dart（官方称 1M+ 行仍流畅，11.4.0 又做了
  /// 一次大幅性能优化），但数 MB 文本 + 高亮的成本依然存在，机制保留。
  bool deferLoad;

  EditEntity({
    required this.key,
    this.value,
    required this.hint,
    this.viewType = ViewType.normal,
    this.maxLines = 5,
    this.deferLoad = false,
  });
}
