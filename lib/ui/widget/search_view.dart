/// 搜索视图 - 对应原项目的 SearchView.kt (111行)
///
/// 功能：
/// - 自定义 SearchView，带搜索图标
/// - 调整字体大小和对齐方式
/// - 支持居中图片 Span
///
/// Flutter 中使用 TextField + 前缀图标实现
library;

import 'package:flutter/material.dart';

/// 搜索视图（对齐原项目 Line 22-111）
class AppSearchView extends StatefulWidget {
  /// 提示文本
  final String? hintText;

  /// 查询改变回调
  final ValueChanged<String>? onQueryChanged;

  /// 提交回调
  final ValueChanged<String>? onSubmitted;

  /// 控制器
  final TextEditingController? controller;

  const AppSearchView({
    super.key,
    this.hintText,
    this.onQueryChanged,
    this.onSubmitted,
    this.controller,
  });

  @override
  State<AppSearchView> createState() => _AppSearchViewState();
}

class _AppSearchViewState extends State<AppSearchView> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? TextEditingController();
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        hintText: widget.hintText,
        prefixIcon: const Icon(Icons.search), // 搜索图标（对齐原项目 Line 41）
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.0)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      style: const TextStyle(
        fontSize: 14, // 字体大小（对齐原项目 Line 44）
      ),
      textAlignVertical: TextAlignVertical.center, // 垂直居中（对齐原项目 Line 45）
      onChanged: widget.onQueryChanged,
      onSubmitted: widget.onSubmitted,
    );
  }
}
