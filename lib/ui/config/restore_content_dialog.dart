/// 导入备份 zip 时自定义选择恢复内容（对应上游 BackupConfig.contentKeys 分组）
///
/// 勾选结果作为 [Restore.restore] 的 selectedContentKeys，仅影响本次恢复，
/// 不改动备份导出的忽略配置。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../helpers/storage/backup_config.dart';

Future<Set<String>?> showRestoreContentSelectionDialog(
  BuildContext context,
) async {
  final selected = <String>{...BackupConfig.contentKeys};
  if (!context.mounted) return null;
  return showDialog<Set<String>>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text('backup_content'.getString(ctx)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('backup_content_summary'.getString(ctx)),
            const SizedBox(height: 8),
            SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < BackupConfig.contentKeys.length; i++)
                      CheckboxListTile(
                        dense: true,
                        title: Text(BackupConfig.contentTitle[i]),
                        value: selected.contains(BackupConfig.contentKeys[i]),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              selected.add(BackupConfig.contentKeys[i]);
                            } else {
                              selected.remove(BackupConfig.contentKeys[i]);
                            }
                          });
                        },
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                if (selected.length == BackupConfig.contentKeys.length) {
                  selected.clear();
                } else {
                  selected.addAll(BackupConfig.contentKeys);
                }
              });
            },
            child: Text(
              selected.length == BackupConfig.contentKeys.length
                  ? 'cancel'.getString(ctx)
                  : 'select_all'.getString(ctx),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(selected),
            child: Text('ok'.getString(ctx)),
          ),
        ],
      ),
    ),
  );
}
