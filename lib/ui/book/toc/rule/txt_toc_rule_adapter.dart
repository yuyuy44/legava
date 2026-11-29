import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/txt_toc_rule.dart';
import 'package:legava/ui/widget/compact_source_switch.dart';

/// TXT 目录规则列表项 - 对应原 Android 项目的 TxtTocRuleAdapter.kt
///
/// 与上游一致：
/// - 标题本身就是 ThemeCheckBox，复选框常显，点击标题切换选中；
/// - 编辑通过独立按钮（对应上游 iv_edit）；
/// - 长按整行排序由公共列表的拖拽手势处理，不占用独立手柄列。
class TxtTocRuleAdapter extends StatelessWidget {
  final TxtTocRule rule;
  final bool isSelected;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onEdit;
  final ValueChanged<String>? onMenuSelected;

  const TxtTocRuleAdapter({
    super.key,
    required this.rule,
    this.isSelected = false,
    this.onEnabledChanged,
    this.onSelectionChanged,
    this.onEdit,
    this.onMenuSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: isSelected ? theme.colorScheme.primaryContainer : null,
      child: IntrinsicHeight(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 标题 + 复选框（对应原项目 cb_source）
              Expanded(
                child: InkWell(
                  onTap: () => onSelectionChanged?.call(!isSelected),
                  child: Row(
                    children: [
                      Checkbox(
                        value: isSelected,
                        onChanged: (value) =>
                            onSelectionChanged?.call(value ?? false),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rule.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge,
                            ),
                            if (rule.example?.isNotEmpty ?? false)
                              Text(
                                rule.example!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CompactSourceSwitch(
                value: rule.enable,
                onChanged: onEnabledChanged,
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 36,
                height: 36,
                child: IconButton(
                  icon: const Icon(Icons.edit, size: 20),
                  onPressed: onEdit,
                  padding: EdgeInsets.zero,
                  tooltip: 'edit'.getString(context),
                ),
              ),
              SizedBox(
                width: 36,
                height: 36,
                child: PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert, size: 20),
                  padding: EdgeInsets.zero,
                  tooltip: 'more_options'.getString(context),
                  onSelected: (value) => onMenuSelected?.call(value),
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'top',
                      child: Text('to_top'.getString(context)),
                    ),
                    PopupMenuItem(
                      value: 'bottom',
                      child: Text('to_bottom'.getString(context)),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('action_del'.getString(context)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
