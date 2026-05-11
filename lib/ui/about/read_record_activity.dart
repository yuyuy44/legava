/// 阅读记录页面 - 对应原项目 ReadRecordActivity
///
/// 功能：
/// - 显示所有书籍的阅读记录（阅读时长、最后阅读时间）
/// - 支持排序（按名称、阅读时长、阅读时间）
/// - 支持搜索
/// - 支持启用/禁用阅读记录功能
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
      final records = await appDb.readRecordDao.getAllShow();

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
                  future: appDb.readRecordDao.getAllTime(),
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
                      return ListTile(
                        title: Text(record.bookName),
                        subtitle: Text(
                          '阅读时长: ${_formatDuration(record.readTime)}\n'
                          '最后阅读: ${_formatTime(record.lastRead)}',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openBook(record),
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

  /// 格式化时长（秒 -> 可读格式）
  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return '$hours小时$minutes分钟';
    } else if (minutes > 0) {
      return '$minutes分钟$secs秒';
    } else {
      return '$secs秒';
    }
  }

  /// 格式化时间
  String _formatTime(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}
