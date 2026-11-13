/// 爆炸字段 - 对应原项目的 ExplosionField.kt
///
/// 功能：全局爆炸效果管理器
library;

import 'package:material_ui/material_ui.dart';

import 'explosion_view.dart';

/// 爆炸字段管理器
class ExplosionField {
  static final ExplosionField _instance = ExplosionField._internal();
  factory ExplosionField() => _instance;
  ExplosionField._internal();

  OverlayEntry? _overlayEntry;

  /// 在指定位置触发动画
  void explode(BuildContext context, Offset point) {
    // 移除旧的 overlay
    _overlayEntry?.remove();

    // 创建新的 overlay
    _overlayEntry = OverlayEntry(
      builder: (context) =>
          Positioned.fill(child: ExplosionView(triggerPoint: point)),
    );

    // 插入 overlay
    Overlay.of(context).insert(_overlayEntry!);

    // 动画结束后移除
    Future.delayed(const Duration(milliseconds: 800), () {
      _overlayEntry?.remove();
      _overlayEntry = null;
    });
  }

  /// 清除所有动画
  void clear() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }
}
