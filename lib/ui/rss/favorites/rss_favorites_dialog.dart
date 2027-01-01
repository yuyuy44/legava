/// RSS 收藏配置对话框 - 对应原项目的 RssFavoritesDialog.kt
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// RSS 收藏配置对话框回调接口
abstract class RssFavoritesDialogCallback {
  void updateFavorite(String? title, String? group);
  void deleteFavorite();
}

/// RSS 收藏配置对话框
class RssFavoritesDialog extends StatefulWidget {
  final String? title;
  final String? group;
  final RssFavoritesDialogCallback callback;

  const RssFavoritesDialog({
    super.key,
    this.title,
    this.group,
    required this.callback,
  });

  @override
  State<RssFavoritesDialog> createState() => _RssFavoritesDialogState();
}

class _RssFavoritesDialogState extends State<RssFavoritesDialog> {
  late TextEditingController _titleController;
  late TextEditingController _groupController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.title ?? '');
    _groupController = TextEditingController(text: widget.group ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _groupController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Text(
                    'favorites_config'.getString(context),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                  ),
                ],
              ),
            ),
            // 内容
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _titleController,
                      decoration: InputDecoration(
                        labelText: 'title'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _groupController,
                      decoration: InputDecoration(
                        labelText: 'group'.getString(context),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 底部按钮
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      widget.callback.deleteFavorite();
                      Navigator.of(context).pop();
                    },
                    child: Text('delete'.getString(context)),
                  ),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text('cancel'.getString(context)),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final title = _titleController.text.trim();
                          final group = _groupController.text.trim();
                          if (title.isNotEmpty || group.isNotEmpty) {
                            widget.callback.updateFavorite(
                              title.isNotEmpty ? title : null,
                              group.isNotEmpty ? group : null,
                            );
                          }
                          Navigator.of(context).pop();
                        },
                        child: Text('confirm'.getString(context)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
