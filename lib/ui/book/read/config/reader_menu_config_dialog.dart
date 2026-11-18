import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/reader_menu_config.dart';

/// 阅读菜单配置对话框 - 对应上游 `ui/book/read/config/ReaderMenuConfigDialog.kt`
///
/// 上游用 RecyclerView + 勾选 + 拖动排序：勾选 = 放在一级菜单，
/// 不勾选 = 收进「更多」。这里用 ReorderableListView 达到同样效果。
class ReaderMenuConfigDialog extends StatefulWidget {
  const ReaderMenuConfigDialog({super.key});

  @override
  State<ReaderMenuConfigDialog> createState() => _ReaderMenuConfigDialogState();
}

class _ReaderMenuConfigDialogState extends State<ReaderMenuConfigDialog> {
  late List<String> _orderedKeys;
  late Set<String> _primaryKeys;

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance.readerMenuConfig.normalized();
    // 上游按 `config.primary + config.more` 的顺序展示全部已知项
    _orderedKeys = <String>[...config.primary, ...config.more];
    _primaryKeys = config.primary.toSet();
  }

  void _save() {
    AppConfig.instance.readerMenuConfig = ReaderMenuConfig.fromOrdered(
      orderedKeys: _orderedKeys,
      primaryKeys: _primaryKeys,
    );
    Navigator.pop(context);
  }

  void _toggle(String key, bool? checked) {
    setState(() {
      if (checked ?? false) {
        _primaryKeys.add(key);
      } else {
        _primaryKeys.remove(key);
      }
    });
  }

  /// 批量操作（对应上游 reader_menu_config.xml 三项菜单）
  void _onBatchAction(String value) {
    setState(() {
      switch (value) {
        case 'select_all':
          _primaryKeys.addAll(_orderedKeys);
          break;
        case 'select_none':
          _primaryKeys.clear();
          break;
        case 'reset':
          final defaults = ReaderMenuConfig.defaultConfig();
          _orderedKeys = [...defaults.primary, ...defaults.more];
          _primaryKeys = defaults.primary.toSet();
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          Expanded(child: Text('reader_menu_config'.getString(context))),
          PopupMenuButton<String>(
            iconColor: theme.colorScheme.onSurface,
            onSelected: _onBatchAction,
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'select_all',
                child: Text('reader_menu_select_all'.getString(context)),
              ),
              PopupMenuItem(
                value: 'select_none',
                child: Text('reader_menu_select_none'.getString(context)),
              ),
              PopupMenuItem(
                value: 'reset',
                child: Text('restore_default'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      contentPadding: const EdgeInsets.only(top: 12),
      content: SizedBox(
        width: double.maxFinite,
        height: 420,
        child: ReorderableListView.builder(
          buildDefaultDragHandles: false,
          itemCount: _orderedKeys.length,
          // onReorderItem 的 newIndex 已为移除项调整过（新版 Flutter），
          // 不再需要手动 -1
          onReorderItem: (oldIndex, newIndex) {
            setState(() {
              final key = _orderedKeys.removeAt(oldIndex);
              _orderedKeys.insert(newIndex, key);
            });
          },
          itemBuilder: (context, index) {
            final key = _orderedKeys[index];
            final item = ReaderMenuConfig.byKey[key]!;
            return CheckboxListTile(
              key: ValueKey<String>(key),
              value: _primaryKeys.contains(key),
              onChanged: (checked) => _toggle(key, checked),
              dense: true,
              title: Text(
                item.labelKey.getString(context),
                style: theme.textTheme.bodyMedium,
              ),
              secondary: ReorderableDragStartListener(
                index: index,
                child: const Icon(Icons.drag_handle),
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(onPressed: _save, child: Text('ok'.getString(context))),
      ],
    );
  }
}

/// 打开阅读菜单配置（对应上游 `ReadBookActivity.showReaderMenuConfig()`）
Future<void> showReaderMenuConfigDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const ReaderMenuConfigDialog(),
  );
}
