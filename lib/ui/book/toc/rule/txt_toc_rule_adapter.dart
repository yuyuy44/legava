import 'package:flutter/material.dart';
import 'package:legava_flutter/data/entities/txt_toc_rule.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';

/// TXT 目录规则列表项 - 对应原 Android 项目的 TxtTocRuleAdapter.kt
class TxtTocRuleAdapter extends StatelessWidget {
  final TxtTocRule rule;
  final bool isSelected;
  final bool isSelectionMode;
  final ValueChanged<bool>? onEnabledChanged;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMoreActions;

  const TxtTocRuleAdapter({
    super.key,
    required this.rule,
    this.isSelected = false,
    this.isSelectionMode = false,
    this.onEnabledChanged,
    this.onTap,
    this.onLongPress,
    this.onMoreActions,
  });

  @override
  Widget build(BuildContext context) {
    // 使用 ListTile.tileColor 而非 Container(color:) 避免 ColoredBox 遮挡 ink splashes
    // （Flutter 警告：ListTile background color or ink splashes may be invisible）
    return ListTile(
      tileColor: isSelected ? Theme.of(context).colorScheme.primaryContainer : null,
      leading: isSelectionMode
            ? Checkbox(
                value: isSelected,
                onChanged: (_) => onTap?.call(),
              )
            : CircleAvatar(
                backgroundColor: rule.enable
                    ? Color(ThemeConfig.getAccentColor())
                    : Colors.grey,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                child: Text(
                  rule.name.isNotEmpty ? rule.name[0] : '?',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
        title: Text(rule.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: rule.example?.isNotEmpty ?? false
            ? Text(
                rule.example!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              )
            : null,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 启用状态开关（选择模式下隐藏）
            if (!isSelectionMode)
              Switch(value: rule.enable, onChanged: onEnabledChanged),
            // 更多操作（选择模式下隐藏）
            if (!isSelectionMode)
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: onMoreActions,
              ),
          ],
        ),
        onTap: onTap,
        onLongPress: onLongPress,
    );
  }
}
