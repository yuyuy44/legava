/// 阅读记录页面 - 对应原项目 ReadRecordActivity
///
/// 功能：
/// - 显示所有书籍的阅读记录（阅读时长、最后阅读时间）
/// - 支持排序（按名称、阅读时长、阅读时间）
/// - 支持搜索
/// - 支持启用/禁用阅读记录功能
/// - 支持清除全部记录（对应原项目菜单项）
/// - 支持单条删除记录（对应原项目滑动删除）
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../data/app_database.dart';
import '../../data/entities/read_record_show.dart';
import '../../helpers/config/app_config.dart';

/// 阅读记录页面
class ReadRecordActivity extends StatefulWidget {
  const ReadRecordActivity({super.key});

  @override
  State<ReadRecordActivity> createState() => _ReadRecordActivityState();
}

class _ReadRecordActivityState extends State<ReadRecordActivity> {
  List<ReadRecordShow> _records = [];
  bool _isLoading = true;
  int _sortMode = 0; // 0: 按名称, 1: 按阅读时长, 2: 按阅读时间
  String _searchKeyword = '';

  @override
  void initState() {
    super.initState();
    _loadRecords();
  }

  /// 加载阅读记录
  Future<void> _loadRecords() async {
    setState(() => _isLoading = true);

    try {
      // 从数据库加载阅读记录
      final records = await appDb.readRecordDao.allShow;

      setState(() {
        _records = _sortRecords(records);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('加载失败: $e')));
      }
    }
  }

  /// 排序记录
  List<ReadRecordShow> _sortRecords(List<ReadRecordShow> records) {
    switch (_sortMode) {
      case 1:
        // 按阅读时长降序
        return records..sort((a, b) => b.readTime.compareTo(a.readTime));
      case 2:
        // 按最后阅读时间降序
        return records..sort((a, b) => b.lastRead.compareTo(a.lastRead));
      default:
        // 按名称升序（本地化排序）
        return records..sort((a, b) => a.bookName.compareTo(b.bookName));
    }
  }

  /// 过滤记录
  List<ReadRecordShow> get _filteredRecords {
    if (_searchKeyword.isEmpty) return _records;
    return _records.where((record) {
      return record.bookName.contains(_searchKeyword);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('阅读记录'),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () => _showSearchDialog(),
          ),
          // 更多菜单
          PopupMenuButton<int>(
            onSelected: (value) => _handleMenuAction(value),
            itemBuilder: (context) => [
              PopupMenuItem<int>(
                value: 0,
                child: Row(
                  children: [
                    Checkbox(
                      value: AppConfig.instance.enableReadRecord,
                      onChanged: (value) {
                        setState(() {
                          AppConfig.instance.enableReadRecord = value ?? false;
                        });
                      },
                    ),
                    const Text('启用阅读记录'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<int>(
                value: 1,
                child: Row(
                  children: [
                    _sortMode == 0
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    const Text('按名称排序'),
                  ],
                ),
              ),
              PopupMenuItem<int>(
                value: 2,
                child: Row(
                  children: [
                    _sortMode == 1
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    const Text('按阅读时长排序'),
                  ],
                ),
              ),
              PopupMenuItem<int>(
                value: 3,
                child: Row(
                  children: [
                    _sortMode == 2
                        ? const Icon(Icons.check, size: 20)
                        : const SizedBox(width: 20),
                    const SizedBox(width: 8),
                    const Text('按阅读时间排序'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              // 清除全部记录（对应原项目菜单项）
              PopupMenuItem<int>(
                value: 4,
                child: Row(
                  children: [
                    const Icon(Icons.delete_sweep, size: 20, color: Colors.red),
                    const SizedBox(width: 8),
                    const Text(
                      '清除全部记录',
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 总阅读时间
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FutureBuilder<int>(
                  future: appDb.readRecordDao.allTime,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const CircularProgressIndicator();
                    }
                    final totalTime = snapshot.data ?? 0;
                    return Column(
                      children: [
                        const Text(
                          '总阅读时间',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _formatDuration(totalTime),
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          // 阅读记录列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredRecords.isEmpty
                ? const Center(child: Text('暂无阅读记录'))
                : ListView.builder(
                    itemCount: _filteredRecords.length,
                    itemBuilder: (context, index) {
                      final record = _filteredRecords[index];
                      return Dismissible(
                        key: Key(record.bookName),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(
                            Icons.delete,
                            color: Colors.white,
                          ),
                        ),
                        confirmDismiss: (direction) => _confirmDeleteRecord(record),
                        onDismissed: (direction) => _deleteRecord(record),
                        child: ListTile(
                          title: Text(record.bookName),
                          subtitle: Text(
                            '阅读时长: ${_formatDuration(record.readTime)}\n'
                            '最后阅读: ${_formatTime(record.lastRead)}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            tooltip: '删除记录',
                            onPressed: () => _deleteRecordWithConfirm(record),
                          ),
                          onTap: () => _openBook(record),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 打开书籍（对齐原项目 Line 185-196）
  Future<void> _openBook(ReadRecordShow record) async {
    try {
      // 根据书名从数据库查找 Book
      final books = await appDb.bookDao.findByName([record.bookName]);
      final book = books.firstOrNull;

      if (book == null) {
        // 找不到书籍，跳转到搜索页面
        if (mounted) {
          context.go('/search?keyword=${Uri.encodeComponent(record.bookName)}');
        }
      } else {
        // 找到书籍，跳转到阅读器
        if (mounted) {
          context.go('/reader/${Uri.encodeComponent(book.bookUrl)}');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('打开书籍失败: $e')));
      }
    }
  }

  /// 处理菜单操作
  void _handleMenuAction(int value) {
    if (value >= 1 && value <= 3) {
      setState(() {
        _sortMode = value - 1;
        _records = _sortRecords(_records);
      });
    } else if (value == 4) {
      // 清除全部记录
      _clearAllRecords();
    }
  }

  /// 清除全部记录（对应原项目菜单项）
  Future<void> _clearAllRecords() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('清除全部记录'),
        content: const Text('确定要清除所有阅读记录吗？此操作不可撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              '清除',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await appDb.readRecordDao.clear();
        if (mounted) {
          setState(() {
            _records.clear();
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('已清除所有阅读记录')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('清除失败: $e')));
        }
      }
    }
  }

  /// 确认删除单条记录（Dismissible 滑动删除确认）
  Future<bool> _confirmDeleteRecord(ReadRecordShow record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('删除记录'),
        content: Text('确定要删除「${record.bookName}」的阅读记录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// 删除单条记录
  Future<void> _deleteRecord(ReadRecordShow record) async {
    try {
      await appDb.readRecordDao.deleteByName(record.bookName);
      if (mounted) {
        setState(() {
          _records.removeWhere((r) => r.bookName == record.bookName);
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('已删除「${record.bookName}」的阅读记录')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('删除失败: $e')));
      }
    }
  }

  /// 点击删除按钮删除单条记录（带确认对话框）
  Future<void> _deleteRecordWithConfirm(ReadRecordShow record) async {
    final confirmed = await _confirmDeleteRecord(record);
    if (confirmed) {
      await _deleteRecord(record);
    }
  }

  /// 显示搜索对话框
  void _showSearchDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('搜索'),
        content: TextField(
          decoration: const InputDecoration(
            hintText: '输入书名',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) {
            setState(() => _searchKeyword = value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => _searchKeyword = '');
              Navigator.pop(context);
            },
            child: const Text('清除'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 格式化时长（秒 -> 可读格式，支持天）
  String _formatDuration(int seconds) {
    if (seconds <= 0) return '0秒';

    final days = seconds ~/ 86400;
    final hours = (seconds % 86400) ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    final parts = <String>[];

    if (days > 0) {
      parts.add('$days天');
    }
    if (hours > 0) {
      parts.add('$hours小时');
    }
    if (minutes > 0) {
      parts.add('$minutes分钟');
    }
    if (secs > 0 && days == 0) {
      // 仅在不超过1天时显示秒
      parts.add('$secs秒');
    }

    return parts.join('');
  }

  /// 格式化时间
  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
