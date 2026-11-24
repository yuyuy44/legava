/// 代码输入框的全屏编辑入口。
///
/// 上游在编辑页菜单里提供 `menu_fullscreen_edit`；本端部分独立对话框没有
/// 活动页菜单，统一在输入框 `suffixIcon` 放一个入口，复用 [showCodeEditPage]
/// 的完整高亮/补全/查找能力。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../code/code_edit_page.dart';

class CodeFullscreenButton extends StatelessWidget {
  const CodeFullscreenButton({
    super.key,
    required this.controller,
    required this.title,
    this.onChanged,
  });

  final TextEditingController controller;
  final String title;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.fullscreen, size: 20),
      tooltip: 'edit_content'.getString(context),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      onPressed: () async {
        final edited = await showCodeEditPage(
          context,
          title: title,
          initialText: controller.text,
        );
        if (edited == null) return;
        controller.text = edited;
        onChanged?.call(edited);
      },
    );
  }
}
