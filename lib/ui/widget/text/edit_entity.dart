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
  /// `jsLib` 可达数 MB，CodeForge 是 Rust FFI + 语法高亮，首屏同步
  /// 灌入全文会阻塞主线程 1–2 秒（进编辑页一片空白就是这么来的）。
  /// 标记为 true 的字段在列表里只显示摘要，点开才进编辑器。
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
