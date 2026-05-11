/// 自动完成文本视图 - 对应原项目的 AutoCompleteTextView.kt (2.6KB)
///
/// 功能：
/// - 提供自动完成建议
/// - 支持下拉列表显示建议
///
/// Flutter 中使用 RawAutocomplete 实现
library;

import 'package:flutter/material.dart';

/// 自动完成文本视图（对齐原项目 Line 14-80）
class AppAutoCompleteTextView extends StatelessWidget {
  /// 选项列表
  final List<String> options;

  /// 选择回调
  final ValueChanged<String>? onSelected;

  /// 提示文本
  final String? hintText;

  const AppAutoCompleteTextView({
    super.key,
    required this.options,
    this.onSelected,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 使用 RawAutocomplete 实现自动完成
    return RawAutocomplete<String>(
      optionsBuilder: (TextEditingValue textEditingValue) {
        if (textEditingValue.text.isEmpty) {
          return const Iterable<String>.empty();
        }
        return options.where((String option) {
          return option.contains(textEditingValue.text.toLowerCase());
        });
      },
      onSelected: (String selection) {
        onSelected?.call(selection);
      },
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(hintText: hintText),
          onSubmitted: (value) => onFieldSubmitted(),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4.0,
            child: SizedBox(
              height: 200.0,
              child: ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: options.length,
                itemBuilder: (BuildContext context, int index) {
                  final String option = options.elementAt(index);
                  return InkWell(
                    onTap: () => onSelected(option),
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(option),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}
