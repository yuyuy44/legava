/// RSS 阅读记录对话框 - 独立版本，不依赖 RssSortViewModel
/// 用于 RSS 订阅主页面的历史记录按钮
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_read_record.dart';

/// RSS 阅读记录对话框
class RssReadRecordDialog extends StatefulWidget {
  const RssReadRecordDialog({super.key});

  @override
  State<RssReadRecordDialog> createState() => _RssReadRecordDialogState();
}

class _RssReadRecordDialogState extends State<RssReadRecordDialog> {
  List<RssReadRecord> _records = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  /// 加载阅读记录
  Future<void> _loadRecords() async {
    try {
      final records = await appDb.rssReadRecordDao.getRecords();
      if (mounted) {
        setState(() {
          _records = records;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 清除所有记录
  Future<void> _clearAllRecords() async {
    final count = _records.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: Text('确定要删除 $count 条阅读记录吗？'),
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
      await appDb.rssReadRecordDao.deleteAllRecord();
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
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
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
                  if (_records.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.white),
                      onPressed: _clearAllRecords,
                      tooltip: '清除所有记录',
                    ),
                ],
              ),
            ),
            // 列表
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _records.isEmpty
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
