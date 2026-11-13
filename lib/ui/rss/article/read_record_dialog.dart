/// RSS 阅读记录对话框 - 对应原项目的 ReadRecordDialog.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/rss_read_record.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/rss/article/rss_read_record_view_model.dart';

/// RSS 阅读记录对话框
class ReadRecordDialog extends ConsumerStatefulWidget {
  const ReadRecordDialog({super.key});

  @override
  ConsumerState<ReadRecordDialog> createState() => _ReadRecordDialogState();
}

class _ReadRecordDialogState extends ConsumerState<ReadRecordDialog> {
  List<RssReadRecord> _records = [];

  /// 全局阅读记录开关（对应上游 AppConfig.enableRssReadRecord）
  late bool _enableRecord = AppConfig.instance.enableRssReadRecord;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecords());
  }

  /// 加载阅读记录
  Future<void> _loadRecords() async {
    final records = await ref.read(rssReadRecordProvider.notifier).getRecords();
    if (mounted) {
      setState(() {
        _records = records;
      });
    }
  }

  /// 清除所有记录（对应原项目 ReadRecordDialog.kt:52-60）
  /// alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + countRead + " " + R.string.read_record)
  ///   noButton(); yesButton() }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？", R.string.read_record = "阅读记录"
  Future<void> _clearAllRecords() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text(
          'confirm_delete_with_name'
              .getString(context)
              .replaceAll(
                '%s',
                '${_records.length} ${'read_record'.getString(context)}',
              ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('no'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('yes'.getString(context)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(rssReadRecordProvider.notifier).deleteAllRecords();
      setState(() {
        _records.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: MediaQuery.of(context).size.width * 0.9,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 标题栏
            Container(
              padding: const EdgeInsets.all(16),
              color: Theme.of(context).primaryColor,
              child: Row(
                children: [
                  Text(
                    'read_record'.getString(context),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                  ),
                  const Spacer(),
                  // 全局开关：关掉后不再写阅读历史（对应上游菜单 menu_enable_record）
                  IconButton(
                    icon: Icon(
                      _enableRecord ? Icons.bookmark : Icons.bookmark_border,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    tooltip: 'read_record'.getString(context),
                    onPressed: () {
                      setState(() => _enableRecord = !_enableRecord);
                      AppConfig.instance.enableRssReadRecord = _enableRecord;
                    },
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.delete,
                      color: Theme.of(context).appBarTheme.foregroundColor,
                    ),
                    onPressed: _clearAllRecords,
                    // 对齐原项目 R.menu.rss_read_record menu_clear: R.string.clear = "清除"
                    tooltip: 'clear'.getString(context),
                  ),
                ],
              ),
            ),
            // 列表
            Flexible(
              child: _records.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'no_read_records'.getString(context),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _records.length,
                      itemBuilder: (context, index) {
                        final record = _records[index];
                        return ListTile(
                          title: Text(record.title ?? ''),
                          subtitle: Text(record.record),
                          dense: true,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
