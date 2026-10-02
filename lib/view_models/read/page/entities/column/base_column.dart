import 'package:legava/view_models/read/page/entities/text_line.dart';

/// 基础列实体 - 对应原 Android 项目的 BaseColumn.kt
abstract class BaseColumn {
  double start;
  double end;
  late TextLine textLine;

  BaseColumn({this.start = 0.0, this.end = 0.0});

  /// 判断触摸点是否在此列内（对应原项目 Line 17-19）
  bool isTouch(double x) {
    return x > start && x < end;
  }

  /// 绘制列（对应原项目 Line 15）
  void draw(dynamic view, dynamic canvas) {
    // 子类实现
  }
}
