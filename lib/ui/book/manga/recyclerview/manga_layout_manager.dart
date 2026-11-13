import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/app_config.dart';

/// 漫画布局管理器 - 对应原 Android 项目的 MangaLayoutManager.kt
///
/// 原项目扩展 LinearLayoutManager 以支持横向/纵向滚动
/// Flutter 可以使用 ListView + scrollDirection 实现
class MangaLayoutManager {
  final bool isHorizontal;
  final double itemExtent; // 每个项目的固定高度/宽度

  const MangaLayoutManager({
    this.isHorizontal = false,
    this.itemExtent = 0.0, // 0 表示自适应
  });

  /// 获取滚动方向
  Axis get scrollDirection => isHorizontal ? Axis.horizontal : Axis.vertical;

  /// 构建 ListView
  Widget buildListView({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    ScrollController? controller,
  }) {
    return ListView.builder(
      scrollDirection: scrollDirection,
      // 横向阅读时可选从右往左（对应上游 reverseLayout = 横向 && mangaRightToLeft）
      reverse: isHorizontal && AppConfig.instance.mangaRightToLeft,
      controller: controller,
      itemCount: itemCount,
      itemExtent: itemExtent > 0 ? itemExtent : null,
      itemBuilder: itemBuilder,
    );
  }
}
