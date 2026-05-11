/// RSS 阅读记录对话框 - 对应原项目的 ReadRecordDialog.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/rss_read_record.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_view_model.dart';

/// RSS 阅读记录对话框
class ReadRecordDialog extends ConsumerStatefulWidget {
  const ReadRecordDialog({super.key});

  @override
  ConsumerState<ReadRecordDialog> createState() => _ReadRecordDialogState();
}

class _ReadRecordDialogState extends ConsumerState<ReadRecordDialog> {
  List<RssReadRecord> _records = [];

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  /// 加载阅读记录
  Future<void> _loadRecords() async {
    final records = await ref
        .read(rssSortViewModelProvider.notifier)
        .getRecords();
    if (mounted) {
      setState(() {
        _records = records;
      });
    }
  }

  /// 清除所有记录
  Future<void> _clearAllRecords() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: Text('确定要删除 ${_records.length} 条阅读记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ref.read(rssSortViewModelProvider.notifier).deleteAllRecords();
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
                  const Text(
                    '阅读记录',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.white),
                    onPressed: _clearAllRecords,
                    tooltip: '清除所有记录',
                  ),
                ],
              ),
            ),
            // 列表
            Flexible(
              child: _records.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          '暂无阅读记录',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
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
