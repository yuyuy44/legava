/// 无子项滚动嵌套滚动视图 - 对应原项目的 NoChildScrollNestedScrollView.kt (30行)
///
/// 功能：
/// - 防止在请求子焦点时自动滚动
/// - 对齐原项目 Line 9-29
library;

import 'package:material_ui/material_ui.dart';

/// 无子项滚动嵌套滚动视图（对齐原项目 Line 9-29）
///
/// Flutter 中 NestedScrollView 的行为与原项目不同
/// 这里提供 API 兼容性，实际使用建议直接用 NestedScrollView
class NoChildScrollNestedScrollView extends StatelessWidget {
  /// header Sliver 构建器
  final NestedScrollViewHeaderSliversBuilder headerSliverBuilder;

  /// body 内容
  final Widget body;

  /// 滚动控制器
  final ScrollController? controller;

  const NoChildScrollNestedScrollView({
    super.key,
    required this.headerSliverBuilder,
    required this.body,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 中使用 NestedScrollView 替代
    return NestedScrollView(
      headerSliverBuilder: headerSliverBuilder,
      body: body,
      controller: controller,
    );
  }
}
