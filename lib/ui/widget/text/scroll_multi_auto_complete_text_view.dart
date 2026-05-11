/// 滚动多行自动完成文本视图 - 对应原项目的 ScrollMultiAutoCompleteTextView.kt (8.8KB)
///
/// 功能：
/// - 结合滚动文本和自动完成功能
/// - 支持多行输入
///
/// TODO: 完整实现需要结合 ScrollTextView 和 AutoCompleteTextView
library;

import 'package:flutter/material.dart';
import 'auto_complete_text_view.dart';

/// 滚动多行自动完成文本视图（对齐原项目 Line 20-300）
class ScrollMultiAutoCompleteTextView extends StatelessWidget {
  /// 选项列表
  final List<String> options;

  /// 选择回调
  final ValueChanged<String>? onSelected;

  /// 提示文本
  final String? hintText;

  const ScrollMultiAutoCompleteTextView({
    super.key,
    required this.options,
    this.onSelected,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    // TODO: 结合 RawAutocomplete 和 SingleChildScrollView 实现
    return AppAutoCompleteTextView(
      options: options,
      onSelected: onSelected,
      hintText: hintText,
    );
  }
}
