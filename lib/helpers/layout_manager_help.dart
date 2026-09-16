/// 布局管理器帮助 - 对应原项目 help/LayoutManager.kt
///
/// 功能：
/// 1. 提供常用的滚动组件构建方法
/// 2. 简化 ListView/GridView/CustomScrollView 的配置
/// 3. 统一滚动行为和动画效果
///
/// **平台差异说明**：
/// - **Android**: 原项目使用 RecyclerView + LayoutManager
/// - **Flutter**: 直接使用 ListView/GridView/CustomScrollView
/// - **iOS/Windows**: Flutter 原生支持，无需特殊处理
///
/// **与原项目的区别**：
/// - 原项目: 工厂模式创建 RecyclerView.LayoutManager
/// - Flutter: 直接构建滚动组件（无需工厂模式）
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

/// 布局管理器帮助（单例）
class LayoutManagerHelp {
  static final LayoutManagerHelp _instance = LayoutManagerHelp._internal();
  factory LayoutManagerHelp() => _instance;
  LayoutManagerHelp._internal();

  /// 标签（对齐原项目命名风格）
  static const String tag = 'LayoutManagerHelp';

  // ==================== 线性布局（对应原项目 linear）====================

  /// 创建垂直线性列表（默认）
  ///
  /// 对应原项目: linear()
  ///
  /// 示例:
  /// ```dart
  /// LayoutManagerHelp().buildLinearList(
  ///   itemCount: items.length,
  ///   itemBuilder: (context, index) => ListTile(title: Text(items[index])),
  /// )
  /// ```
  Widget buildLinearList({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    Key? key,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    ScrollController? controller,
    bool? primary,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
    double? itemExtent,
    Widget? prototypeItem,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
    double? cacheExtent,
    int? semanticChildCount,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.manual,
    String? restorationId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    return ListView.builder(
      // cacheExtent 可空：未指定时传 null 以使用框架默认，
      // 原先的 cacheExtent! 会在调用方不传该参数时抛空指针。
      scrollCacheExtent: cacheExtent == null
          ? null
          : ScrollCacheExtent.pixels(cacheExtent),
      key: key,
      scrollDirection: scrollDirection,
      reverse: reverse,
      controller: controller,
      primary: primary,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      itemExtent: itemExtent,
      prototypeItem: prototypeItem,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      semanticChildCount: semanticChildCount,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      clipBehavior: clipBehavior,
    );
  }

  /// 创建水平线性列表
  ///
  /// 对应原项目: linear(LinearLayoutManager.HORIZONTAL, false)
  Widget buildHorizontalList({
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    Key? key,
    bool reverse = false,
    ScrollController? controller,
    bool? primary,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
    double? itemExtent,
    Widget? prototypeItem,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
    double? cacheExtent,
    int? semanticChildCount,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.manual,
    String? restorationId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    return buildLinearList(
      key: key,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      scrollDirection: Axis.horizontal,
      reverse: reverse,
      controller: controller,
      primary: primary,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      itemExtent: itemExtent,
      prototypeItem: prototypeItem,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      cacheExtent: cacheExtent,
      semanticChildCount: semanticChildCount,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      clipBehavior: clipBehavior,
    );
  }

  // ==================== 网格布局（对应原项目 grid）====================

  /// 创建网格列表
  ///
  /// 对应原项目: grid(spanCount)
  ///
  /// 示例:
  /// ```dart
  /// LayoutManagerHelp().buildGridList(
  ///   crossAxisCount: 3,
  ///   itemCount: items.length,
  ///   itemBuilder: (context, index) => Card(child: Text(items[index])),
  /// )
  /// ```
  Widget buildGridList({
    required int crossAxisCount,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    Key? key,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    ScrollController? controller,
    bool? primary,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
    double? cacheExtent,
    int? semanticChildCount,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.manual,
    String? restorationId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    return GridView.builder(
      // cacheExtent 可空：未指定时传 null 以使用框架默认，
      // 原先的 cacheExtent! 会在调用方不传该参数时抛空指针。
      scrollCacheExtent: cacheExtent == null
          ? null
          : ScrollCacheExtent.pixels(cacheExtent),
      key: key,
      scrollDirection: scrollDirection,
      reverse: reverse,
      controller: controller,
      primary: primary,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        mainAxisSpacing: mainAxisSpacing,
        crossAxisSpacing: crossAxisSpacing,
        childAspectRatio: childAspectRatio,
        mainAxisExtent: mainAxisExtent,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      semanticChildCount: semanticChildCount,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      clipBehavior: clipBehavior,
    );
  }

  /// 创建自适应宽度的网格列表
  ///
  /// 对应原项目: grid(spanCount, orientation, reverseLayout)
  ///
  /// 每个子项占据最大可用宽度（适合卡片布局）
  Widget buildGridListMaxWidth({
    required int crossAxisCount,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    Key? key,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    ScrollController? controller,
    bool? primary,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    bool addAutomaticKeepAlives = true,
    bool addRepaintBoundaries = true,
    bool addSemanticIndexes = true,
    double? cacheExtent,
    int? semanticChildCount,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.manual,
    String? restorationId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    return GridView.builder(
      // cacheExtent 可空：未指定时传 null 以使用框架默认，
      // 原先的 cacheExtent! 会在调用方不传该参数时抛空指针。
      scrollCacheExtent: cacheExtent == null
          ? null
          : ScrollCacheExtent.pixels(cacheExtent),
      key: key,
      scrollDirection: scrollDirection,
      reverse: reverse,
      controller: controller,
      primary: primary,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200.0, // 最大宽度 200
        mainAxisSpacing: mainAxisSpacing,
        crossAxisSpacing: crossAxisSpacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      addAutomaticKeepAlives: addAutomaticKeepAlives,
      addRepaintBoundaries: addRepaintBoundaries,
      addSemanticIndexes: addSemanticIndexes,
      semanticChildCount: semanticChildCount,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      clipBehavior: clipBehavior,
    );
  }

  // ==================== 瀑布流布局（对应原项目 staggeredGrid）====================

  /// 创建瀑布流列表
  ///
  /// 对应原项目: staggeredGrid(spanCount, orientation)
  ///
  /// **使用 flutter_staggered_grid_view 库实现真正的瀑布流布局**
  ///
  /// 示例:
  /// ```dart
  /// LayoutManagerHelp().buildStaggeredGridList(
  ///   crossAxisCount: 2,
  ///   itemCount: items.length,
  ///   itemBuilder: (context, index) => Card(
  ///     child: SizedBox(
  ///       height: 100 + (index % 5) * 20.0, // 不同高度
  ///       child: Text(items[index]),
  ///     ),
  ///   ),
  /// )
  /// ```
  Widget buildStaggeredGridList({
    required int crossAxisCount,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    Key? key,
    Axis scrollDirection = Axis.vertical,
    bool reverse = false,
    ScrollController? controller,
    bool? primary,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double? cacheExtent,
    int? semanticChildCount,
    ScrollViewKeyboardDismissBehavior keyboardDismissBehavior =
        ScrollViewKeyboardDismissBehavior.manual,
    String? restorationId,
    Clip clipBehavior = Clip.hardEdge,
  }) {
    // 使用 MasonryGridView 实现真正的瀑布流布局
    // MasonryGridView 会根据子项的实际高度自动调整布局
    return MasonryGridView.count(
      key: key,
      crossAxisCount: crossAxisCount,
      scrollDirection: scrollDirection,
      reverse: reverse,
      controller: controller,
      primary: primary,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      mainAxisSpacing: mainAxisSpacing,
      crossAxisSpacing: crossAxisSpacing,
      itemCount: itemCount,
      itemBuilder: itemBuilder,
      cacheExtent: cacheExtent,
      semanticChildCount: semanticChildCount,
      keyboardDismissBehavior: keyboardDismissBehavior,
      restorationId: restorationId,
      clipBehavior: clipBehavior,
    );
  }

  // ==================== 辅助方法 ====================

  /// 检查是否支持瀑布流布局
  ///
  /// 返回 true 表示已安装 flutter_staggered_grid_view
  bool isStaggeredGridSupported() {
    // flutter_staggered_grid_view 已成功导入，支持瀑布流布局
    return true;
  }

  /// 获取推荐的网格列数（根据屏幕宽度）
  ///
  /// 对应原项目: 根据 spanCount 自动计算
  ///
  /// 示例:
  /// ```dart
  /// final crossAxisCount = LayoutManagerHelp().getRecommendedCrossAxisCount(context);
  /// ```
  int getRecommendedCrossAxisCount(
    BuildContext context, {
    double minItemWidth = 150.0,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    return (screenWidth / minItemWidth).floor().clamp(1, 6);
  }
}
