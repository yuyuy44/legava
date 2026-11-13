/// 文本选择菜单配置对话框 - 对应原项目 TextSelectMenuConfigDialog.kt
///
/// 用户可在此自定义浮动条（bar）和「更多」分组中菜单项的顺序，
/// 并可将条目在两个分组间移动。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/text_select_menu_config.dart';

/// 文本选择菜单配置对话框
class TextSelectMenuConfigDialog extends StatefulWidget {
  const TextSelectMenuConfigDialog({super.key});

  @override
  State<TextSelectMenuConfigDialog> createState() =>
      _TextSelectMenuConfigDialogState();
}

class _TextSelectMenuConfigDialogState
    extends State<TextSelectMenuConfigDialog> {
  /// 浮动条分区条目
  late List<String> _bar;

  /// 「更多」分区条目
  late List<String> _more;

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance.textSelectMenuConfig.isEmpty
        ? TextSelectMenuConfig.migrateFrom(false)
        : TextSelectMenuConfig.fromJson(
            AppConfig.instance.textSelectMenuConfig,
          );
    _bar = config.normalized().bar.toList();
    _more = config.normalized().more.toList();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 标题栏
            _buildHeader(context),
            Expanded(
              child: ListView(
                children: [
                  // 浮动条分区
                  _buildSection(
                    context: context,
                    zone: 'bar',
                    title: 'text_menu_zone_bar'.getString(context),
                    items: _bar,
                    onMoved: _onBarReordered,
                    onMoveToOther: (key) => _moveToMore(key),
                  ),
                  const SizedBox(height: 16),
                  // 「更多」分区
                  _buildSection(
                    context: context,
                    zone: 'more',
                    title: 'text_menu_zone_more'.getString(context),
                    items: _more,
                    onMoved: _onMoreReordered,
                    onMoveToOther: (key) => _moveToBar(key),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
            // 底部按钮
            _buildFooter(context),
          ],
        ),
      ),
    );
  }

  /// 标题栏
  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: Row(
        children: [
          Text(
            'text_select_menu_config'.getString(context),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const Spacer(),
          TextButton.icon(
            icon: const Icon(Icons.restore),
            label: Text('menu_reset_text_select'.getString(context)),
            onPressed: () {
              setState(() {
                final config = TextSelectMenuConfig.defaultConfig();
                _bar = config.bar.toList();
                _more = config.more.toList();
              });
            },
          ),
        ],
      ),
    );
  }

  /// 构建一个分区（带标题 + 可拖拽排序列表）
  Widget _buildSection({
    required BuildContext context,
    required String zone,
    required String title,
    required List<String> items,
    required void Function(int oldIndex, int newIndex) onMoved,
    required void Function(String key) onMoveToOther,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          onReorderItem: (oldIndex, newIndex) {
            onMoved(oldIndex, newIndex);
          },
          itemBuilder: (context, index) {
            final key = items[index];
            final item = TextSelectMenuItem.byKey[key];
            final inBar = zone == 'bar';
            return Container(
              key: ValueKey(key),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(6),
              ),
              child: ListTile(
                leading: ReorderableDragStartListener(
                  index: index,
                  child: const Icon(Icons.drag_handle, color: Colors.grey),
                ),
                title: Text(
                  item != null ? item.labelKey : key,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                trailing: IconButton(
                  icon: Icon(
                    inBar ? Icons.arrow_drop_down : Icons.arrow_drop_up,
                  ),
                  tooltip: inBar
                      ? 'move_to_more'.getString(context)
                      : 'move_to_floating_bar'.getString(context),
                  onPressed: () => onMoveToOther(key),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// 底部按钮
  Widget _buildFooter(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () {
              final config = TextSelectMenuConfig(bar: _bar, more: _more);
              AppConfig.instance.textSelectMenuConfig = config.toJson();
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 浮动条区域拖拽排序
  void _onBarReordered(int oldIndex, int newIndex) {
    setState(() {
      final item = _bar.removeAt(oldIndex);
      _bar.insert(newIndex, item);
    });
  }

  /// 「更多」区域拖拽排序
  void _onMoreReordered(int oldIndex, int newIndex) {
    setState(() {
      final item = _more.removeAt(oldIndex);
      _more.insert(newIndex, item);
    });
  }

  /// 将条目从 bar 移至 more
  void _moveToMore(String key) {
    setState(() {
      _bar.remove(key);
      if (!_more.contains(key)) {
        _more.add(key);
      }
    });
  }

  /// 将条目从 more 移至 bar
  void _moveToBar(String key) {
    setState(() {
      _more.remove(key);
      if (!_bar.contains(key)) {
        _bar.add(key);
      }
    });
  }
}

/// 文本选择菜单项
class TextSelectMenuItem {
  final String key;
  final String labelKey;

  const TextSelectMenuItem({required this.key, required this.labelKey});

  static const List<TextSelectMenuItem> entries = [
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyReplace,
      labelKey: 'replace',
    ),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyCopy,
      labelKey: 'copy_label',
    ),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyBookmark,
      labelKey: 'bookmark',
    ),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyHighlight,
      labelKey: 'highlight',
    ),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyAloud,
      labelKey: 'read_aloud',
    ),
    TextSelectMenuItem(key: TextSelectMenuConfig.keyDict, labelKey: 'dict'),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keySearch,
      labelKey: 'search_content',
    ),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyBrowser,
      labelKey: 'browser',
    ),
    TextSelectMenuItem(key: TextSelectMenuConfig.keyShare, labelKey: 'share'),
    TextSelectMenuItem(
      key: TextSelectMenuConfig.keyProcessText,
      labelKey: 'process_text_actions',
    ),
  ];

  static Map<String, TextSelectMenuItem> get byKey => {
    for (final item in entries) item.key: item,
  };
}
