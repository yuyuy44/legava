library;

import 'package:material_ui/material_ui.dart';

import '../../utils/app_i18n.dart';

/// 搜索/输入历史显示开关。
///
/// 统一放在历史记录展示区域的最右侧；只控制显示，不停止记录。
class HistoryToggle extends StatelessWidget {
  const HistoryToggle({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          AppI18n.t('show_search_history'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(width: 4),
        Switch(value: value, onChanged: onChanged),
      ],
    );
  }
}
