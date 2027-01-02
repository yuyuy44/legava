/// 订阅源列表项 - 对应原 Android 项目的 RssSourceAdapter.kt / item_rss_source.xml
///
/// 与上游一致：
/// - 标题本身就是 ThemeCheckBox，复选框常显，点击标题切换选中；
/// - 编辑、更多各有独立按钮，点击标题不进入编辑；
/// - 长按整行排序由公共列表的拖拽手势处理，不占用独立手柄列。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/widget/compact_source_switch.dart';

class RssSourceItem extends StatelessWidget {
  const RssSourceItem({
    super.key,
    required this.source,
    this.isSelected = false,
    this.onEnabledChanged,
    this.onSelectionChanged,
    this.onEdit,
    this.onMenuSelected,
  });

  final RssSource source;
  final bool isSelected;
  final ValueChanged<bool>? onEnabledChanged;
  final ValueChanged<bool>? onSelectionChanged;
  final VoidCallback? onEdit;

  /// 更多菜单选中项：debug / top / bottom / del
  final ValueChanged<String>? onMenuSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RepaintBoundary(
      child: Material(
        color: isSelected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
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
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                source.getDisplayNameGroup(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyLarge,
                              ),
                              if (source.loginUrl != null &&
                                  source.loginUrl!.isNotEmpty)
                                Text(
                                  'login'.getString(context),
                                  maxLines: 1,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                CompactSourceSwitch(
                  value: source.enabled,
                  onChanged: onEnabledChanged,
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    icon: const Icon(Icons.edit, size: 20),
                    tooltip: 'edit'.getString(context),
                    onPressed: onEdit,
                    padding: EdgeInsets.zero,
                  ),
                ),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 20),
                    tooltip: 'label_more'.getString(context),
                    padding: EdgeInsets.zero,
                    onSelected: (value) => onMenuSelected?.call(value),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'debug',
                        child: Text('debug_source'.getString(context)),
                      ),
                      PopupMenuItem(
                        value: 'top',
                        child: Text('to_top'.getString(context)),
                      ),
                      PopupMenuItem(
                        value: 'bottom',
                        child: Text('to_bottom'.getString(context)),
                      ),
                      PopupMenuItem(
                        value: 'del',
                        child: Text(
                          'delete'.getString(context),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
