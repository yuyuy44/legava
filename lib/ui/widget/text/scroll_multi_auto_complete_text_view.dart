/// 滚动多行自动完成文本视图 - 对应原项目的 ScrollMultiAutoCompleteTextView.kt (8.8KB)
///
/// 功能：
/// - 结合滚动文本和自动完成功能
/// - 支持多行输入
/// - 支持惯性滚动（Flutter TextField 自带）
library;

import 'package:material_ui/material_ui.dart';

/// 滚动多行自动完成文本视图（对齐原项目 Line 20-300）
class ScrollMultiAutoCompleteTextView extends StatelessWidget {
  /// 选项列表
  final List<String> options;

  /// 选择回调
  final ValueChanged<String>? onSelected;

  /// 提示文本
  final String? hintText;

  /// 最大行数
  final int maxLines;

  /// 最小行数
  final int minLines;

  /// 控制器
  final TextEditingController? controller;

  const ScrollMultiAutoCompleteTextView({
    super.key,
    required this.options,
    this.onSelected,
    this.hintText,
    this.maxLines = 5,
    this.minLines = 2,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    // Flutter 使用 RawAutocomplete + TextField 实现
    // TextField 自带滚动和惯性滚动功能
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
          decoration: InputDecoration(
            hintText: hintText,
            border: const OutlineInputBorder(),
          ),
          maxLines: maxLines,
          minLines: minLines,
          onSubmitted: (value) => onFieldSubmitted(),
          // Flutter TextField 自带惯性滚动，无需额外实现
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
