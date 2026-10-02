import 'package:legava/view_models/read/page/entities/column/base_column.dart';

/// 按钮列实体 - 对应原 Android 项目的 ButtonColumn.kt
class ButtonColumn extends BaseColumn {
  final String label;
  final VoidCallback? onTap;

  ButtonColumn({
    super.start = 0.0,
    super.end = 0.0,
    required this.label,
    this.onTap,
  });
}

typedef VoidCallback = void Function();
